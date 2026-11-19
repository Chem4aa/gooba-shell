"""Managed profile image and palette-derived lock-screen configuration."""
import json,getpass
from pathlib import Path
from PIL import Image,ImageOps,ImageDraw,ImageChops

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

def write_lock(base):
    dest=base/'cache/theme/hyprlock.conf';dest.parent.mkdir(parents=True,exist_ok=True);dest.write_text(lock_config(base));return dest
