import asyncio,io,json,os,shutil,signal,sys,tempfile,time,unittest
from pathlib import Path
from unittest.mock import AsyncMock,patch
ROOT=Path(__file__).resolve().parents[1];sys.path.insert(0,str(ROOT/'backend'))
from replay import Replay,arguments,PROFILES,DURATIONS,request
from core import Config

class ArgumentsTests(unittest.TestCase):
 def test_all_profiles_use_one_gpu_encoder_and_ram(self):
  for profile in PROFILES:
   for seconds in DURATIONS:
    for audio in (True,False):
     with self.subTest(profile=profile,seconds=seconds,audio=audio):
      args=arguments('DP-1',seconds,profile,audio,Path('/tmp/a b'),'socket')
      opts=dict(zip(args[1::2],args[2::2]))
      self.assertEqual(opts['-encoder'],'gpu');self.assertEqual(opts['-fallback-cpu-encoding'],'no')
      self.assertEqual(opts['-replay-storage'],'ram');self.assertEqual(opts['-restart-replay-on-save'],'no')
      self.assertEqual(opts['-bm'],'cbr');self.assertEqual('-a' in opts,audio)
      self.assertEqual(opts['-r'],str(seconds));self.assertEqual(opts['-o'],'/tmp/a b')
 def test_invalid_arguments(self):
  for monitor,seconds,profile in [('-bad',60,'balanced'),('DP-1;foo',60,'balanced'),('DP-1',True,'balanced'),('DP-1',61,'balanced'),('DP-1',60,'unsafe')]:
   with self.assertRaises(ValueError):arguments(monitor,seconds,profile,True,Path('/tmp'),'socket')
 def test_preferences_persist_without_auto_start(self):
  with tempfile.TemporaryDirectory() as d:
   cfg=Config(Path(d)/'settings.json');cfg.change('replay.seconds','120');cfg.change('replay.profile','efficient');cfg.change('replay.audio',False)
   self.assertEqual(Config(cfg.path).data['replay'],{'seconds':'120','profile':'efficient','audio':False})
   self.assertNotIn('enabled',cfg.data['replay'])
   with self.assertRaises(ValueError):cfg.change('replay.profile','bad')

class Fake:
 def __init__(self):self.returncode=None;self.done=asyncio.Event();self.signals=[];self.pid=999999
 async def wait(self):await self.done.wait();return self.returncode
 def finish(self,code):self.returncode=code;self.done.set()
 def send_signal(self,sig):self.signals.append(sig);self.finish(0)
 def kill(self):self.finish(-9)

class LifecycleTests(unittest.IsolatedAsyncioTestCase):
 async def asyncSetUp(self):
  self.tmp=tempfile.TemporaryDirectory();self.base=Path(self.tmp.name);self.events=[];self.r=Replay(self.base/'clips',self.base/'run',self.events.append);self.proc=Fake()
  async def spawn(*args,**kwargs):
   Path(args[args.index('-ipc')+1]).touch();self.args=args;return self.proc
  self.which=patch('replay.shutil.which',return_value='/usr/bin/gpu-screen-recorder');self.which.start()
  self.spawn=patch('replay.asyncio.create_subprocess_exec',side_effect=spawn);self.mock_spawn=self.spawn.start()
 async def asyncTearDown(self):
  await self.r.stop();self.spawn.stop();self.which.stop();self.tmp.cleanup()
 async def start(self):
  await self.r.start('DP-1');self.r.started=time.time()-65
 async def test_off_does_no_work(self):
  self.assertFalse(self.r.status()['active']);self.assertIsNone(self.r.watcher);self.assertIsNone(self.r.save_task);self.mock_spawn.assert_not_called()
 async def test_start_stop_owns_only_one_process(self):
  await self.start();self.assertTrue(self.r.status()['active']);self.assertEqual(self.r.monitor,'DP-1')
  with self.assertRaises(ValueError):await self.r.start('DP-2')
  self.assertEqual(self.mock_spawn.call_count,1);directory=self.r.directory
  await self.r.stop();self.assertEqual(self.proc.signals,[signal.SIGINT]);self.assertFalse(directory.exists());self.assertFalse(self.r.status()['active'])
  await self.r.stop();self.assertFalse(any('replayError' in e for e in self.events))
 async def test_save_waits_for_completion_and_keeps_buffer(self):
  await self.start();clip=self.r.folder/'clip.mp4';clip.write_bytes(b'fake-payload-for-control-test')
  gate=asyncio.Event()
  async def reply(*args):await gate.wait();return str(clip)
  with patch('replay.request',side_effect=reply) as ipc:
   self.r.save();task=self.r.save_task;self.r.save();self.assertIs(task,self.r.save_task)
   await asyncio.sleep(0);self.assertFalse(any('replaySaved' in e for e in self.events));gate.set();await task
   self.assertEqual(ipc.call_count,1);self.assertTrue(self.r.status()['active']);self.assertEqual(self.r.last,str(clip))
   self.assertTrue(any(e.get('replaySaved')==str(clip) for e in self.events))
 async def test_no_buffer_or_warmup_not_saved(self):
  with self.assertRaises(ValueError):self.r.save()
  await self.r.start('DP-1')
  with self.assertRaises(ValueError):self.r.save()
 async def test_failed_save_is_not_announced_as_success(self):
  await self.start()
  with patch('replay.request',AsyncMock(side_effect=ValueError('disk full'))):self.r.save();await self.r.save_task
  self.assertIn('disk full',self.r.error);self.assertFalse(self.r.saving);self.assertFalse(any('replaySaved' in e for e in self.events));self.assertTrue(self.r.status()['active'])
 async def test_invalid_saved_paths(self):
  await self.start();outside=self.base/'outside.mp4';outside.write_bytes(b'x')
  for value in (str(outside),'',None,str(self.r.folder/'absent.mp4')):
   with patch('replay.request',AsyncMock(return_value=value)):self.r.save();await self.r.save_task
   self.assertIn('valid saved clip',self.r.error)
  self.assertFalse(any('replaySaved' in e for e in self.events))
 async def test_crash_is_reported_and_releases_runtime(self):
  await self.start();directory=self.r.directory;self.proc.finish(1);await self.r.watcher
  self.assertFalse(self.r.busy());self.assertFalse(directory.exists());self.assertTrue(any('replayError' in e for e in self.events))
 async def test_missing_binary(self):
  with patch('replay.shutil.which',return_value=None):
   with self.assertRaises(ValueError):await self.r.start('DP-1')
  self.mock_spawn.assert_not_called()
 async def test_spawn_failure_cleans_runtime(self):
  with patch('replay.asyncio.create_subprocess_exec',AsyncMock(side_effect=OSError('denied'))):
   with self.assertRaises(OSError):await self.r.start('DP-1')
  self.assertFalse(self.r.busy());self.assertIsNone(self.r.directory)
 async def test_stop_finishes_pending_save(self):
  await self.start();clip=self.r.folder/'clip.mp4';clip.write_bytes(b'x')
  with patch('replay.request',AsyncMock(return_value=str(clip))):self.r.save();await self.r.stop()
  self.assertEqual(self.r.last,str(clip));self.assertFalse(self.r.saving)

