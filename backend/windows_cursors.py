"""Import Windows CUR/RIFF-ACON packs as native animated Xcursor themes."""
import hashlib
import io
import json
import re
import struct
import tempfile
from pathlib import Path
from PIL import Image

VERSION=1
ROLES={
 'left_ptr':['normal_select','normal_selection','normal','arrow','default','left_ptr'],
 'help':['help_selection','help_select','help'],
 'progress':['working_in_background','working','appstarting','progress'],
 'wait':['busy','wait'],
 'crosshair':['precision_select','precision_selection','crosshair','cross'],
 'xterm':['text_select','text_selection','text','ibeam'],
 'pencil':['handwriting','pen','pencil'],
 'not-allowed':['unavailable','not_allowed','no'],
 'ns-resize':['vertical_resize','size_ns','ns_resize'],
 'ew-resize':['horizontal_resize','size_we','ew_resize'],
 'nwse-resize':['diagonal_resize1','diagonal_resize_1','size_nwse','nwse_resize'],
 'nesw-resize':['diagonal_resize2','diagonal_resize_2','size_nesw','nesw_resize'],
 'move':['move','size_all'],
 'up_arrow':['alternate_select','alternate_selection','up_arrow'],
 'hand2':['link_selection','link_select','link','hand','pointer'],
 'person':['person_select','person_selection'], 'pin':['location_select','location_selection']}
ALIASES={
 'left_ptr':['default','arrow','top_left_arrow'], 'help':['question_arrow','whats_this'],
 'progress':['left_ptr_watch','half-busy'], 'wait':['watch'],
 'hand2':['pointer','hand1','9d800788f1b08800ae810202380a0822','e29285e634086352946a0e7090d73106'],
 'xterm':['text','ibeam'], 'crosshair':['cross','tcross','cell'],
 'move':['fleur','all-scroll','size_all'], 'not-allowed':['forbidden','no-drop','crossed_circle'],
 'ns-resize':['v_double_arrow','sb_v_double_arrow','row-resize','size_ver','n-resize','s-resize','top_side','bottom_side'],
 'ew-resize':['h_double_arrow','sb_h_double_arrow','col-resize','size_hor','e-resize','w-resize','left_side','right_side'],
 'nwse-resize':['size_fdiag','nw-resize','se-resize','top_left_corner','bottom_right_corner'],
 'nesw-resize':['size_bdiag','ne-resize','sw-resize','top_right_corner','bottom_left_corner']}

def chunks(data):
    offset=0
    while offset<len(data):
        if offset+8>len(data):raise ValueError('Truncated RIFF chunk')
        tag,length=struct.unpack_from('<4sI',data,offset);end=offset+8+length
        if end>len(data):raise ValueError('Truncated RIFF payload')
        yield tag,data[offset+8:end]
        offset=end+(length&1)

