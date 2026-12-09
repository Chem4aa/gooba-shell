"""Managed profile image and palette-derived lock-screen configuration."""
import json,getpass,os,shlex
from pathlib import Path
from PIL import Image,ImageOps,ImageDraw,ImageChops,ImageFilter

def set_picture(base,path):
    source=Path(path).expanduser().resolve()
    with Image.open(source) as im:
        if im.width*im.height>50_000_000:raise ValueError('Choose an image smaller than 50 megapixels')
        image=ImageOps.fit(ImageOps.exif_transpose(im).convert('RGBA'),(512,512))
        mask=Image.new('L',(2048,2048),0);ImageDraw.Draw(mask).ellipse((0,0,2047,2047),fill=255)
        mask=mask.resize((512,512),Image.Resampling.LANCZOS)
        image.putalpha(ImageChops.multiply(image.getchannel('A'),mask))
    dest=base/'profile/avatar.png';dest.parent.mkdir(parents=True,exist_ok=True)
    tmp=dest.with_suffix('.tmp');image.save(tmp,format='PNG');tmp.replace(dest)
    return dest

def set_brand_icon(base,path):
    source=Path(path).expanduser().resolve()
    if not source.is_file():raise ValueError('Choose an existing image file')
    dest_dir=base/'profile';dest_dir.mkdir(parents=True,exist_ok=True)
    if source.suffix.lower()=='.svg':
        data=source.read_bytes()
        if len(data)>1_048_576:raise ValueError('Choose an SVG smaller than 1 MiB')
        dest=dest_dir/'brand-icon.svg'
        tmp=dest.with_suffix('.tmp');tmp.write_bytes(data);tmp.replace(dest)
        return dest.as_uri()+'?v='+str(dest.stat().st_mtime_ns)
    with Image.open(source) as im:
        if im.width*im.height>50_000_000:raise ValueError('Choose an image smaller than 50 megapixels')
        image=ImageOps.contain(ImageOps.exif_transpose(im).convert('RGBA'),(256,256),Image.Resampling.LANCZOS)
    dest=dest_dir/'brand-icon.png'
    tmp=dest.with_suffix('.tmp');image.save(tmp,format='PNG');tmp.replace(dest)
    return dest.as_uri()+'?v='+str(dest.stat().st_mtime_ns)

def lock_config(base):
    try:colors=json.loads((base/'cache/palette.json').read_text())
    except (OSError,ValueError):colors={}
    def color(key,fallback):
        import re
        value=colors.get(key,fallback)
        return value[1:]+'ff' if re.fullmatch(r'#[0-9a-fA-F]{6}',value) else fallback[1:]+'ff'
    accent=color('accent','#b9a0f7');bg=color('background','#171820');text=color('text','#f2eff9');card=color('card','#22232f')
    avatar=base/'profile/avatar.png'
    picture=f'''image {{
    monitor =
    path = {avatar}
    size = 140
    rounding = -1
    border_size = 3
    border_color = rgba({accent})
    position = 0, 70
    halign = center
    valign = center
}}
''' if avatar.exists() else ''
    return f'''general {{
    hide_cursor = true
}}
background {{
    monitor =
    color = rgba({bg})
}}
label {{
    monitor =
    text = $TIME
    color = rgba({text})
    font_size = 72
    position = 0, 270
    halign = center
    valign = center
}}
{picture}
label {{
    monitor =
    text = $USER
    color = rgba({text})
    font_size = 24
    position = 0, -50
    halign = center
    valign = center
}}
input-field {{
    monitor =
    size = 340, 56
    position = 0, -125
    halign = center
    valign = center
    outer_color = rgba({accent})
    inner_color = rgba({card})
    font_color = rgba({text})
    check_color = rgba({accent})
    fail_color = rgba(ef7272ff)
    placeholder_text = Unlock your space
    fail_text = Try again ($ATTEMPTS)
    rounding = 22
}}
label {{
    monitor =
    text = G O O B A   S H E L L
    color = rgba({accent})
    font_size = 13
    position = 0, 50
    halign = center
    valign = bottom
}}
'''

