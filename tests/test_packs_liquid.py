import asyncio,copy,json,shutil,struct,sys,tempfile,unittest
from pathlib import Path
from unittest.mock import Mock,patch
ROOT=Path(__file__).resolve().parents[1];sys.path.insert(0,str(ROOT/'backend'))
from gooba_icons import write_icons
from core import palette
import appearance,service
from tests import test_profile_editor

class PackTests(unittest.TestCase):
 def test_gooba_icons_match_original_paths_and_follow_palette(self):
  with tempfile.TemporaryDirectory() as d:
   base=Path(d);p=palette('',accent='#123456');folder=write_icons(base,p)
   icon=folder/'scalable/mimetypes/folder.svg'
   self.assertIn('stroke="#123456"',icon.read_text());self.assertIn('stroke-linecap="round"',icon.read_text())
   self.assertIn('M3 7 V6 Q3 4 5 4',icon.read_text())
   p['accent']='#abcdef';write_icons(base,p);self.assertIn('#abcdef',icon.read_text())
   with patch.object(appearance,'icon_roots',return_value=[folder.parent,Path('/usr/share/icons')]):
    self.assertTrue(appearance.themes()['Gooba']['icons'])
    samples=appearance.icon_map('Gooba',appearance.SAMPLES)
    self.assertEqual(len(samples),5);self.assertTrue(all('/Gooba/' in v for v in samples.values()))
 def test_cursor_sizes_hotspots_animation_and_aliases(self):
  folder=ROOT/'assets/GoobaCursors/cursors'
  for path in folder.iterdir():
   raw=path.read_bytes();magic,header,version,count=struct.unpack_from('<4I',raw)
   self.assertEqual(magic,0x72756358);self.assertEqual(header,16)
   sizes=set()
   for i in range(count):
    kind,size,offset=struct.unpack_from('<3I',raw,16+i*12);sizes.add(size)
    length,kind,nominal,ver,w,h,x,y,delay=struct.unpack_from('<9I',raw,offset)
    self.assertLess(x,w);self.assertLess(y,h);self.assertEqual(w,size);self.assertEqual(h,size)
    self.assertLessEqual(offset+length+w*h*4,len(raw))
   self.assertEqual(sizes,{16,24,32,48,64,96,128})
  self.assertEqual(struct.unpack_from('<I',(folder/'wait').read_bytes(),12)[0],84)
  self.assertEqual((folder/'default').read_bytes(),(folder/'left_ptr').read_bytes())

class RestartTests(unittest.IsolatedAsyncioTestCase):
 async def test_restart_waits_for_recording_and_pending_preview(self):
  s=service.Service.__new__(service.Service);s.lock=asyncio.Lock();s.reload_settings=Mock();s.stop=asyncio.Event();s.wake=asyncio.Event();s.pending=None
  s.replay=Mock();s.replay.busy.return_value=False;s.updates=Mock();s.updates.state={'busy':False}
  s.recorder=Mock();s.recorder.status.return_value={'active':True};s.displays=Mock();s.displays.pending.return_value=None
  with patch.object(service,'emit') as emit:
   await s.command({'op':'shell-restart'});self.assertFalse(s.stop.is_set());self.assertIn('restartError',emit.call_args.args[0])
   s.recorder.status.return_value={'active':False};s.displays.pending.return_value={'deadline':5}
   await s.command({'op':'shell-restart'});self.assertFalse(s.stop.is_set())
   s.displays.pending.return_value=None;s.replay.busy.return_value=True
   await s.command({'op':'shell-restart'});self.assertFalse(s.stop.is_set())
   s.replay.busy.return_value=False
   await s.command({'op':'shell-restart'});self.assertTrue(s.stop.is_set());self.assertEqual(emit.call_args.args[0],{'shellRestart':True})

class LiquidUiTests(unittest.TestCase):
 run_qml=test_profile_editor.UiTests.run_qml
 def test_liquid_interruptions_color_wheel_and_restart_flush(self):
  with tempfile.TemporaryDirectory() as d:
   root=Path(d);shutil.copytree(ROOT/'ui',root/'ui')
   self.run_qml(root,'''import QtQuick
import Quickshell
import "ui"
ShellRoot{
 property var events:[]
 FloatingWindow{visible:true;implicitWidth:1000;implicitHeight:700
  LiquidPanel{id:panel;width:600;height:450;sourceY:25;ColorWheel{id:wheel;anchors.centerIn:parent}}
 }
 Connections{target:Store;function onFlushDrafts(){events.push("flush")}}
 Component.onCompleted:{Store.transport=function(m){events.push(m.op)};Store.restartShell();if(events.join(",")!=="flush,shell-restart")console.error("RESTART_ORDER_FAILED");Store.receive({restartError:"busy"});if(Store.restarting)console.error("RESTART_RECOVERY_FAILED");wheel.setColor(Qt.rgba(0,0,1,1));if(Math.abs(wheel.hue-2/3)>.001)console.error("WHEEL_BLUE_FAILED");wheel.choose(215,110);if(wheel.selectedColor.r<.99||wheel.selectedColor.g>.01)console.error("WHEEL_RED_FAILED");wheel.value=0;if(wheel.selectedColor.r!==0)console.error("WHEEL_BLACK_FAILED");}
 Timer{interval:50;running:true;onTriggered:panel.opened=true}
 Timer{interval:150;running:true;onTriggered:{if(panel.progress<=0||panel.progress>=1||panel.surface.width<=0)console.error("MORPH_FAILED");panel.opened=false;}}
 Timer{interval:190;running:true;onTriggered:panel.opened=true}
 Timer{interval:650;running:true;onTriggered:{if(panel.progress!==1||Math.abs(panel.surface.width-panel.width)>.01||panel.contentOpacity!==1)console.error("MORPH_END_FAILED");let c=JSON.parse(JSON.stringify(Store.config));c.appearance.reducedMotion=true;Store.config=c;panel.opened=false;}}
 Timer{interval:750;running:true;onTriggered:{if(panel.progress!==0)console.error("REDUCED_MOTION_FAILED");Qt.quit();}}
}''')
