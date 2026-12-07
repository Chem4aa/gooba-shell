"""Stable GitHub releases only; explicit install, bounded downloads, atomic backup swap."""
import argparse,ast,asyncio,ctypes,fcntl,hashlib,json,os,re,shutil,sys,tarfile,tempfile,time,urllib.error,urllib.parse,urllib.request,uuid
from pathlib import Path,PurePosixPath
REPO='Chem4aa/gooba-shell'
API='https://api.github.com/repos/'+REPO+'/releases/latest'
ROOT=Path(__file__).resolve().parents[1]
MAX_ARCHIVE=64*1024*1024
REQUIRED=['shell.qml','files.qml','backend/service.py','backend/core.py','ui/Store.qml','ui/qmldir','install.py','VERSION']
REQUIRED+=['bin/'+n for n in ('isle','islectl','isle-lock','isle-benchmark','gooba-files','gooba-wallpapers')]

def version(text):
 m=re.fullmatch(r'v?(0|[1-9]\d*)\.(0|[1-9]\d*)\.(0|[1-9]\d*)(-dev)?',text.strip())
 if not m:raise ValueError('Expected a version such as v1.2.3')
 return (*map(int,m.groups()[:3]),0 if m[4] else 1)
def installed(root=ROOT):
 try:return (root/'VERSION').read_text().strip()
 except OSError:return '0.0.0-dev'
def safe_url(url):
 u=urllib.parse.urlsplit(url)
 if u.scheme!='https' or u.username or u.password or u.port not in (None,443) or u.hostname not in ('api.github.com','github.com','release-assets.githubusercontent.com','objects.githubusercontent.com'):raise ValueError('Unexpected release download host')
 return url
class Redirect(urllib.request.HTTPRedirectHandler):
 def redirect_request(self,req,fp,code,msg,headers,newurl):return super().redirect_request(req,fp,code,msg,headers,safe_url(newurl))
def fetch(url,limit):
 request=urllib.request.Request(safe_url(url),headers={'User-Agent':'Gooba-Shell-Updater','Accept':'application/vnd.github+json' if url==API else 'application/octet-stream'})
 with urllib.request.build_opener(Redirect).open(request,timeout=20) as response:
  data=bytearray();deadline=time.monotonic()+120
  while True:
   if time.monotonic()>deadline:raise ValueError('Download timed out')
   chunk=response.read(min(65536,limit+1-len(data)))
   if not chunk:break
   data.extend(chunk)
   if len(data)>limit:raise ValueError('Release download exceeds size limit')
  return bytes(data)
def release(data,current):
 tag=data.get('tag_name','');new=version(tag)
 if new[-1]!=1 or data.get('draft') or data.get('prerelease'):raise ValueError('Only stable, published releases are supported')
 name='gooba-shell-'+tag+'.tar.gz';assets={a.get('name'):a for a in data.get('assets',[])}
 archive=assets.get(name);checksum=assets.get(name+'.sha256');urls=[]
 for asset in (archive,checksum):
  if asset:
   url=asset.get('browser_download_url','');safe_url(url)
   if not url.startswith('https://github.com/'+REPO+'/releases/download/'+urllib.parse.quote(tag,safe='')+'/'):raise ValueError('Asset does not belong to the expected release')
   urls.append(url)
 return {'tag':tag,'available':new>version(current),'installable':bool(archive and checksum),'archive':urls[0] if archive and checksum else '', 'checksum':urls[1] if archive and checksum else '', 'url':'https://github.com/'+REPO+'/releases/tag/'+urllib.parse.quote(tag,safe=''),'notes':str(data.get('body') or '')[:6000]}
def check(root=ROOT):return release(json.loads(fetch(API,1024*1024)),installed(root))
def unpack(archive,dest,tag):
 dest.mkdir(parents=True)
 with tarfile.open(archive,'r:gz') as tar:
  members=[];total=0
  for member in tar:
   total+=member.size
   if len(members)>=20000 or total>256*1024*1024:raise ValueError('Release expands beyond the installation limit')
   members.append(member)
  seen=set();links=[]
  for member in members:
   parts=PurePosixPath(member.name).parts
   if not parts or parts[0]!='gooba-shell' or '..' in parts or PurePosixPath(member.name).is_absolute():raise ValueError('Invalid release path')
   if len(parts)==1:
    if not member.isdir():raise ValueError('Invalid archive root')
    continue
   rel=Path(*parts[1:]);key=str(rel)
   if key in seen:raise ValueError('Duplicate release entry')
   seen.add(key);out=dest/rel
   if member.issym():links.append((out,member.linkname));continue
   if not (member.isdir() or member.isfile()):raise ValueError('Unsupported archive entry')
   out.parent.mkdir(parents=True,exist_ok=True)
   if member.isdir():out.mkdir(exist_ok=True)
   else:
    with tar.extractfile(member) as source,out.open('xb') as target:shutil.copyfileobj(source,target)
    out.chmod(0o755 if member.mode&0o111 else 0o644)
  for out,target in links:
   if Path(target).is_absolute():raise ValueError('Absolute release symlink')
   out.parent.mkdir(parents=True,exist_ok=True);out.symlink_to(target)
  for out,_ in links:
   try:resolved=out.resolve(strict=True)
   except (OSError,RuntimeError):raise ValueError('Invalid release symlink')
   if not resolved.is_relative_to(dest.resolve()):raise ValueError('Escaping release symlink')
 for name in REQUIRED:
  if not (dest/name).is_file() or (dest/name).is_symlink():raise ValueError('Release is missing a required regular file: '+name)
 if version(installed(dest))!=version(tag):raise ValueError('Archive version does not match its release')
 for path in (dest/'backend').rglob('*.py'):ast.parse(path.read_text(),filename=str(path))

