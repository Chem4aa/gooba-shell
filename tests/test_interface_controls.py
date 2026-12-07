import asyncio,json,os,shutil,subprocess,sys,tempfile,time,unittest
from pathlib import Path
from unittest.mock import patch,AsyncMock,Mock
ROOT=Path(__file__).resolve().parents[1]
sys.path.insert(0,str(ROOT/'backend'))
import shortcuts,weather
from core import DEFAULTS

class ShortcutTests(unittest.TestCase):
 def test_validation_conflicts_and_reset(self):
  with tempfile.TemporaryDirectory() as d:
   base=Path(d);(base/'hypr').mkdir();(base/'hypr/shortcuts-catalog.tsv').write_text('super+s\tSUPER + S\tSpecialWs\nsuper+d\tSUPER + D\tCommunicationWs\n')
   for value in ['SUPER + S','Print','CTRL + SHIFT + Escape','SUPER + mouse:272','SUPER + mouse_up','']:
    shortcuts.valid_key(value)
   for value in ['SUPER + BadKeyName','SUPER + S; shutdown','SUPER + SUPER + A']:
    with self.assertRaises(ValueError):shortcuts.valid_key(value)
   with self.assertRaises(ValueError):shortcuts.save(base,'super+s','SUPER + D')
   shortcuts.save(base,'super+s','CTRL + SUPER + S')
   self.assertEqual(shortcuts.rows(base)[0]['value'],'CTRL + SUPER + S')
   proc=subprocess.run(['lua','-'],input='local t=dofile('+json.dumps(str(base/'hypr/shortcuts-overrides.lua'))+'); assert(t["super+s"]=="CTRL + SUPER + S")',capture_output=True,text=True)
   self.assertEqual(proc.returncode,0,proc.stderr)
   shortcuts.save(base,'super+s',None);self.assertEqual(json.loads((base/'shortcuts.json').read_text()),{})
 def test_lua_preserves_action_flags_and_unbind_precedence(self):
  with tempfile.TemporaryDirectory() as d:
   base=Path(d)/'.config/gooba-shell/hypr';base.mkdir(parents=True)
   (base/'shortcuts-overrides.lua').write_text('return {["super+s"]="CTRL + S"}')
   script='''local calls={};hl={dsp={exec_cmd=function(cmd) return cmd end},bind=function(k,a,f) calls[k]={a,f} end,unbind=function(k) calls[k]=nil end}
local original=hl.bind
local map=dofile(PATH)
hl.bind('SUPER + S','old',{locked=true})
hl.unbind('SUPER + S')
hl.bind('SUPER + S','new',{release=true})
map.finish()
assert(hl.bind==original)
assert(calls['SUPER + ALT + R'][1]:match('replay%-save$'))
assert(calls['SUPER + S']==nil)
assert(calls['CTRL + S'][1]=='new' and calls['CTRL + S'][2].release)
'''.replace('PATH',json.dumps(str(ROOT/'config/hypr/shortcuts.lua')))
   proc=subprocess.run(['lua','-'],input=script,text=True,capture_output=True,env=dict(os.environ,HOME=d))
   self.assertEqual(proc.returncode,0,proc.stderr)
   self.assertIn('super+s',(base/'shortcuts-catalog.tsv').read_text())

class WeatherTests(unittest.TestCase):
 def test_cache_offline_and_location_change(self):
  with tempfile.TemporaryDirectory() as d:
   path=Path(d)/'weather.json';cfg={'location':'Lima, Peru','units':'celsius'}
   response=[{'results':[{'name':'Lima','country':'Peru','latitude':-12,'longitude':-77}]},{'current':{'temperature_2m':20},'daily':{'time':[]}}]
   with patch('weather.request',side_effect=response) as req:
    first=weather.forecast(cfg,path);second=weather.forecast(cfg,path);self.assertEqual(req.call_count,2);self.assertEqual(first,second)
   first['fetched']=time.time()-1000;path.write_text(json.dumps(first))
   with patch('weather.request',side_effect=OSError('offline')):
    self.assertTrue(weather.forecast(cfg,path)['stale'])
    with self.assertRaises(OSError):weather.forecast(dict(cfg,location='Paris'),path)
   with self.assertRaises(ValueError):weather.forecast(dict(cfg,location=''),path)