def _weather_summary(base):
    try:
        w = json.loads((base/'cache/weather.json').read_text())
        cur = w.get('current') or {}
        if 'temperature_2m' not in cur:
            return ''
        temp = round(float(cur['temperature_2m']))
        unit = w.get('unit') or '°'
        code = cur.get('weather_code')
        if code == 0: cond = 'Clear'
        elif code is not None and code <= 3: cond = 'Cloudy'
        elif code is not None and code <= 48: cond = 'Fog'
        elif code is not None and code <= 67: cond = 'Rain'
        elif code is not None and code <= 77: cond = 'Snow'
        elif code is not None and code <= 82: cond = 'Showers'
        elif code is not None and code <= 86: cond = 'Snow'
        else: cond = 'Weather'
        return f'{temp}{unit} · {cond}'
    except (OSError, ValueError, TypeError):
        return ''


def _desktop_sessions():
    sessions = []
    seen = set()
    sources = (
        ('wayland', Path('/usr/share/wayland-sessions')),
        ('wayland', Path('/usr/local/share/wayland-sessions')),
        ('x11', Path('/usr/share/xsessions')),
        ('x11', Path('/usr/local/share/xsessions')),
    )
    for stype, directory in sources:
        if not directory.is_dir():
            continue
        for entry in sorted(directory.glob('*.desktop')):
            name = exec_cmd = desktop_names = ''
            hidden = False
            try:
                for line in entry.read_text(errors='replace').splitlines():
                    if line.startswith('Name=') and not name:
                        name = line.split('=', 1)[1].strip()
                    elif line.startswith('Exec=') and not exec_cmd:
                        exec_cmd = line.split('=', 1)[1].strip()
                    elif line.startswith('DesktopNames=') and not desktop_names:
                        desktop_names = ':'.join(p for p in line.split('=', 1)[1].strip().split(';') if p)
                    elif line.strip() in ('Hidden=true', 'NoDisplay=true'):
                        hidden = True
            except OSError:
                continue
            key = (name.lower(), stype)
            if name and exec_cmd and not hidden and key not in seen:
                seen.add(key)
                try:
                    argv = shlex.split(exec_cmd)
                except ValueError:
                    argv = exec_cmd.split()
                sessions.append({
                    'id': entry.stem,
                    'name': name,
                    'exec': exec_cmd,
                    'argv': argv,
                    'desktopNames': desktop_names,
                    'type': stype,
                })
    # Put Hyprland first, then other Wayland sessions, then X11 sessions
    sessions.sort(key=lambda s: (0 if 'hyprland' in s['name'].lower() else (1 if s['type'] == 'wayland' else 2), s['name'].lower()))
    if not sessions:
        sessions = [{'id': 'hyprland', 'name': 'Hyprland', 'exec': '/usr/bin/start-hyprland', 'argv': ['/usr/bin/start-hyprland'], 'desktopNames': 'Hyprland', 'type': 'wayland'}]
    return sessions


def _keyboard_prefs(cfg):
    kbd = cfg.get('keyboard') or {}
    primary = str(kbd.get('primary') or 'us').strip() or 'us'
    secondary = str(kbd.get('secondary') or 'none').strip()
    p_var = str(kbd.get('primaryVariant') or '').strip()
    s_var = str(kbd.get('secondaryVariant') or '').strip()
    shortcut = str(kbd.get('switchShortcut') or 'alt-shift').strip()
    switch_map = {
        'alt-shift': 'grp:alt_shift_toggle',
        'ctrl-shift': 'grp:ctrl_shift_toggle',
        'caps-lock': 'grp:caps_toggle',
        'none': '',
    }
    layouts = [primary]
    variants = [p_var]
    if secondary and secondary != 'none' and secondary != primary:
        layouts.append(secondary)
        variants.append(s_var)
    labels = [code.upper()[:5] for code in layouts]
    return {
        'layouts': layouts,
        'variants': variants,
        'labels': labels,
        'options': switch_map.get(shortcut, 'grp:alt_shift_toggle') if len(layouts) > 1 else '',
    }