def cursor_image(data):
    if len(data)<22:raise ValueError('Truncated cursor')
    reserved,kind,count=struct.unpack_from('<3H',data)
    if reserved or kind not in (1,2) or not 1<=count<=256 or len(data)<6+16*count:raise ValueError('Invalid cursor directory')
    entries=[]
    for i in range(count):
        w,h,colors,reserved,hx,hy,length,offset=struct.unpack_from('<4B2H2I',data,6+16*i)
        w=w or 256;h=h or 256
        if offset<6+16*count or offset+length>len(data):raise ValueError('Invalid cursor image offset')
        if kind==2 and (hx>=w or hy>=h):raise ValueError('Cursor hotspot is outside the image')
        entries.append((w,h,hx,hy))
    # Pillow's CUR reader only handles DIB payloads. The ICO reader also supports
    # PNG payloads; convert directory metadata only, retaining cursor hotspots above.
    readable=bytearray(data)
    if kind==2:
        struct.pack_into('<H',readable,2,1)
        for i in range(count):struct.pack_into('<2H',readable,6+16*i+4,1,32)
    with Image.open(io.BytesIO(readable)) as source:
        image=source.convert('RGBA')
    entry=next((e for e in entries if e[:2]==image.size),None)
    if entry is None:raise ValueError('Cursor dimensions disagree')
    return image,(entry[2:4] if kind==2 else (image.width//2,image.height//2))

def decode(path):
    if path.stat().st_size>32*1024*1024:raise ValueError('Cursor file exceeds 32 MiB')
    data=path.read_bytes()
    if path.suffix.lower()=='.cur':
        im,hot=cursor_image(data);return [(im,hot,0)]
    if len(data)<12 or data[:4]!=b'RIFF' or data[8:12]!=b'ACON':raise ValueError('Not a RIFF animated cursor')
    end=struct.unpack_from('<I',data,4)[0]+8
    if end!=len(data):raise ValueError('Incorrect RIFF length')
    header=None;rates=None;sequence=None;images=[]
    for tag,value in chunks(data[12:]):
        if tag==b'anih':
            if len(value)!=36:raise ValueError('Unsupported animation header')
            header=struct.unpack('<9I',value)
        elif tag in (b'rate',b'seq '):
            if len(value)%4:raise ValueError('Malformed animation table')
            values=list(struct.unpack('<'+'I'*(len(value)//4),value))
            if tag==b'rate':rates=values
            else:sequence=values
        elif tag==b'LIST' and value[:4]==b'fram':
            images.extend(v for t,v in chunks(value[4:]) if t==b'icon')
    if not header:raise ValueError('Missing animation header')
    size,count,steps,w,h,bits,planes,jiffies,flags=header
    if size!=36 or not flags&1:raise ValueError('Only icon-based ANI cursors are supported')
    if not 1<=count<=256 or not 1<=steps<=1024 or len(images)!=count:raise ValueError('Invalid animation frame count')
    if flags&2:
        if sequence is None or len(sequence)!=steps:raise ValueError('Invalid animation sequence')
    else:sequence=[i%count for i in range(steps)]
    if rates is not None and len(rates)!=steps:raise ValueError('Invalid animation timing')
    if any(i>=count for i in sequence):raise ValueError('Animation references a missing frame')
    decoded=[cursor_image(blob) for blob in images]
    return [(*decoded[i],max(1,round((rates[n] if rates else jiffies)*1000/60))) for n,i in enumerate(sequence)]

def encode(frames):
    records=[];toc=[];offset=16+12*len(frames)
    for size,im,hot,delay in frames:
        payload=im.convert('RGBa').tobytes('raw','BGRa')
        chunk=struct.pack('<9I',36,0xfffd0002,size,1,im.width,im.height,*hot,delay)+payload
        toc.append(struct.pack('<3I',0xfffd0002,size,offset));records.append(chunk);offset+=len(chunk)
    return struct.pack('<4I',0x72756358,16,0x10000,len(frames))+b''.join(toc)+b''.join(records)

def sources(folder):
    files={}
    for p in sorted(folder.iterdir()):
        if p.is_file() and p.suffix.lower() in ('.ani','.cur'):
            key=re.sub(r'[^a-z0-9]+','_',p.stem.lower()).strip('_')
            if key not in files or p.suffix.lower()=='.ani':files[key]=p
    return {role:next((files[n] for n in names if n in files),None) for role,names in ROLES.items()}

def import_theme(folder):
    """Add native files beside originals; never overwrite a third-party native theme."""
    folder=Path(folder);marker=folder/'.gooba-windows-cursors.json'
    selected={k:v for k,v in sources(folder).items() if v}
    if not selected:return None
    if (folder/'cursors').exists() and not marker.is_file():return None
    if 'left_ptr' not in selected:raise ValueError('Windows cursor pack needs a normal/default pointer')
    if any(p.stat().st_size>32*1024*1024 for p in selected.values()):raise ValueError('Cursor file exceeds 32 MiB')
    fingerprint=hashlib.sha256(str(VERSION).encode()+b''.join(k.encode()+p.read_bytes() for k,p in sorted(selected.items()))).hexdigest()
    if marker.is_file():
        info=json.loads(marker.read_text())
        if info.get('fingerprint')==fingerprint and all((folder/'cursors'/r).is_file() for r in selected):return info
    with tempfile.TemporaryDirectory(prefix='.gooba-cursors-',dir=folder) as d:
        staging=Path(d)/'cursors';staging.mkdir();summary={}
        for role,path in selected.items():
            original=decode(path);frames=[]
            # Preserve native artwork. Larger sizes are resampled, not invented detail.
            for size in (16,24,32,48,64,96,128):
                for im,hot,delay in original:
                    scale=size/max(im.size);dims=(max(1,round(im.width*scale)),max(1,round(im.height*scale)))
                    hotspot=tuple(min(dims[i]-1,round(hot[i]*scale)) for i in (0,1))
                    frames.append((size,im.resize(dims,Image.Resampling.LANCZOS),hotspot,delay))
            (staging/role).write_bytes(encode(frames));summary[role]={'source':path.name,'frames':len(original),'durationMs':sum(f[2] for f in original)}
            for alias in ALIASES.get(role,[]):(staging/alias).symlink_to(role)
        # Missing roles inherit Adwaita; do not assign misleading role images.
        target=folder/'cursors';old=Path(d)/'previous'
        if target.exists():target.rename(old)
        try:staging.rename(target)
        except OSError:
            if old.exists():old.rename(target)
            raise
    if not (folder/'index.theme').exists():
        (folder/'index.theme').write_text('[Icon Theme]\nName='+folder.name.replace('_',' ')+'\nComment=Windows cursor pack imported by Gooba Shell\nInherits=Adwaita\n')
    info={'version':VERSION,'fingerprint':fingerprint,'roles':summary}
    tmp=marker.with_suffix('.tmp');tmp.write_text(json.dumps(info,indent=2)+'\n');tmp.replace(marker)
    return info
