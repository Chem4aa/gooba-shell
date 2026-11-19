"""Installed appearance assets and previews, scoped to Gooba's session."""
import configparser
import ctypes
import ctypes.util
import hashlib
import json
import os
import subprocess
import warnings
from windows_cursors import import_theme
from pathlib import Path
from PIL import Image

_cursor_imports={}

SAMPLES=['folder','user-home','text-x-generic','image-x-generic','system-file-manager']

def icon_roots():
    data=Path(os.environ.get('XDG_DATA_HOME',Path.home()/'.local/share'))
    managed=Path(os.environ.get('XDG_CONFIG_HOME',Path.home()/'.config'))/'gooba-shell/share/icons'
    return [managed,Path(__file__).resolve().parents[1]/'assets',Path.home()/'.icons',data/'icons']+[Path(p)/'icons' for p in os.environ.get('XDG_DATA_DIRS','/usr/local/share:/usr/share').split(':')]

def themes():
    result={}
    for root in icon_roots():
        if not root.is_dir():continue
        for folder in sorted(root.iterdir()):
            if not folder.is_dir() or folder.name in result:continue
            # Windows packs in the user's icon folders become normal Xcursor themes.
            # Never write into system theme directories or replace native third-party cursors.
            if root in (Path.home()/'.icons',Path(os.environ.get('XDG_DATA_HOME',Path.home()/'.local/share'))/'icons'):
                try:
                    inputs=sorted(p for p in folder.iterdir() if p.suffix.lower() in ('.cur','.ani') and p.is_file())
                    signature=tuple((p.name,p.stat().st_size,p.stat().st_mtime_ns) for p in inputs)
                    if inputs and _cursor_imports.get(str(folder))!=signature:
                        import_theme(folder);_cursor_imports[str(folder)]=signature
                except (OSError,ValueError) as error:
                    warnings.warn(f'Could not import cursor pack {folder.name}: {error}')
            parser=configparser.ConfigParser(interpolation=None,strict=False)
            try:parser.read(folder/'index.theme')
            except (OSError,configparser.Error):continue
            entry=parser['Icon Theme'] if parser.has_section('Icon Theme') else {}
            result[folder.name]={'id':folder.name,'name':entry.get('Name',folder.name),'path':folder,
                'icons':bool(entry.get('Directories','')),'cursors':(folder/'cursors').is_dir()}
    return result

def icon_map(theme,names,include_files=False):
    import gi
    gi.require_version('Gtk','3.0')
    from gi.repository import Gtk
    icons=Gtk.IconTheme.new();icons.set_search_path([str(p) for p in icon_roots()]);icons.set_custom_theme(theme or 'Adwaita')
    result={}
    if include_files:names=list(set(names)|set(icons.list_icons("MimeTypes"))|set(icons.list_icons("Places")))
    for name in set(names):
        if not name or name.startswith('/'):continue
        info=icons.lookup_icon(name,48,0)
        if info and info.get_filename():
            path=Path(info.get_filename());result[name]=path.as_uri()
            if '/Gooba/' in str(path):result[name]+='?v='+str(path.stat().st_mtime_ns)
    return result

def cursor_preview(path,cache):
    if not path.is_file():return ''
    stamp=path.stat();key=hashlib.sha256((str(path)+str(stamp.st_mtime_ns)).encode()).hexdigest()
    target=cache/'appearance'/('cursor-'+key+'.png');target.parent.mkdir(parents=True,exist_ok=True)
    if target.exists():return target.as_uri()
    class Cursor(ctypes.Structure):
        _fields_=[(n,ctypes.c_uint32) for n in ('version','size','width','height','xhot','yhot','delay')]+[('pixels',ctypes.POINTER(ctypes.c_uint32))]
    lib=ctypes.CDLL(ctypes.util.find_library('Xcursor') or 'libXcursor.so.1')
    lib.XcursorFilenameLoadImage.argtypes=[ctypes.c_char_p,ctypes.c_int];lib.XcursorFilenameLoadImage.restype=ctypes.POINTER(Cursor)
    lib.XcursorImageDestroy.argtypes=[ctypes.POINTER(Cursor)]
    ptr=lib.XcursorFilenameLoadImage(os.fsencode(path),48)
    if not ptr:return ''
    try:
        c=ptr.contents
        if not 0<c.width<=512 or not 0<c.height<=512:return ''
        raw=ctypes.string_at(c.pixels,c.width*c.height*4)
        im=Image.frombytes('RGBA',(c.width,c.height),raw,'raw','BGRA')
        # Xcursor pixels are premultiplied ARGB.
        im=Image.frombytes('RGBa',im.size,im.tobytes()).convert('RGBA')
        im.save(target)
    finally:lib.XcursorImageDestroy(ptr)
    return target.as_uri()

def catalog(cache):
    icons=[];cursors=[]
    for item in themes().values():
        basic={k:item[k] for k in ('id','name')}
        if item['icons']:
            samples=icon_map(item['id'],SAMPLES)
            icons.append(dict(basic,previews=[samples.get(n,'') for n in SAMPLES]))
        if item['cursors']:
            previews=[]
            for aliases in [('left_ptr','default'),('hand2','pointer'),('xterm','text')]:
                source=next((item['path']/'cursors'/n for n in aliases if (item['path']/'cursors'/n).is_file()),None)
                previews.append(cursor_preview(source,cache) if source else '')
            cursors.append(dict(basic,previews=previews))
    proc=subprocess.run(['fc-list','--format','%{family[0]}\n'],capture_output=True,text=True,timeout=10,check=True)
    fonts=sorted(set(proc.stdout.splitlines()),key=str.casefold)
    return {'icons':icons,'cursors':cursors,'fonts':[{'id':f,'name':f} for f in fonts if f]}

def validate_selection(key,value,cache):
    if key=='appearance.font':
        if value not in {x['id'] for x in catalog(cache)['fonts']}:raise ValueError('This font is not installed')
    elif key in ('appearance.iconTheme','appearance.cursorTheme'):
        kind='icons' if key.endswith('iconTheme') else 'cursors'
        if value and not themes().get(value,{}).get(kind):raise ValueError('This theme is not installed')

def write_preferences(base,prefs,names):
    folder=base/'cache/theme';folder.mkdir(parents=True,exist_ok=True)
    # Files and shell read the same resolved paths, including inherited icons.
    mapping=icon_map(prefs.get('iconTheme',''),names+SAMPLES,include_files=True)
    target=folder/'icons.json';tmp=target.with_suffix('.tmp');tmp.write_text(json.dumps(mapping));tmp.replace(target)
    return mapping

def launch_environment(base,env):
    env=dict(env)
    try:p=json.loads((base/'settings.json').read_text())['appearance']
    except (OSError,ValueError,KeyError):return env
    if p.get('cursorTheme'):
        env.update(XCURSOR_THEME=p['cursorTheme'],XCURSOR_SIZE=str(p.get('cursorSize',24)),HYPRCURSOR_THEME=p['cursorTheme'],HYPRCURSOR_SIZE=str(p.get('cursorSize',24)))
    return env
