import unittest,tempfile,sys,json,shutil,copy
from pathlib import Path
from unittest.mock import patch
ROOT=Path(__file__).resolve().parents[1];sys.path.insert(0,str(ROOT/'backend'))
from displays import Displays,describe,validate,logical,watchdog
from tests import test_profile_editor
RAW=[dict(name='DP-1',width=2560,height=1440,refreshRate=240,x=0,y=0,scale=1,transform=0,availableModes=['2560x1440@240.00Hz','1920x1080@60.00Hz']),dict(name='DP-3',width=1920,height=1080,refreshRate=60,x=2560,y=-400,scale=1,transform=0,availableModes=['1920x1080@60.00Hz'])]
class DisplayTests(unittest.IsolatedAsyncioTestCase):
 def test_geometry_and_validation(self):
  rows=describe(RAW);self.assertEqual(len(rows[0]['modes']),2);validate(rows,rows)
  r=copy.deepcopy(rows);r[1]['transform']=1;self.assertEqual(logical(r[1]),(1080,1920));validate(r,rows)
  r[1]['x']=0;r[1]['y']=0
  with self.assertRaisesRegex(ValueError,'overlap'):validate(r,rows)
  r=copy.deepcopy(rows)
  for x in r:x['enabled']=False
  with self.assertRaisesRegex(ValueError,'one display'):validate(r,rows)
  r=copy.deepcopy(rows);r[0]['mode']='800x600@999'
  with self.assertRaisesRegex(ValueError,'advertised'):validate(r,rows)
 async def test_preview_revert_and_save(self):
  with tempfile.TemporaryDirectory() as d:
   async def run(*args):return (json.dumps(RAW),'') if '-j' in args else ('ok','')
   manager=Displays(d,d,run);rows=describe(RAW)
   with patch('displays.subprocess.Popen'):
    await manager.preview(rows);self.assertIsNotNone(manager.pending());await manager.revert();self.assertIsNone(manager.pending())
    await manager.preview(rows);await manager.keep();self.assertIsNone(manager.pending())
   self.assertEqual(json.loads((Path(d)/'displays.json').read_text()),validate(rows,rows));self.assertIn('position="2560x-400"',(Path(d)/'hypr/displays.lua').read_text())
 def test_watchdog_restores_expired_preview(self):
  with tempfile.TemporaryDirectory() as d:
   ticket=Path(d)/"display-preview.json";ticket.write_text(json.dumps({"token":"abc","deadline":0,"before":describe(RAW)}))
   with patch("displays.subprocess.run") as run:
    run.return_value.returncode=0;watchdog(ticket,"abc")
    self.assertIn('position="2560x-400"',run.call_args.args[0][-1]);self.assertFalse(ticket.exists())
 async def test_rejected_preview_not_saved(self):
  with tempfile.TemporaryDirectory() as d:
   async def run(*args):return (json.dumps(RAW),'') if '-j' in args else ('ok','')
   manager=Displays(d,d,run);rows=describe(RAW);rows[1]['y']=0
   with patch('displays.subprocess.Popen'):
    await manager.preview(rows)
    with self.assertRaisesRegex(ValueError,'did not apply'):await manager.keep()
   self.assertFalse((Path(d)/'displays.json').exists());await manager.revert()
class DisplayUiTests(unittest.TestCase):
 def test_page_load_geometry_and_drag(self):
  with tempfile.TemporaryDirectory() as d:
   root=Path(d);shutil.copytree(ROOT/'ui',root/'ui')
   code='''import QtQuick
import Quickshell
import "ui"
ShellRoot {
 FloatingWindow{visible:true;implicitWidth:1100;implicitHeight:900;Displays{id:page;anchors.fill:parent}}
 Component.onCompleted:Store.displays=ROWS
 Timer{interval:150;running:true;onTriggered:{if(page.dimensions(page.rows[1])[1]!==1080)console.error("HEIGHT_FAILED");page.place(1,2565,-400);if(page.rows[1].x!==2560)console.error("SNAP_FAILED");page.selected=1;page.update('transform',1);if(page.dimensions(page.current)[1]!==1920)console.error("PORTRAIT_FAILED");}}
 Timer{interval:500;running:true;onTriggered:Qt.quit()}
}'''.replace('ROWS',json.dumps(describe(RAW)))
   test_profile_editor.UiTests.run_qml(self,root,code)
