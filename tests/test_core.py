import copy,json,os,sys,tempfile,unittest
from pathlib import Path
sys.path.insert(0,str(Path(__file__).resolve().parents[1]/'backend'))
from core import Config,DEFAULTS,calculate,pause_reasons,palette,validate,merge

class ConfigTests(unittest.TestCase):
 def setUp(self):self.tmp=tempfile.TemporaryDirectory();self.path=Path(self.tmp.name)/'settings.json';self.cfg=Config(self.path)
 def tearDown(self):self.tmp.cleanup()
 def test_persist_and_backup(self):
  self.cfg.change('island.edge','left');self.cfg.change('appearance.accent','#123456')
  self.assertEqual(Config(self.path).data['island']['edge'],'left')
  self.assertEqual(json.loads(self.path.with_suffix('.backup.json').read_text())['appearance']['accent'],'#b9a0f7')
 def test_bad_input_keeps_last_good_file(self):
  self.cfg.change('island.edge','bottom');before=self.path.read_bytes()
  for key,val in [('island.width',0),('appearance.accent','red'),('island.edge','diagonal'),('appearance.opacity',float('nan')),('island.autoHide',1),('bar.modules',['clock','clock'])]:
   with self.subTest(key=key):
    with self.assertRaises(ValueError):self.cfg.change(key,val)
    self.assertEqual(self.path.read_bytes(),before)
 def test_unsupported_version(self):
  with self.assertRaises(ValueError):self.cfg.replace({'version':2})
 def test_import_preserves_defaults(self):
  self.cfg.replace({'appearance':{'accent':'#abcdef'}});self.assertEqual(self.cfg.data['island']['width'],760)
 def test_bar_width_mode_persists_and_validates(self):
  self.assertEqual(self.cfg.data['bar']['widthMode'],'fixed')
  self.cfg.change('bar.widthMode','content')
  self.assertEqual(Config(self.path).data['bar']['widthMode'],'content')
  with self.assertRaises(ValueError):self.cfg.change('bar.widthMode','invalid')
 def test_old_rail_migrates_and_optional_settings_module_is_valid(self):
  self.cfg.replace({'dashboard':{'rail':['home','modules','wallpaper','settings','notifications','session']}})
  self.assertIn('tasks',self.cfg.data['dashboard']['rail'])
  self.assertNotIn('modules',self.cfg.data['dashboard']['rail'])
  self.cfg.change('bar.modules',['launcher','session','settings'])
  self.assertEqual(Config(self.path).data['bar']['modules'],['launcher','session','settings'])
 def test_notification_position_validates_and_persists(self):
  self.cfg.change('notifications.position','custom');self.cfg.change('notifications.x',35)
  self.assertEqual(Config(self.path).data['notifications']['x'],35)
  with self.assertRaises(ValueError):self.cfg.change('notifications.x',101)
 def test_unknown_key_rejected(self):
  with self.assertRaises(ValueError):self.cfg.replace({'appearance':{'accnet':'#abcdef'}})
 def test_modules_and_sizes(self):
  self.cfg.change('dashboard.modules',['media','date']);self.cfg.change('dashboard.sizes',dict(DEFAULTS['dashboard']['sizes'],media=4))
  self.assertEqual(Config(self.path).data['dashboard']['modules'],['media','date'])
 def test_invalid_sizes_rejected(self):
  with self.assertRaises(ValueError):self.cfg.change('dashboard.sizes',{'media':-1})
 def test_output_path_spaces(self):
  self.cfg.change('wallpaper.outputs',{'DP-1':{'path':'/home/user/My wallpapers/a b.mp4'}})
  self.assertIn('My wallpapers',Config(self.path).data['wallpaper']['outputs']['DP-1']['path'])
 def test_reject_bad_output(self):
  with self.assertRaises(ValueError):self.cfg.change('wallpaper.outputs',{'DP-1;bad':{'path':'x'}})

