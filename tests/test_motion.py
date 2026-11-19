import os,shutil,subprocess,tempfile,unittest
from pathlib import Path
ROOT=Path(__file__).resolve().parents[1]

@unittest.skipUnless(shutil.which('quickshell'),'Quickshell required')
class MotionTests(unittest.TestCase):
 def test_drop_transition_and_reduced_motion_edges(self):
  with tempfile.TemporaryDirectory() as d:
   root=Path(d);shutil.copytree(ROOT/'ui',root/'ui')
   (root/'check.qml').write_text('''import QtQuick
import QtQuick.Window
import Quickshell
import "ui"
Window {
 width:1200;height:800;visible:true
 Island{id:island;anchors.fill:parent}
 function check(ok,message){if(!ok)console.error("MOTION_FAILED: "+message)}
 function edge(value){let c=JSON.parse(JSON.stringify(Store.config));c.island.edge=value;c.appearance.reducedMotion=true;Store.config=c;}
 function bounds(){check(island.surface.x>=0 && island.surface.y>=0 && island.surface.x+island.surface.width<=width && island.surface.y+island.surface.height<=height,"menu outside screen");}
 Timer{interval:100;running:true;onTriggered:Store.open("home")}
 Timer{interval:180;running:true;onTriggered:{check(island.morph>0 && island.morph<1,"no intermediate phase");check(island.surface.width>0 && island.surface.height>0,"negative surface");}}
 Timer{interval:600;running:true;onTriggered:{check(island.morph===1,"expansion did not finish");check(island.surface.y>Store.config.island.margin,"drop did not move inward");bounds();Store.close();}}
 Timer{interval:640;running:true;onTriggered:Store.open("home")}
 Timer{interval:1100;running:true;onTriggered:{check(island.morph===1,"interrupted transition failed");edge("bottom");}}
 Timer{interval:1200;running:true;onTriggered:{bounds();edge("left");}}
 Timer{interval:1300;running:true;onTriggered:{bounds();edge("right");}}
 Timer{interval:1400;running:true;onTriggered:{bounds();Store.close();}}
 Timer{interval:1500;running:true;onTriggered:{check(island.morph===0,"reduced motion did not collapse");console.log("MOTION_OK");Qt.quit();}}
}
''')
   env=dict(os.environ,QT_QPA_PLATFORM='offscreen',QT_QUICK_BACKEND='software',XDG_RUNTIME_DIR=d,XDG_CONFIG_HOME=d+'/config',XDG_CACHE_HOME=d+'/cache',DBUS_SESSION_BUS_ADDRESS='unix:path='+d+'/none');env.pop('WAYLAND_DISPLAY',None)
   result=subprocess.run(['quickshell','--no-color','-p',str(root/'check.qml')],env=env,capture_output=True,text=True,timeout=10)
   output=result.stdout+result.stderr
   self.assertEqual(result.returncode,0,output);self.assertIn('MOTION_OK',output)
   for problem in ('MOTION_FAILED','ReferenceError','TypeError','Binding loop','Failed to load configuration'):self.assertNotIn(problem,output)
