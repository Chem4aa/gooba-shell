import shutil,sys,tempfile,unittest
from pathlib import Path
ROOT=Path(__file__).resolve().parents[1];sys.path.insert(0,str(ROOT/'backend'))
from telemetry import UsageMonitor
from tests import test_profile_editor
class UsageTests(unittest.TestCase):
 def test_cpu_deltas_memory_history_and_missing_samples(self):
  with tempfile.TemporaryDirectory() as d:
   p=Path(d);(p/'stat').write_text('cpu 10 0 10 80 0 0 0 0\ncpu0 10 0 10 80 0 0 0 0\n')
   (p/'meminfo').write_text('MemTotal: 1000 kB\nMemAvailable: 250 kB\nSwapTotal: 100 kB\nSwapFree: 60 kB\n')
   clock=[1000];m=UsageMonitor(p,p/'drm',lambda:clock[0]);first=m.sample();self.assertIsNone(first['cpu']);self.assertEqual(first['memory'],75);self.assertEqual(first['swapUsed'],40960)
   (p/'stat').write_text('cpu 20 0 10 90 0 0 0 0\ncpu0 20 0 10 90 0 0 0 0\n');clock[0]+=1
   second=m.sample();self.assertEqual(second['cpu'],50);self.assertEqual(second['cores'][0]['usage'],50);self.assertEqual(len(second['history']),2)
   self.assertIs(second,m.sample());self.assertEqual(len(first['history']),1)
   (p/'stat').unlink();clock[0]+=200;missing=m.sample();self.assertIsNone(missing['cpu']);self.assertEqual(len(missing['history']),1)
 def test_usage_ui_and_confirmation_alignment(self):
  with tempfile.TemporaryDirectory() as d:
   root=Path(d);shutil.copytree(ROOT/'ui',root/'ui')
   test_profile_editor.UiTests.run_qml(self,root,'''import QtQuick
import QtQuick.Window
import Quickshell
import "ui"
ShellRoot{
 Window{visible:true;width:760;height:500;Usage{id:usage;anchors.fill:parent}}
 Window{visible:true;width:600;height:380;Session{id:session;anchors.fill:parent}}
 function find(parent,name){if(parent.objectName===name)return parent;for(let child of parent.children||[]){let found=find(child,name);if(found)return found;}return null;}
 Component.onCompleted:{Store.panel="usage";Store.expanded=true;Store.usage={cpu:50,memory:75,memoryUsed:750000000,memoryTotal:1000000000,memoryAvailable:250000000,swapUsed:0,swapTotal:0,cores:[{name:"cpu0",usage:50}],gpuDetails:[{id:"card0",name:"AMD GPU",usage:25,vramTotal:16000000000,vramUsed:2000000000,temperature:50}],history:[{time:10,cpu:20,memory:70,gpus:{card0:15}},{time:11,cpu:50,memory:75,gpus:{card0:25}}]};session.pending="poweroff";}
 Timer{interval:350;running:true;onTriggered:{let c=find(session,"confirmation"),b=find(session,"confirmationButtons");if(Math.abs(c.x+c.width/2-session.width/2)>1||Math.abs(b.x+b.width/2-c.width/2)>1)console.error("ALIGN_FAILED");session.pending="reboot";}}
 Timer{interval:600;running:true;onTriggered:{let c=find(session,"confirmation"),b=find(session,"confirmationButtons");if(Math.abs(b.x+b.width/2-c.width/2)>1)console.error("RESTART_ALIGN_FAILED");Qt.quit();}}
}''')
