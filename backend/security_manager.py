"""User-triggered worker lifecycle. Construction and status reads never start scans."""
import asyncio,json,os,signal,shutil,sys
from pathlib import Path
class Security:
 def __init__(self,base,emit):
  self.base=Path(base);self.emit=emit;self.task=None;self.proc=None
  self.state={'running':False,'status':'Idle · manual scans only','report':None}
  try:
   p=self.base/'security/latest.json'
   if p.stat().st_size<1024*1024:self.state['report']=json.loads(p.read_text())
  except (OSError,ValueError):pass
 def publish(self):self.emit({'security':dict(self.state)})
 def start(self,kind,path=''):
  if kind not in ('local','files','packages'):raise ValueError('Unknown security check')
  if self.task and not self.task.done():raise ValueError('A scan is already running')
  if kind=='files' and not path:raise ValueError('Select a file or directory first')
  self.state.update(running=True,status='Checking '+kind+'…',report=None);self.publish()
  self.task=asyncio.create_task(self.work(kind,path))
 async def work(self,kind,path):
  try:
   args=[sys.executable,str(Path(__file__).with_name('security_scan.py')),kind,'--path',path,'--supervised']
   if shutil.which('ionice'):args=['ionice','-c','3',*args]
   self.proc=await asyncio.create_subprocess_exec(*args,stdout=asyncio.subprocess.PIPE,stderr=asyncio.subprocess.PIPE,start_new_session=True)
   out,err=await asyncio.wait_for(self.proc.communicate(),900)
   if self.proc.returncode:raise ValueError('Security worker failed; no complete result is available.')
   report=json.loads(out);self.state.update(report=report,status='Finished · review findings and coverage')
   folder=self.base/'security';folder.mkdir(mode=0o700,parents=True,exist_ok=True)
   tmp=folder/'latest.tmp'
   fd=os.open(tmp,os.O_WRONLY|os.O_CREAT|os.O_TRUNC,0o600)
   with os.fdopen(fd,'w') as f:json.dump(report,f)
   tmp.chmod(0o600);tmp.replace(folder/'latest.json')
  except asyncio.CancelledError:self.state.update(status='Cancelled · incomplete scan',report=None)
  except (OSError,ValueError,asyncio.TimeoutError):self.state.update(status='Scan failed or timed out · no complete result',report=None)
  finally:
   if self.proc and self.proc.returncode is None:
    try:os.killpg(self.proc.pid,signal.SIGKILL)
    except ProcessLookupError:pass
    await self.proc.wait()
   self.proc=None;self.state['running']=False;self.publish()
 async def cancel(self):
  if self.task and not self.task.done():
   self.task.cancel();await asyncio.gather(self.task,return_exceptions=True)
   # A task cancelled before its first timeslice still needs its UI reset.
   self.state.update(running=False,status='Cancelled · incomplete scan',report=None);self.publish()
