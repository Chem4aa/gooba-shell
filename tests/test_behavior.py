import json
import os
from pathlib import Path
import shutil
import subprocess
import sys
import tempfile
import unittest
ROOT=Path(__file__).resolve().parents[1]
sys.path.insert(0,str(ROOT/'backend'))
from core import Config
from audio import parse_frame

class BehaviorTests(unittest.TestCase):
    def test_settings_persist(self):
        with tempfile.TemporaryDirectory() as d:
            path=Path(d)/'settings.json'; config=Config(path)
            for key,value in [('island.spaceMode','reserve'),('island.monitorMode','all'),('appearance.windowAnimationSpeed',2.5),('bar.scrollMediaTitle',False),('bar.audioVisualizer',False)]:
                config.change(key,value)
            loaded=Config(path).data
            self.assertEqual(loaded['island']['spaceMode'],'reserve')
            self.assertEqual(loaded['island']['monitorMode'],'all')
            self.assertEqual(loaded['appearance']['windowAnimationSpeed'],2.5)
            self.assertFalse(loaded['bar']['scrollMediaTitle'])
            self.assertFalse(loaded['bar']['audioVisualizer'])

    def test_audio_frames(self):
        self.assertEqual(parse_frame(b'0;25;50;75;100;\n'),[0,.25,.5,.75,1])
        self.assertEqual(parse_frame(b'-5;200;0;0;0;\n'),[0,1,0,0,0])
        self.assertIsNone(parse_frame(b'0;1;\n'))
        self.assertIsNone(parse_frame(b'error\n'))

    @unittest.skipUnless(shutil.which('quickshell'),'Quickshell needed')
    def test_monitor_routing_and_search_dismissal(self):
        with tempfile.TemporaryDirectory() as d:
            root=Path(d);shutil.copytree(ROOT/'ui',root/'ui')
            (root/'check.qml').write_text('''import QtQuick
import QtQuick.Window
import Quickshell
import "ui"
Window {
 width:1920;height:1080;visible:true
 Island{id:first;anchors.fill:parent;monitorName:"DP-1";expanded:Store.expanded && Store.dashboardMonitor===monitorName}
 Island{id:second;anchors.fill:parent;monitorName:"DP-2";expanded:Store.expanded && Store.dashboardMonitor===monitorName}
 function check(ok, message){if(!ok)throw new Error(message)}
 Component.onCompleted:{
  Store.screenNames=["DP-1","DP-2"]
  Store.state=Object.assign({},Store.state,{monitors:[{name:"DP-1",focused:false},{name:"DP-2",focused:true}]})
  Store.receive({ui:"toggle",monitor:"DP-2"})
  check(!first.expanded && second.expanded,"Wrong monitor expanded")
  Store.open("devices")
  check(Store.dashboardMonitor==="DP-2","Panel switch moved monitor")
  Store.toggle("DP-1")
  check(first.expanded && !second.expanded,"Monitor switch did not move dashboard")
  Store.search("term")
  Store.activate({kind:"app",id:"/tmp/test.desktop"})
  check(!Store.expanded && Store.query==="","Search did not dismiss")
  Store.toggle()
  check(Store.dashboardMonitor==="DP-2","Active monitor was not selected")
  Store.close()
  check(!first.expanded && !second.expanded,"Close left a monitor open")
  console.log("BEHAVIOR_OK")
 }
 Timer{interval:600;running:true;onTriggered:Qt.quit()}
}
''')
            env=dict(os.environ,QT_QPA_PLATFORM='offscreen',QT_QUICK_BACKEND='software',XDG_RUNTIME_DIR=d,XDG_CONFIG_HOME=d+'/config',XDG_CACHE_HOME=d+'/cache',DBUS_SESSION_BUS_ADDRESS='unix:path='+d+'/no-bus')
            env.pop('WAYLAND_DISPLAY',None)
            p=subprocess.run(['quickshell','--no-color','-p',str(root/'check.qml')],env=env,capture_output=True,text=True,timeout=15)
            output=p.stdout+p.stderr
            self.assertEqual(p.returncode,0,output)
            self.assertIn('BEHAVIOR_OK',output)
            for error in ('ReferenceError','TypeError','Failed to load configuration','Error:'):
                self.assertNotIn(error,output)