def _blur_wallpaper(source_path, dest_path):
    source = Path(source_path)
    if not source.is_file():
        return ''
    dest = Path(dest_path)
    meta = dest.with_suffix('.src')
    sig = f'{source}:{source.stat().st_mtime_ns}'
    try:
        if dest.is_file() and meta.is_file() and meta.read_text().strip() == sig:
            return str(dest)
    except OSError:
        pass
    try:
        dest.parent.mkdir(parents=True, exist_ok=True)
        with Image.open(source) as im:
            rgb = ImageOps.exif_transpose(im).convert('RGB')
            rgb.thumbnail((1920, 1080), Image.Resampling.LANCZOS)
            blurred = rgb.filter(ImageFilter.GaussianBlur(radius=22))
            tmp = dest.with_suffix('.tmp.jpg')
            blurred.save(tmp, format='JPEG', quality=88, optimize=True)
            tmp.replace(dest)
        meta.write_text(sig)
        return str(dest)
    except (OSError, ValueError):
        return ''


def sync_auth_assets(base, focused_monitor=''):
    """Sync dynamic palette, settings, and blurred last-active wallpaper for lock & greetd login."""
    base = Path(base)
    try:
        cfg = json.loads((base/'settings.json').read_text())
    except (OSError, ValueError):
        cfg = {}
    try:
        colors = json.loads((base/'cache/palette.json').read_text())
    except (OSError, ValueError):
        colors = {}

    wp_outputs = (cfg.get('wallpaper') or {}).get('outputs') or {}
    posters = {}
    primary_source = ''
    for mon, entry in wp_outputs.items():
        if not isinstance(entry, dict):
            continue
        cand = entry.get('poster') or entry.get('path') or ''
        if cand and Path(cand).is_file():
            posters[mon] = cand
            if not primary_source or mon == focused_monitor:
                primary_source = cand

    theme_dir = base/'cache/theme'
    theme_dir.mkdir(parents=True, exist_ok=True)
    blurred_path = _blur_wallpaper(primary_source, theme_dir/'blurred-wallpaper.jpg') if primary_source else ''

    appearance = cfg.get('appearance') or {}
    bar_cfg = cfg.get('bar') or {}
    state = {
        'user': getpass.getuser(),
        'focusedMonitor': focused_monitor or '',
        'palette': {
            'accent': colors.get('accent', '#a5b4fc'),
            'background': colors.get('background', '#0f1220'),
            'card': colors.get('card', '#161a2c'),
            'text': colors.get('text', '#f1f4ff'),
            'muted': colors.get('muted', '#98a1c2'),
            'border': colors.get('border', '#2c3148'),
        },
        'appearance': {
            'theme': appearance.get('theme', 'slime'),
            'opacity': appearance.get('opacity', 0.84),
            'glassEffect': appearance.get('glassEffect', True),
            'font': appearance.get('font', 'Inter'),
            'reducedMotion': appearance.get('reducedMotion', False),
        },
        'clock24': bool(bar_cfg.get('clock24', True)),
        'posters': posters,
        'blurredWallpaper': blurred_path,
        'weather': _weather_summary(base),
        'sessions': _desktop_sessions(),
        'keyboard': _keyboard_prefs(cfg),
    }

    dest = theme_dir/'auth-state.json'
    tmp = dest.with_suffix('.tmp')
    tmp.write_text(json.dumps(state, indent=2))
    tmp.replace(dest)

    # Mirror blurred wallpaper & palette into shared greeter cache when writable
    greeter_cache = Path('/var/cache/gooba-greeter')
    try:
        if greeter_cache.is_dir() and os.access(greeter_cache, os.W_OK):
            g_wp = ''
            if blurred_path and Path(blurred_path).is_file():
                target_wp = greeter_cache/'wallpaper.jpg'
                tmp_wp = greeter_cache/'.wallpaper.tmp.jpg'
                tmp_wp.write_bytes(Path(blurred_path).read_bytes())
                tmp_wp.chmod(0o644)
                tmp_wp.replace(target_wp)
                g_wp = str(target_wp)
            g_state = dict(state, posters={}, blurredWallpaper=g_wp)
            tmp_g = greeter_cache/'.state.tmp.json'
            tmp_g.write_text(json.dumps(g_state, indent=2))
            tmp_g.chmod(0o644)
            tmp_g.replace(greeter_cache/'state.json')
    except OSError:
        pass

    return dest


def write_lock(base):
    dest=base/'cache/theme/hyprlock.conf';dest.parent.mkdir(parents=True,exist_ok=True);dest.write_text(lock_config(base))
    try:
        sync_auth_assets(base)
    except OSError:
        pass
    return dest
