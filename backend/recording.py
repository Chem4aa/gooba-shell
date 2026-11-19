"""Own a single user-requested recorder and finalize it before shutdown."""
import asyncio,datetime,shutil,signal
from pathlib import Path

class Recorder:
    def __init__(self,folder,emit):
        self.folder=folder;self.emit=emit;self.process=None;self.path=None;self.task=None;self.log=None;self.stopping=False
    def status(self):
        return {'active':self.process is not None and self.process.returncode is None,'path':str(self.path or ''),'stopping':self.stopping,'available':bool(shutil.which('gpu-screen-recorder'))}
    async def start(self,monitor,audio):
        if self.status()['active']:raise ValueError('A recording is already running')
        if not shutil.which('gpu-screen-recorder'):raise ValueError('Install gpu-screen-recorder to enable recording')
        self.folder.mkdir(parents=True,exist_ok=True)
        self.path=self.folder/('Gooba-'+datetime.datetime.now().strftime('%Y%m%d-%H%M%S-%f')+'.mp4')
        self.log=self.path.with_suffix('.log');log=self.log.open('wb');self.stopping=False
        args=['gpu-screen-recorder','-w',monitor,'-f','60','-c','mp4','-k','h264','-o',str(self.path)]
        if audio:args+=['-a','default_output']
        try:self.process=await asyncio.create_subprocess_exec(*args,stdout=log,stderr=log,start_new_session=True)
        finally:log.close()
        self.emit({'recording':self.status()});self.task=asyncio.create_task(self.watch(self.process,self.path,self.log))
    async def watch(self,proc,path,log):
        code=await proc.wait()
        if self.process is proc:self.process=None;self.stopping=False
        self.emit({'recording':self.status()})
        if code==0 and path.exists() and path.stat().st_size>0:self.emit({'notice':'Recording saved: '+str(path)})
        else:
            self.emit({'error':'Recording did not finish successfully. See '+str(log),'recordingError':'The recorder stopped unexpectedly. Details: '+str(log)})
    async def stop(self):
        proc=self.process
        if proc is None or proc.returncode is not None:return
        self.stopping=True;self.emit({'recording':self.status()});proc.send_signal(signal.SIGINT)
        try:await asyncio.wait_for(asyncio.shield(self.task),20)
        except asyncio.TimeoutError:
            proc.terminate()
            try:await asyncio.wait_for(asyncio.shield(self.task),5)
            except asyncio.TimeoutError:proc.kill();await self.task
