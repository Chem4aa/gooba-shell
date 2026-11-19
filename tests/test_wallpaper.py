import asyncio,copy,json,os,sys,tempfile,unittest
from pathlib import Path
from unittest.mock import patch
from PIL import Image
sys.path.insert(0,str(Path(__file__).resolve().parents[1]/'backend'))
from core import DEFAULTS
from wallpaper import Wallpapers
class WallpaperLifecycle(unittest.IsolatedAsyncioTestCase):
 async def asyncSetUp(self):
  self.tmp=tempfile.TemporaryDirectory();self.path=Path(self.tmp.name)
  # Exercise real process management and atomic controls, with a tiny protocol peer.
  exe=self.path/'quickshell';exe.write_text('#!'+sys.executable+'\nimport os,json,time\nfrom pathlib import Path\np=Path(os.environ["GOOBA_WALLPAPER_CONTROL"])\nseen=None\nwhile True:\n try:\n  d=json.loads(p.read_text())\n  if d["generation"]!=seen:\n   seen=d["generation"];print("GOOBA_WALLPAPER "+json.dumps({"generation":seen,"error":"","fallback":""}),flush=True)\n except (OSError,ValueError):pass\n time.sleep(.02)\n');exe.chmod(0o755)
  self.env=patch.dict(os.environ,{'PATH':str(self.path)+os.pathsep+os.environ['PATH']});self.env.start()
  Image.new('RGB',(30,20),'red').save(self.path/'poster.png')
  self.events=[];self.wp=Wallpapers(self.path,self.path,self.events.append)
  self.cfg=copy.deepcopy(DEFAULTS);self.cfg['wallpaper']['resumeDelay']=0
  self.cfg['wallpaper']['outputs']={'DP-1':{'path':str(self.path/'movie.mp4'),'poster':str(self.path/'poster.png')}}
  self.mon=[{'name':'DP-1','id':0,'activeWorkspace':{'id':1},'dpmsStatus':True}]
  self.client={'monitor':0,'workspace':{'id':1},'fullscreen':2}
 async def asyncTearDown(self):await self.wp.close();self.env.stop();self.tmp.cleanup()
 async def test_pause_and_resume_keep_renderer_alive(self):
  await self.wp.sync(self.cfg,self.mon,[]);self.assertTrue(await self.wp.ready('DP-1',2));p=self.wp.players['DP-1'];pid=p['proc'].pid
  await self.wp.sync(self.cfg,self.mon,[self.client]);self.assertTrue(json.loads(Path(p['control']).read_text())['paused'])
  await self.wp.sync(self.cfg,self.mon,[]);self.assertFalse(p['request']['paused']);self.assertEqual(pid,p['proc'].pid)
 async def test_start_fullscreen_uses_paused_poster_request(self):
  await self.wp.sync(self.cfg,self.mon,[self.client]);self.assertTrue(self.wp.players['DP-1']['request']['paused'])
 async def test_monitor_disconnect_stops_only_owned_child(self):
  await self.wp.sync(self.cfg,self.mon,[]);proc=self.wp.players['DP-1']['proc']
  await self.wp.sync(self.cfg,[],[]);self.assertIsNotNone(proc.returncode);self.assertEqual(self.wp.players,{})
 async def test_crash_backoff(self):
  await self.wp.sync(self.cfg,self.mon,[]);proc=self.wp.players['DP-1']['proc'];proc.kill();await proc.wait()
  await self.wp.sync(self.cfg,self.mon,[]);self.assertEqual(self.wp.players,{});self.assertTrue(self.events)
 async def test_video_to_image_reuses_renderer_and_acknowledges_generation(self):
  await self.wp.sync(self.cfg,self.mon,[]);self.assertTrue(await self.wp.ready('DP-1',2));p=self.wp.players['DP-1'];pid=p['proc'].pid
  self.cfg['wallpaper']['outputs']['DP-1']['path']=str(self.path/'poster.png');await self.wp.sync(self.cfg,self.mon,[])
  self.assertEqual(pid,p['proc'].pid);self.assertEqual(p['request']['generation'],2);self.assertFalse(p['request']['video']);self.assertTrue(await self.wp.ready('DP-1',2))
 async def test_other_monitor_not_paused(self):
  self.cfg['wallpaper']['outputs']['DP-2']=dict(self.cfg['wallpaper']['outputs']['DP-1']);self.mon.append({'name':'DP-2','id':1,'activeWorkspace':{'id':2},'dpmsStatus':True})
  await self.wp.sync(self.cfg,self.mon,[self.client]);self.assertTrue(self.wp.status()['DP-1']['frozen']);self.assertFalse(self.wp.status()['DP-2']['frozen'])
 async def test_reduced_motion_and_missing_image_keep_current(self):
  self.cfg['appearance']['reducedMotion']=True;await self.wp.sync(self.cfg,self.mon,[]);p=self.wp.players['DP-1'];self.assertEqual(p['request']['duration'],0)
  self.cfg['wallpaper']['outputs']['DP-1']={'path':str(self.path/'missing.png')};await self.wp.sync(self.cfg,self.mon,[])
  self.assertEqual(p['request']['generation'],1);self.assertIn('not found',self.events[-1]['error'])