class Panels(unittest.TestCase):
 def test_panels_and_overlay_routing(self):
  with tempfile.TemporaryDirectory() as d:
   root=Path(d);shutil.copytree(ROOT/'ui',root/'ui')
   (root/'check.qml').write_text('''import QtQuick
import Quickshell
import "ui"
ShellRoot {
 FloatingWindow{visible:true;implicitWidth:850;implicitHeight:600;Weather{anchors.fill:parent}}
 FloatingWindow{visible:true;implicitWidth:850;implicitHeight:500;Session{anchors.fill:parent}}
 FloatingWindow{visible:true;implicitWidth:1080;implicitHeight:760;Settings{anchors.fill:parent}}
 Component.onCompleted:{Store.section="Shortcuts";Store.shortcuts=[{id:"super+s",value:"SUPER + S",default:"SUPER + S",title:"Special workspace"}];Store.open("gamebar","DP-1");if(!Store.gameOpen || Store.expanded || Store.dashboardMonitor!=="DP-1")console.error("ROUTING_FAILED");Store.open("gamebar","DP-1");if(Store.gameOpen)console.error("ROUTING_FAILED");Store.open("home","DP-1");Store.search("k");Store.search(Store.query+"i");if(Store.query!=="ki")console.error("INPUT_FAILED");Store.weather={place:"Lima",current:{temperature_2m:20,weather_code:0},daily:{time:["2026-10-31"],temperature_2m_max:[22],temperature_2m_min:[18],precipitation_probability_max:[10]},unit:"°C"}}
 Timer{interval:650;running:true;onTriggered:Qt.quit()}
}''')
   env=dict(os.environ,QT_QPA_PLATFORM='offscreen',QT_QUICK_BACKEND='software',XDG_RUNTIME_DIR=d,XDG_CONFIG_HOME=d+'/config',DBUS_SESSION_BUS_ADDRESS='unix:path='+d+'/no-bus')
   proc=subprocess.run(['quickshell','--no-color','-p',str(root/'check.qml')],env=env,capture_output=True,text=True,timeout=15)
   out=proc.stdout+proc.stderr;self.assertEqual(proc.returncode,0,out)
   self.assertIn('Configuration Loaded',out)
   for err in ['ReferenceError','TypeError','Cannot assign','Binding loop','Failed to load','ROUTING_FAILED','INPUT_FAILED']:self.assertNotIn(err,out)

class ServiceActions(unittest.IsolatedAsyncioTestCase):
 async def test_shortcut_reload_error_restores_saved_mapping(self):
  import service
  with tempfile.TemporaryDirectory() as d:
   base=Path(d);(base/'hypr').mkdir();(base/'hypr/shortcuts-catalog.tsv').write_text('super+s\tSUPER + S\tSpecialWs\n')
   svc=service.Service.__new__(service.Service);svc.reload_settings=Mock();svc.lock=asyncio.Lock();svc.wake=asyncio.Event()
   svc.checked=AsyncMock(side_effect=['ok','["Invalid binding"]'])
   with patch.object(service,'CONFIG',base),patch.object(service,'run',AsyncMock(return_value=('ok',''))):
    with self.assertRaisesRegex(ValueError,'Hyprland rejected'):await svc.command({'op':'shortcut-set','id':'super+s','value':'CTRL + S'})
   self.assertFalse((base/'shortcuts.json').exists());self.assertFalse((base/'hypr/shortcuts-overrides.lua').exists())
 async def test_session_requires_confirmation_and_uses_expected_dispatcher(self):
  import service
  svc=service.Service.__new__(service.Service);svc.reload_settings=Mock();svc.lock=asyncio.Lock();svc.wake=asyncio.Event();svc.checked=AsyncMock()
  for action in ['hibernate','logout']:
   with self.assertRaises(ValueError):await svc.command({'op':'power','value':action})
  svc.checked.assert_not_awaited()
  await svc.command({'op':'power','value':'hibernate','confirmed':True})
  svc.checked.assert_awaited_with('systemctl','hibernate')
  await svc.command({'op':'power','value':'logout','confirmed':True})
  svc.checked.assert_awaited_with('hyprctl','eval','hl.dispatch(hl.dsp.exit())')
