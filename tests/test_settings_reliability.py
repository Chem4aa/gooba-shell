import asyncio,copy,json,os,shutil,sys,tempfile,unittest,subprocess
from pathlib import Path
from unittest.mock import AsyncMock,Mock,patch
ROOT=Path(__file__).resolve().parents[1];sys.path.insert(0,str(ROOT/'backend'))
from core import Config
from apps import resolve_application
import service
from tests import test_profile_editor

class PersistenceTests(unittest.TestCase):
 def test_stale_writers_preserve_other_changes_and_backup_latest(self):
  with tempfile.TemporaryDirectory() as d:
   path=Path(d)/'settings.json';a=Config(path);b=Config(path)
   a.change('applications.fileExplorer','gooba-files');b.change('appearance.opacity',.8)
   current=Config(path);self.assertEqual(current.data['applications']['fileExplorer'],'gooba-files');self.assertEqual(current.data['appearance']['opacity'],.8)
   self.assertEqual(json.loads(path.with_suffix('.backup.json').read_text())['applications']['fileExplorer'],'gooba-files')
   self.assertTrue(a.reload());self.assertEqual(a.data['appearance']['opacity'],.8);self.assertFalse(a.reload())
 def test_invalid_external_file_is_not_overwritten(self):
  with tempfile.TemporaryDirectory() as d:
   path=Path(d)/'settings.json';config=Config(path);path.write_text('invalid')
   with self.assertRaises(ValueError):config.change('appearance.opacity',.8)
   self.assertEqual(path.read_text(),'invalid')
 def test_file_manager_legacy_desktop_path_and_name(self):
  for value in ['gooba-files','gooba-files.desktop','Gooba Files','/home/test/.local/share/applications/gooba-files.desktop']:
   self.assertEqual(resolve_application(value,[]),[str(ROOT/'bin/gooba-files')])

 def test_selected_legacy_app_launches_through_real_shortcut_chain(self):
  with tempfile.TemporaryDirectory() as d:
   root=Path(d);Config(root/'config/gooba-shell/settings.json').change('applications.fileExplorer','/home/test/.local/share/applications/gooba-files.desktop')
   binary=root/'quickshell';binary.write_text('#!/usr/bin/env python3\nimport sys,json\nprint(json.dumps(sys.argv[1:]))\n');binary.chmod(0o755)
   env=dict(os.environ,XDG_CONFIG_HOME=str(root/'config'),PATH=str(root)+':'+os.environ['PATH'])
   result=subprocess.run([str(ROOT/'bin/isle-app'),'fileExplorer'],env=env,capture_output=True,text=True,timeout=5)
   self.assertEqual(result.returncode,0,result.stderr);self.assertEqual(json.loads(result.stdout),['-p',str(ROOT/'files.qml')])

class ApplyTests(unittest.IsolatedAsyncioTestCase):
 async def asyncSetUp(self):
  self.temp=tempfile.TemporaryDirectory();self.addCleanup(self.temp.cleanup)
  self.s=service.Service.__new__(service.Service);self.s.config=Config(Path(self.temp.name)/'settings.json');self.s.pending=None;self.s.lock=asyncio.Lock();self.s.wake=asyncio.Event();self.s.state={'compositorConnected':True};self.s.send_config=Mock()
 async def test_failed_apply_is_saved_reported_and_other_services_continue(self):
  self.s.desktop_preferences=AsyncMock(side_effect=ValueError('compositor failure'))
  with patch.object(service,'emit') as emit:
   await self.s.command({'op':'set','key':'windows.innerGap','value':12,'id':'one'})
   result=emit.call_args.args[0]['settingResult'];self.assertTrue(result['saved']);self.assertIn('failure',result['error'])
  self.assertEqual(Config(self.s.config.path).data['windows']['innerGap'],12)
  self.s.theme=AsyncMock(side_effect=ValueError('bad wallpaper'));self.s.window_borders=AsyncMock();self.s.idle_setup=AsyncMock();self.s.window_animations=AsyncMock();self.s.game=Mock(apply=AsyncMock())
  with patch.object(service,'emit'):await self.s.apply_preferences()
  self.s.idle_setup.assert_awaited_once();self.s.window_animations.assert_awaited_once();self.s.game.apply.assert_awaited_once()
 async def test_invalid_setting_ack_and_external_reload(self):
  Config(self.s.config.path).change('appearance.opacity',.7)
  with patch.object(service,'emit') as emit:
   await self.s.command({'op':'set','key':'applications.fileExplorer','value':'/a/gooba-files.desktop','id':'alias'})
   self.assertFalse(emit.call_args.args[0]['settingResult']['error']);self.assertEqual(self.s.config.data['appearance']['opacity'],.7)
   await self.s.command({'op':'set','key':'appearance.opacity','value':999,'id':'bad'})
   self.assertFalse(emit.call_args.args[0]['settingResult']['saved']);self.assertTrue(emit.call_args.args[0]['settingResult']['error'])

class UiTests(unittest.TestCase):
 def test_settings_editor_survives_ack_and_keyboard_slider_saves(self):
  with tempfile.TemporaryDirectory() as d:
   root=Path(d);shutil.copytree(ROOT/'ui',root/'ui')
   code='''import QtQuick
import Quickshell
import "ui"
ShellRoot {
 property var sent:[]
 property var accentEditor:null
 function find(item,name){if(item.objectName===name)return item;for(let c of item.children||[]){let result=find(c,name);if(result)return result;}return null;}
 FloatingWindow{visible:true;implicitWidth:1100;implicitHeight:850;Settings{id:settings;anchors.fill:parent}}
 Component.onCompleted:{Store.section="Appearance";Store.transport=function(msg){sent=sent.concat([msg]);};}
 Timer{interval:100;running:true;onTriggered:{
  accentEditor=find(settings,'setting-appearance.accent');if(!accentEditor){console.error('EDITOR_FAILED');return;}
  accentEditor.forceActiveFocus();accentEditor.text='#abcdef';accentEditor.textEdited();
  let before=Store.catalog;Store.receive({catalog:JSON.parse(JSON.stringify(Store.catalog)),config:JSON.parse(JSON.stringify(Store.config))});
  if(before!==Store.catalog || accentEditor!==find(settings,'setting-appearance.accent') || accentEditor.text!=='#abcdef')console.error('EDITOR_RESET_FAILED');
  let slider=find(settings,'setting-appearance.opacity');slider.value=.72;slider.moved();
 }}
 Timer{interval:400;running:true;onTriggered:{let msg=sent.find(m=>m.key==='appearance.opacity');if(!msg||msg.value!==.72)console.error('SLIDER_SAVE_FAILED');else {let c=JSON.parse(JSON.stringify(Store.config));c.appearance.opacity=.72;Store.receive({config:c,settingResult:{key:msg.key,id:msg.id,saved:true,error:''}});if(Store.settingsPending[msg.key])console.error('ACK_FAILED');}}}
 Timer{interval:600;running:true;onTriggered:Qt.quit()}
}'''
   test_profile_editor.UiTests.run_qml(self,root,code)