class PolicyTests(unittest.TestCase):
 def setUp(self):
  self.m={'id':0,'name':'DP-1','activeWorkspace':{'id':1},'specialWorkspace':{'id':0},'dpmsStatus':True,'width':2560,'height':1440,'scale':1,'x':0,'y':0}
  self.c={'monitor':0,'workspace':{'id':1},'fullscreen':2,'mapped':True,'at':[0,0],'size':[2560,1440]}
  self.p=copy.deepcopy(DEFAULTS['wallpaper'])
 def reasons(self,clients=None,**kw):return pause_reasons(self.m,[self.c] if clients is None else clients,self.p,**kw)
 def test_fullscreen(self):self.assertIn('fullscreen',self.reasons())
 def test_other_monitor_keeps_playing(self):self.c['monitor']=1;self.assertEqual(self.reasons(),[])
 def test_inactive_workspace_keeps_playing(self):self.c['workspace']['id']=2;self.assertEqual(self.reasons(),[])
 def test_special_workspace_pauses(self):self.m['specialWorkspace']['id']=-99;self.c['workspace']['id']=-99;self.assertIn('fullscreen',self.reasons())
 def test_maximized_is_not_fullscreen(self):self.c['fullscreen']=1;self.assertEqual(self.reasons(),[])
 def test_hidden_client(self):self.c['hidden']=True;self.assertEqual(self.reasons(),[])
 def test_lock_and_dpms_independent_of_fullscreen_setting(self):
  self.p['pauseFullscreen']=False;self.m['dpmsStatus']=False
  self.assertEqual(self.reasons(locked=True),['session locked','display off'])
 def test_battery(self):
  self.assertEqual(self.reasons([],on_battery=True,battery=10),['battery policy'])
  self.assertEqual(self.reasons([],on_battery=False,battery=10),[])
 def test_covered_scaled_monitor(self):
  self.p['pauseCovered']=True;self.c['fullscreen']=0;self.m['scale']=2;self.c['size']=[1280,720]
  self.assertEqual(self.reasons(),['covered'])
 def test_rotated_covered_monitor(self):
  self.p['pauseCovered']=True;self.c['fullscreen']=0;self.m['transform']=1;self.c['size']=[1440,2560]
  self.assertEqual(self.reasons(),['covered'])
 def test_no_false_partial_cover(self):self.p['pauseCovered']=True;self.c['fullscreen']=0;self.c['at']=[10,0];self.assertEqual(self.reasons(),[])

class CalculatorTests(unittest.TestCase):
 def test_arithmetic(self):self.assertEqual(calculate('=(12+3)/5'),'3')
 def test_no_eval(self):
  for text in ['__import__("os").system("id")','2**9999999','[1]*9999','1/0','x.y','9'*101]:
   with self.subTest(text=text),self.assertRaises((ValueError,ZeroDivisionError)):calculate(text)

class PaletteTests(unittest.TestCase):
 def test_extract_and_manual(self):
  from PIL import Image
  with tempfile.TemporaryDirectory() as d:
   p=Path(d)/'wall.png';Image.new('RGB',(10,10),(120,30,210)).save(p)
   colors=palette(p);self.assertRegex(colors['accent'],r'^#[a-f0-9]{6}$');self.assertEqual(colors['mode'],'dark')
   self.assertEqual(palette('',accent='#123456')['accent'],'#123456')
 def test_dark_light_contrast(self):
  from core import palette
  for mode in ['dark','light']:
   c=palette('',mode,'#b9a0f7')
   def lum(h):
    rgb=[int(h[i:i+2],16)/255 for i in (1,3,5)];rgb=[x/12.92 if x<=.04045 else ((x+.055)/1.055)**2.4 for x in rgb]
    return sum(a*b for a,b in zip(rgb,[.2126,.7152,.0722]))
   a,b=sorted([lum(c['text']),lum(c['background'])]);self.assertGreater((b+.05)/(a+.05),7)
if __name__=='__main__':unittest.main()
