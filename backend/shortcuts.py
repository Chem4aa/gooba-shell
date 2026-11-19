"""Persist key-only remaps; actions and binding flags stay in compositor Lua."""
import ctypes
import ctypes.util
import json
import re
from pathlib import Path
from core import atomic_json

def normalize(value):
    parts=[p.strip().lower().replace('control','ctrl') for p in value.split('+')]
    return '+'.join(sorted(parts[:-1])+parts[-1:])

def valid_key(value):
    if value=='':return
    if not isinstance(value,str) or len(value)>100:raise ValueError('Invalid shortcut')
    parts=[p.strip() for p in value.split('+')]
    if any(p.upper() not in ('SUPER','CTRL','CONTROL','ALT','SHIFT','MOD2','MOD3','MOD5') for p in parts[:-1]):raise ValueError('Use modifiers such as SUPER + SHIFT + S')
    if len(set(p.upper().replace('CONTROL','CTRL') for p in parts[:-1]))!=len(parts)-1:raise ValueError('Repeated modifier')
    key=parts[-1]
    if re.fullmatch(r'(mouse|code):[0-9]{1,3}',key) or key in ('mouse_up','mouse_down','mouse_left','mouse_right'):return
    lib=ctypes.CDLL(ctypes.util.find_library('xkbcommon'))
    lib.xkb_keysym_from_name.argtypes=[ctypes.c_char_p,ctypes.c_int];lib.xkb_keysym_from_name.restype=ctypes.c_uint
    if not lib.xkb_keysym_from_name(key.encode(),1):raise ValueError('Unknown key name. Examples: Return, Print, F1, XF86AudioMute.')

def rows(base):
    path=base/'hypr/shortcuts-catalog.tsv'
    try:overrides=json.loads((base/'shortcuts.json').read_text())
    except (OSError,ValueError):overrides={}
    result=[]
    if not path.exists():return result
    for line in path.read_text().splitlines():
        ident,default,title=line.split('\t',2)
        title=re.sub(r'(?<=[a-z])(?=[A-Z])',' ',title).replace('Ws','workspace')
        result.append(dict(id=ident,default=default,title=title,value=overrides.get(ident,default)))
    return result

def save(base,ident,value):
    entries=rows(base)
    row=next((r for r in entries if r['id']==ident),None)
    if not row:raise ValueError('Unknown shortcut; reload Hyprland and reopen Settings')
    value=row['default'] if value is None else value.strip()
    valid_key(value)
    if value and any(r['id']!=ident and r['value'] and normalize(r['value'])==normalize(value) for r in entries):raise ValueError('That shortcut is already assigned. Change or disable the existing assignment first.')
    overrides={r['id']:r['value'] for r in entries if r['value']!=r['default']}
    if value==row['default']:overrides.pop(ident,None)
    else:overrides[ident]=value
    path=base/'hypr/shortcuts-overrides.lua'
    atomic_json(base/'shortcuts.json',overrides)
    content='return {\n'+''.join(' ['+json.dumps(k)+'] = '+json.dumps(v)+',\n' for k,v in sorted(overrides.items()))+'}\n'
    tmp=path.with_suffix('.tmp');tmp.write_text(content);tmp.replace(path)


def verify_applied(base,ident,previous_stamp):
    path=base/'hypr/shortcuts-applied.tsv'
    if not path.exists() or path.stat().st_mtime_ns==previous_stamp:
        raise ValueError('Hyprland did not load the shortcut configuration; previous keys restored.')
    applied=dict(line.split('\t',1) for line in path.read_text().splitlines())
    requested=next(r['value'] for r in rows(base) if r['id']==ident)
    if ident not in applied or normalize(applied[ident])!=normalize(requested):
        raise ValueError('Hyprland did not apply the requested keys; previous keys restored.')