def exchange(a,b):
 lib=ctypes.CDLL(None,use_errno=True)
 if not hasattr(lib,'renameat2'):raise ValueError('Atomic directory exchange is unavailable on this system')
 if lib.renameat2(-100,os.fsencode(a),-100,os.fsencode(b),2)!=0:raise OSError(ctypes.get_errno(),'Could not atomically replace shell; old installation retained')
def install(base,tag):
 base=Path(base).resolve();app=base/'app'
 if not app.is_dir() or app.is_symlink() or not (base/'install.json').is_file():raise ValueError('Updater requires an installed shell with install.json')
 with (base/'update.lock').open('a') as lock:
  fcntl.flock(lock,fcntl.LOCK_EX|fcntl.LOCK_NB)
  info=check(app)
  if info['tag']!=tag or not info['available'] or not info['installable']:raise ValueError('Release changed or is not installable; check for updates again')
  digest=fetch(info['checksum'],4096).decode().split()
  if not digest or not re.fullmatch('[0-9a-fA-F]{64}',digest[0]):raise ValueError('Invalid release checksum')
  data=fetch(info['archive'],MAX_ARCHIVE)
  if hashlib.sha256(data).hexdigest()!=digest[0].lower():raise ValueError('Release checksum mismatch; nothing installed')
  backup=base/'backups/updates'/(time.strftime('%Y%m%d-%H%M%S')+'-'+uuid.uuid4().hex[:8]);backup.mkdir(parents=True,mode=0o700)
  committed=False
  try:
   with tempfile.TemporaryDirectory(prefix='gooba-release-',dir=base) as d:
    archive=Path(d)/'release.tar.gz';archive.write_bytes(data);unpack(archive,backup/'app',tag)
   for name in ('settings.json','shortcuts.json','files.json','install.json'):
    if (base/name).is_file():shutil.copy2(base/name,backup/name)
   if (base/'hypr').is_dir():shutil.copytree(base/'hypr',backup/'hypr')
   exchange(app,backup/'app');committed=True
   # Keep only the 2 most recent update rollback snapshots to avoid unbounded disk growth.
   updates_dir=base/'backups/updates'
   if updates_dir.is_dir():
    old=sorted([d for d in updates_dir.iterdir() if d.is_dir()],key=lambda d:d.stat().st_mtime,reverse=True)[2:]
    for stale in old:shutil.rmtree(stale,ignore_errors=True)
   return {'installed':tag,'backup':str(backup),'restartRequired':True}
  finally:
   if not committed:shutil.rmtree(backup,ignore_errors=True)

class Updates:
 def __init__(self,base,config,emit):
  self.base=Path(base);self.config=config;self.emit=emit;self.task=None;self.proc=None
  self.state={'busy':False,'installed':installed(self.base/'app'),'status':'Not checked yet','release':None,'restartRequired':False}
  self.last=0;self.notified=''
  try:self.last=float(json.loads((self.base/'update-check.json').read_text()).get('attempt',0))
  except (OSError,ValueError,TypeError):pass
 def publish(self):self.emit({'updates':dict(self.state)})
 def start(self,action,tag=''):
  if self.state['busy']:return
  self.state.update(busy=True,status='Checking releases…' if action=='check' else 'Downloading and installing…');self.publish()
  self.task=asyncio.create_task(self.work(action,tag))
 async def work(self,action,tag):
  try:
   if action=='check':
    self.last=time.time()
    from core import atomic_json
    atomic_json(self.base/'update-check.json',{'attempt':self.last})
   args=[sys.executable,str(ROOT/'backend/updates.py'),action,'--base',str(self.base),'--tag',tag]
   self.proc=await asyncio.create_subprocess_exec(*args,stdout=asyncio.subprocess.PIPE,stderr=asyncio.subprocess.PIPE)
   out,err=await asyncio.wait_for(self.proc.communicate(),360)
   result=json.loads(out)
   if self.proc.returncode or result.get('error'):raise ValueError(result.get('error','Update operation failed'))
   if action=='check':
    self.state.update(release=result,status=('New release '+result['tag']+(' is available' if result['installable'] else ' needs compatible release assets')) if result['available'] else 'You are up to date',checked=time.time())
    if result['available'] and self.notified!=result['tag']:
     self.notified=result['tag'];self.emit({'updateAvailable':result['tag']})
   else:self.state.update(result,status='Update installed. Restart the shell to load it.')
  except asyncio.CancelledError:raise
  except (OSError,ValueError,asyncio.TimeoutError) as error:self.state['status']=str(error) or 'Update request timed out'
  finally:
   if self.proc and self.proc.returncode is None:self.proc.kill();await self.proc.wait()
   self.proc=None;self.state['busy']=False;self.publish()
 async def loop(self):
  await asyncio.sleep(60)
  while True:
   if self.config.data.get('updates',{}).get('automatic',True) and not self.state['restartRequired'] and time.time()-self.last>=86400 and not self.state['busy']:self.start('check')
   await asyncio.sleep(60)
 async def close(self):
  if self.task and not self.task.done():self.task.cancel();await asyncio.gather(self.task,return_exceptions=True)
if __name__=='__main__':
 p=argparse.ArgumentParser();p.add_argument('action',choices=['check','install']);p.add_argument('--base',type=Path,required=True);p.add_argument('--tag',default='');a=p.parse_args()
 try:print(json.dumps(check(a.base/'app') if a.action=='check' else install(a.base,a.tag)))
 except Exception as error:
  message='Repository is private, unavailable, or has no stable releases yet.' if isinstance(error,urllib.error.HTTPError) and error.code==404 else 'GitHub rate limit reached; try later.' if isinstance(error,urllib.error.HTTPError) and error.code in (403,429) else str(error)
  print(json.dumps({'error':message}));sys.exit(1)
