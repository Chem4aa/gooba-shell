"""Recoverable scratch document and explicit, conflict-checked UTF-8 file saves."""
import hashlib,json,os,tempfile,re,base64
from urllib.parse import urlparse,unquote
from pathlib import Path
from core import atomic_json
LIMIT=1024*1024

def digest(data):return hashlib.sha256(data).hexdigest()
def checked_text(text):
    if not isinstance(text,str) or len(text.encode('utf-8'))>LIMIT:raise ValueError('Notepad supports text files up to 1 MiB')
    return text
class Notes:
    def __init__(self,folder):self.folder=folder;self.draft=folder/'draft.json'
    def current(self):
        if self.draft.exists():return json.loads(self.draft.read_text())
        return {'text':'','path':'','revision':'','savedText':''}
    def remember(self,msg):
        data={k:str(msg.get(k,'')) for k in ('text','path','revision','savedText')}
        checked_text(data['text']);checked_text(data['savedText']);atomic_json(self.draft,data)
        self.draft.chmod(0o600)
        return data
    def open(self,name):
        path=Path(name).expanduser().resolve()
        if not path.is_file() or path.stat().st_size>LIMIT:raise ValueError('Choose a text file up to 1 MiB')
        raw=path.read_bytes();text=raw.decode('utf-8')
        if '\0' in text:raise ValueError('This is not a plain text file')
        return self.remember({'text':text,'savedText':text,'path':str(path),'revision':digest(raw)})
    def save(self,msg):
        text=checked_text(msg['text']);name=str(msg.get('path','')).strip()
        if not name:raise ValueError('Enter a file path to save')
        path=Path(name).expanduser().resolve();revision=msg.get('revision','')
        if path.exists() and (not path.is_file() or not revision or digest(path.read_bytes())!=revision):
            raise ValueError('File exists or changed outside Notepad. Open it first, or save to a different filename.')
        if path.suffix.lower() in ('.html','.htm'):
            def embed(match):
                source=match.group(1)
                if not source.startswith('file:'):return match.group(0)
                image=Path(unquote(urlparse(source).path)).resolve()
                if not image.is_relative_to((self.folder/'images').resolve()) or not image.is_file():return match.group(0)
                return 'src="data:image/png;base64,'+base64.b64encode(image.read_bytes()).decode()+'"'
            text=checked_text(re.sub(r'src="([^"]+)"',embed,text))
        data=text.encode('utf-8');mode=path.stat().st_mode & 0o777 if path.exists() else 0o600
        fd,tmp=tempfile.mkstemp(prefix='.'+path.name,dir=path.parent)
        try:
            with os.fdopen(fd,'wb') as f:f.write(data);f.flush();os.fsync(f.fileno())
            os.chmod(tmp,mode);os.replace(tmp,path)
        finally:
            if os.path.exists(tmp):os.unlink(tmp)
        return self.remember({'text':text,'savedText':text,'path':str(path),'revision':digest(data)})

# Multi-document recovery is separate from explicitly saved files.
def session(notes):
    path=notes.folder/'session.json'
    if path.exists():return json.loads(path.read_text())
    return {'active':0,'tabs':[dict(notes.current(),id='recovered')]}

def remember_session(notes,msg):
    tabs=msg.get('tabs',[])
    if not isinstance(tabs,list) or not 1<=len(tabs)<=24:raise ValueError('Keep between 1 and 24 tabs')
    clean=[]
    for tab in tabs:
        entry={k:str(tab.get(k,'')) for k in ('id','text','path','revision','savedText')}
        checked_text(entry['text']);checked_text(entry['savedText']);clean.append(entry)
    if len(json.dumps(clean).encode())>16*1024*1024:raise ValueError('Notes session is too large')
    atomic_json(notes.folder/'session.json',{'tabs':clean,'active':max(0,min(len(clean)-1,int(msg.get('active',0))))})
    (notes.folder/'session.json').chmod(0o600)

async def clipboard_image(notes):
    import asyncio,io,time
    from PIL import Image,ImageOps
    proc=await asyncio.create_subprocess_exec('wl-paste','--no-newline','--type','image/png',stdout=asyncio.subprocess.PIPE,stderr=asyncio.subprocess.PIPE)
    try:data,error=await asyncio.wait_for(proc.communicate(),5)
    except asyncio.TimeoutError:
        proc.kill();await proc.wait();raise ValueError('Clipboard timed out')
    if proc.returncode:return None
    if len(data)>24*1024*1024:raise ValueError('Clipboard image is too large')
    with Image.open(io.BytesIO(data)) as im:
        if im.width*im.height>50_000_000:raise ValueError('Clipboard image is too large')
        im=ImageOps.exif_transpose(im).convert('RGBA');im.thumbnail((1600,1600))
        path=notes.folder/'images'/f'{time.time_ns()}.png';path.parent.mkdir(parents=True,exist_ok=True);im.save(path)
    return {'url':path.as_uri(),'width':im.width,'height':im.height}