class ProtocolTests(unittest.IsolatedAsyncioTestCase):
 async def test_ipc_success_and_errors_close_socket(self):
  for response in ({'id':1,'result':'ok','data':'clip.mp4'},{'id':1,'result':'error','data':'disk full'},{'id':2,'result':'ok'}):
   reader=asyncio.StreamReader();reader.feed_data((json.dumps(response)+'\n').encode());reader.feed_eof()
   class Writer:
    closed=False;payload=None
    def write(self,data):self.payload=json.loads(data)
    async def drain(self):pass
    def close(self):self.closed=True
    async def wait_closed(self):pass
   writer=Writer()
   with patch('replay.asyncio.open_unix_connection',AsyncMock(return_value=(reader,writer))):
    if response['result']=='ok' and response['id']==1:self.assertEqual(await request('socket','save-replay'),'clip.mp4')
    else:
     with self.assertRaises(ValueError):await request('socket','save-replay')
   self.assertTrue(writer.closed);self.assertEqual(writer.payload['name'],'save-replay')

class UiTests(unittest.TestCase):
 def test_overlay_capture_controls_load(self):
  from tests.test_profile_editor import UiTests
  with tempfile.TemporaryDirectory() as d:
   root=Path(d);shutil.copytree(ROOT/'ui',root/'ui')
   UiTests.run_qml(self,root,'''import QtQuick
import Quickshell
import "ui"
ShellRoot {
 FloatingWindow{visible:true;implicitWidth:1120;implicitHeight:250;CaptureBar{anchors.fill:parent;anchors.margins:16}}
 Component.onCompleted:{Store.state.monitors=[{name:"DP-1",focused:true}];Store.replay={active:true,starting:false,stopping:false,saving:false,available:true,monitor:"DP-1",seconds:60,profile:"balanced",error:"",estimatedBufferMiB:59.5};}
 Timer{interval:400;running:true;onTriggered:Qt.quit()}
}''')

class ServiceGuards(unittest.IsolatedAsyncioTestCase):
 async def asyncSetUp(self):
  from types import SimpleNamespace
  from unittest.mock import Mock
  from service import Service
  self.service=Service.__new__(Service);s=self.service;s.lock=asyncio.Lock();s.wake=asyncio.Event();s.reload_settings=Mock();s.locked=False
  s.replay=Mock();s.replay.busy.return_value=False;s.replay.stop=AsyncMock();s.replay.start=AsyncMock()
  s.recorder=Mock();s.recorder.status.return_value={'active':False};s.recorder.stopping=False;s.recorder.start=AsyncMock()
  s.hypr=AsyncMock();s.monitors=[{'name':'DP-1'}];s.config=SimpleNamespace(data={'replay':{'seconds':'60','profile':'balanced','audio':True}})
 async def test_recording_and_replay_cannot_encode_together(self):
  self.service.recorder.status.return_value={'active':True}
  with self.assertRaises(ValueError):await self.service.command({'op':'replay-start','monitor':'DP-1'})
  self.service.replay.start.assert_not_awaited()
  self.service.replay.busy.return_value=True
  with self.assertRaises(ValueError):await self.service.command({'op':'record-start','monitor':'DP-1'})
  self.service.recorder.start.assert_not_awaited()
 async def test_monitor_validation_and_saved_preferences(self):
  with self.assertRaises(ValueError):await self.service.command({'op':'replay-start','monitor':'fake'})
  with patch('service.asyncio.sleep',AsyncMock()),patch('service.emit'):
   await self.service.command({'op':'replay-start','monitor':'DP-1'})
  self.service.replay.start.assert_awaited_once_with('DP-1',60,'balanced',True)
 async def test_lock_stops_replay(self):
  self.service.replay.busy.return_value=True
  await self.service.command({'op':'locked','value':True})
  self.service.replay.stop.assert_awaited_once()
  with self.assertRaises(ValueError):await self.service.command({'op':'replay-start','monitor':'DP-1'})

if __name__=='__main__':unittest.main()
