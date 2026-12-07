"""On-demand hardware replay. No encoder, poller, or capture while disabled."""
import asyncio,json,os,re,shutil,signal,tempfile,time
from pathlib import Path

PROFILES={
 'efficient':{'size':'1280x720','fps':30,'kbps':4000,'label':'Efficient · 720p / 30 FPS'},
 'balanced':{'size':'1920x1080','fps':30,'kbps':8000,'label':'Balanced · 1080p / 30 FPS'},
 'smooth':{'size':'1920x1080','fps':60,'kbps':12000,'label':'Smooth · 1080p / 60 FPS'},
}
DURATIONS=(15,30,60,120,300)

def arguments(monitor,seconds,profile,audio,folder,socket):
 if not isinstance(monitor,str) or not re.fullmatch(r'[A-Za-z0-9][A-Za-z0-9_.:-]*',monitor):raise ValueError('Select a connected monitor')
 if type(seconds) is not int or seconds not in DURATIONS:raise ValueError('Choose 15, 30, 60, 120 or 300 seconds')
 if profile not in PROFILES:raise ValueError('Unknown replay quality')
 p=PROFILES[profile]
 args=['gpu-screen-recorder','-w',monitor,'-r',str(seconds),'-replay-storage','ram','-restart-replay-on-save','no','-c','mp4','-k','h264','-encoder','gpu','-fallback-cpu-encoding','no','-tune','performance','-bm','cbr','-q',str(p['kbps']),'-s',p['size'],'-f',str(p['fps']),'-fm','vfr','-keyint','2','-exclude-metadata','yes','-ipc',str(socket),'-o',str(folder)]
 if audio:args+=['-a','default_output','-ac','aac','-ab','128']
 return args

async def request(socket,name,data=None):
 writer=None
 try:
  reader,writer=await asyncio.open_unix_connection(str(socket),limit=65536)
  writer.write((json.dumps({'id':1,'name':name,'data':data})+'\n').encode());await writer.drain()
  response=json.loads(await reader.readline())
  if response.get('id')!=1 or response.get('result')!='ok':raise ValueError(str(response.get('data','Recorder rejected the request')))
  return response.get('data')
 finally:
  if writer:
   writer.close();await writer.wait_closed()

class Replay:
 def __init__(self,folder,runtime,emit):
  self.folder=Path(folder);self.runtime=Path(runtime);self.emit=emit
  self.process=None;self.watcher=None;self.save_task=None;self.directory=None;self.socket=None
  self.starting=False;self.stopping=False;self.saving=False;self.started=0;self.monitor='';self.seconds=60;self.profile='balanced';self.audio=True;self.last='';self.error='';self.log=None
 def status(self):
  p=PROFILES[self.profile]
  return {'active':self.process is not None and self.process.returncode is None and not self.starting,'starting':self.starting,'stopping':self.stopping,'saving':self.saving,'available':bool(shutil.which('gpu-screen-recorder')),'monitor':self.monitor,'seconds':self.seconds,'profile':self.profile,'audio':self.audio,'started':self.started,'path':self.last,'error':self.error,'estimatedBufferMiB':round((p['kbps']+(128 if self.audio else 0))*self.seconds/8/1024,1)}
 def busy(self):return self.process is not None or self.starting or self.stopping
 def publish(self):self.emit({'replay':self.status()})
 async def start(self,monitor,seconds=60,profile='balanced',audio=True):
  if self.busy():raise ValueError('Instant Replay is already running')
  arguments(monitor,seconds,profile,audio,self.folder,'check')
  if not shutil.which('gpu-screen-recorder'):raise ValueError('Install GPU Screen Recorder with IPC support to use Instant Replay')
  self.folder.mkdir(parents=True,exist_ok=True);self.runtime.mkdir(parents=True,exist_ok=True)
  self.directory=Path(tempfile.mkdtemp(prefix='replay-',dir=self.runtime));self.socket=self.directory/'control.sock'
  self.log=self.runtime/'replay.log';self.monitor=monitor;self.seconds=seconds;self.profile=profile;self.audio=audio;self.error='';self.starting=True;self.stopping=False;self.publish()
  try:
   with self.log.open('wb') as log:
    self.process=await asyncio.create_subprocess_exec(*arguments(monitor,seconds,profile,audio,self.folder,self.socket),stdout=log,stderr=log,start_new_session=True)
   self.watcher=asyncio.create_task(self.watch(self.process))
   # No recurring polling once the recorder is ready. IPC confirms completed saves.
   for _ in range(100):
    if self.process is None or self.process.returncode is not None:raise ValueError('Recorder could not start. '+self.error)
    if self.socket.exists():
     self.started=time.time();self.starting=False;self.publish();return
    await asyncio.sleep(.1)
   raise ValueError('Recorder IPC did not become ready. A recent GPU Screen Recorder with -ipc support is required.')
  except BaseException:
   await self.stop();raise
  finally:self.starting=False;self.publish()
 async def watch(self,proc):
  code=await proc.wait();expected=self.stopping
  if self.process is proc:self.process=None
  if not expected:
   self.error='Replay stopped (exit '+str(code)+'). See '+str(self.log)
   self.emit({'replayError':self.error})
  self.started=0;self.cleanup();self.publish()
 def save(self):
  if not self.status()['active'] or self.stopping:raise ValueError('Enable Instant Replay before saving a clip')
  if self.saving:return
  if time.time()-self.started<2:raise ValueError('Buffer is warming up; wait at least two seconds')
  self.saving=True;self.error='';self.publish();self.save_task=asyncio.create_task(self.save_clip())
 async def save_clip(self):
  try:
   result=await asyncio.wait_for(request(self.socket,'save-replay'),120)
   path=Path(result).resolve() if isinstance(result,str) and result else None
   if path is None or not path.is_relative_to(self.folder.resolve()) or path.suffix.lower()!='.mp4' or not path.is_file() or path.stat().st_size==0:raise ValueError('Recorder did not return a valid saved clip')
   self.last=str(path);self.emit({'replaySaved':self.last,'notice':'Clip saved: '+self.last})
  except asyncio.CancelledError:raise
  except Exception as error:
   self.error='Clip save failed: '+(str(error) or 'timed out; check the Clips folder before retrying');self.emit({'replayError':self.error})
  finally:self.saving=False;self.publish()
 def cleanup(self):
  if self.directory:shutil.rmtree(self.directory,ignore_errors=True);self.directory=None
 async def stop(self):
  self.stopping=True;self.publish()
  try:
   if self.save_task and not self.save_task.done():
    # Finish a save already requested before discarding the replay buffer.
    try:await asyncio.wait_for(asyncio.shield(self.save_task),125)
    except asyncio.TimeoutError:self.save_task.cancel();await asyncio.gather(self.save_task,return_exceptions=True)
   proc=self.process
   if proc and proc.returncode is None:
    try:proc.send_signal(signal.SIGINT)
    except ProcessLookupError:pass
    try:await asyncio.wait_for(asyncio.shield(self.watcher),15)
    except asyncio.TimeoutError:
     try:proc.kill()
     except ProcessLookupError:pass
     await self.watcher
  finally:
   self.process=None;self.starting=False;self.stopping=False;self.started=0;self.cleanup();self.publish()
