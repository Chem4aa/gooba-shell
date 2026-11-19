"""Advertised display modes and crash-resistant, confirm-to-save layout previews."""
import asyncio,fcntl,json,math,os,re,subprocess,sys,time,uuid
from pathlib import Path
from core import atomic_json
MODE=re.compile(r'^(\d+)x(\d+)@([0-9.]+)(?:Hz)?$')

def mode(value):
    match=MODE.fullmatch(str(value))
    if not match:raise ValueError('Invalid display mode')
    w,h=int(match[1]),int(match[2]);hz=float(match[3])
    if not 100<=w<=16384 or not 100<=h<=16384 or not math.isfinite(hz) or not 1<=hz<=1000:raise ValueError('Invalid display mode')
    return w,h,hz

def logical(row):
    w,h,_=mode(row['mode'])
    if row['transform']%2:w,h=h,w
    return w/row['scale'],h/row['scale']

def describe(monitors):
    result=[]
    for m in monitors:
        modes=[]
        for raw in m.get('availableModes',[]):
            try:w,h,hz=mode(raw)
            except ValueError:continue
            canonical=f'{w}x{h}@{hz:g}'
            if canonical not in modes:modes.append(canonical)
        current=f"{m.get('width',0)}x{m.get('height',0)}@{m.get('refreshRate',60):g}"
        try:mode(current)
        except ValueError:
            if not modes:continue
            current=modes[0]
        if current not in modes:modes.insert(0,current)
        result.append(dict(name=m['name'],description=m.get('description',m['name']),mode=current,modes=modes,x=int(m.get('x',0)),y=int(m.get('y',0)),scale=m.get('scale',1) or 1,transform=int(m.get('transform',0)),enabled=not m.get('disabled',False),physicalWidth=m.get('physicalWidth',0),physicalHeight=m.get('physicalHeight',0)))
    return result

def validate(rows,available):
    if not isinstance(rows,list) or not rows or len(rows)>16:raise ValueError('No displays to apply')
    connected={r['name']:r for r in available}
    if len(rows)!=len(connected) or {r.get('name') for r in rows}!=set(connected):raise ValueError('Displays changed. Refresh the display list before applying.')
    clean=[]
    for r in rows:
        name=r['name'];known=connected[name]
        if not re.fullmatch(r'[A-Za-z0-9_.:-]+',name):raise ValueError('Unsupported output name')
        if r.get('mode') not in known['modes']:raise ValueError('Choose a mode advertised by '+name)
        scale=r.get('scale');transform=r.get('transform');enabled=r.get('enabled')
        if type(scale) not in (int,float) or not math.isfinite(scale) or not .5<=scale<=4:raise ValueError('Scale must be between 0.5 and 4')
        if type(transform) is not int or transform not in range(8):raise ValueError('Invalid orientation')
        if type(enabled) is not bool:raise ValueError('Invalid enabled state')
        for k in ('x','y'):
            if type(r.get(k)) is not int or abs(r[k])>32768:raise ValueError('Positions must be whole pixels between -32768 and 32768')
        row={k:r[k] for k in ('name','mode','x','y','scale','transform','enabled')}
        w,h=logical(row)
        if enabled and (abs(w-round(w))>.01 or abs(h-round(h))>.01):raise ValueError('This scale does not divide the selected resolution into whole logical pixels')
        clean.append(row)
    active=[r for r in clean if r['enabled']]
    if not active:raise ValueError('At least one display must remain enabled')
    for i,a in enumerate(active):
        aw,ah=logical(a)
        for b in active[i+1:]:
            bw,bh=logical(b)
            if min(a['x']+aw,b['x']+bw)>max(a['x'],b['x']) and min(a['y']+ah,b['y']+bh)>max(a['y'],b['y']):raise ValueError('Display rectangles overlap. Place them beside, above, or below each other.')
    return clean

def lua(rows):
    lines=['-- Display layout saved by Gooba Settings.']
    for r in sorted(rows,key=lambda r:not r['enabled']):
        if r['enabled']:
            lines.append('hl.monitor({output='+json.dumps(r['name'])+',mode='+json.dumps(r['mode'])+',position='+json.dumps(f"{r['x']}x{r['y']}")+',scale='+str(r['scale'])+',transform='+str(r['transform'])+',disabled=false})')
        else:lines.append('hl.monitor({output='+json.dumps(r['name'])+',disabled=true})')
    return '\n'.join(lines)+'\n'

class Displays:
    def __init__(self,base,runtime,run):
        self.base=Path(base);self.runtime=Path(runtime);self.run=run
        self.ticket=self.runtime/'display-preview.json';self.guard=self.runtime/'display-preview.lock'
    async def read(self):
        out,error=await self.run('hyprctl','-j','monitors','all')
        if error:raise ValueError('Cannot read connected displays: '+error)
        values=json.loads(out)
        if not isinstance(values,list):raise ValueError('Invalid compositor display response')
        return describe(values)
    def pending(self):
        try:return json.loads(self.ticket.read_text())
        except (OSError,ValueError):return None
    async def preview(self,rows):
        if self.pending():raise ValueError('Keep or revert the current preview first')
        before=await self.read();requested=validate(rows,before)
        token=uuid.uuid4().hex
        ticket={'token':token,'deadline':time.time()+20,'before':before,'requested':requested}
        atomic_json(self.ticket,ticket);self.ticket.chmod(0o600)
        try:
            # Independent process restores displays even if Quickshell crashes.
            subprocess.Popen([sys.executable,str(Path(__file__).resolve()),'--watch',str(self.ticket),token],stdin=subprocess.DEVNULL,stdout=subprocess.DEVNULL,stderr=subprocess.DEVNULL,start_new_session=True)
            _,error=await self.run('hyprctl','eval',lua(requested))
            if error:raise ValueError(error)
        except Exception:
            await self.revert();raise
        return ticket
    async def revert(self):
        with self.guard.open('a') as guard:
            fcntl.flock(guard,fcntl.LOCK_EX | fcntl.LOCK_NB)
            pending=self.pending()
            if not pending:return
            _,error=await self.run('hyprctl','eval',lua(pending['before']))
            if error:raise ValueError('Could not restore displays: '+error)
            self.ticket.unlink(missing_ok=True)
    async def keep(self):
        with self.guard.open('a') as guard:
            fcntl.flock(guard,fcntl.LOCK_EX | fcntl.LOCK_NB)
            pending=self.pending()
            if not pending or time.time()>=pending['deadline']:raise ValueError('Preview expired; refresh and try again')
            current=await self.read();expected=pending['requested'];lookup={r['name']:r for r in current}
            for r in expected:
                now=lookup.get(r['name'])
                if not now or now['enabled']!=r['enabled']:raise ValueError('Displays changed during preview')
                if not r['enabled']:continue
                w,h,hz=mode(r['mode']);nw,nh,nhz=mode(now['mode'])
                if (w,h)!=(nw,nh) or abs(hz-nhz)>1 or any(now[k]!=r[k] for k in ('x','y','transform')) or abs(now['scale']-r['scale'])>.001:raise ValueError('The compositor did not apply this layout. Revert and choose a supported mode.')
            saved=self.base/'displays.json';target=self.base/'hypr/displays.lua';target.parent.mkdir(parents=True,exist_ok=True)
            previous=saved.read_text() if saved.exists() else None
            existing=json.loads(previous) if previous else []
            merged=[r for r in existing if r['name'] not in {x['name'] for x in expected}]+expected
            if target.exists():target.with_suffix('.lua.previous').write_bytes(target.read_bytes())
            old_lua=target.read_bytes() if target.exists() else None
            try:
                atomic_json(saved,merged)
                tmp=target.with_suffix('.tmp');tmp.write_text(lua(merged));tmp.replace(target)
            except Exception:
                if previous is None:saved.unlink(missing_ok=True)
                else:saved.write_text(previous)
                if old_lua is None:target.unlink(missing_ok=True)
                else:target.write_bytes(old_lua)
                raise
            self.ticket.unlink(missing_ok=True)

def watchdog(path,token):
    path=Path(path)
    try:data=json.loads(path.read_text())
    except (OSError,ValueError):return
    time.sleep(max(0,data['deadline']-time.time()))
    with path.with_name('display-preview.lock').open('a') as guard:
        fcntl.flock(guard,fcntl.LOCK_EX)
        try:data=json.loads(path.read_text())
        except (OSError,ValueError):return
        if data['token']!=token:return
        # Retry briefly on a transient IPC failure, retaining the recovery ticket.
        for _ in range(3):
            try:
                proc=subprocess.run(['hyprctl','eval',lua(data['before'])],capture_output=True,timeout=5)
                if proc.returncode==0:path.unlink(missing_ok=True);return
            except (OSError,subprocess.TimeoutExpired):pass
            time.sleep(1)

if __name__=='__main__' and len(sys.argv)==4 and sys.argv[1]=='--watch':watchdog(sys.argv[2],sys.argv[3])
