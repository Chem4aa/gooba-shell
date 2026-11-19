import os
from pathlib import Path
import shutil
import subprocess
import tempfile
import unittest

ROOT=Path(__file__).resolve().parents[1]


@unittest.skipUnless(shutil.which('quickshell'),'Quickshell is required')
class BarLayoutTests(unittest.TestCase):
    def test_content_fixed_vertical_and_screen_cap(self):
        with tempfile.TemporaryDirectory(prefix='isle-bar-check-') as directory:
            root=Path(directory)
            shutil.copytree(ROOT/'ui',root/'ui')
            (root/'check.qml').write_text('''import QtQuick
import QtQuick.Window
import Quickshell
import "ui"
Window {
 id:window;width:1200;height:800;visible:true
 property real small:0
 Island{id:island;anchors.fill:parent}
 function update(bar,place){
   let c=JSON.parse(JSON.stringify(Store.config));
   Object.assign(c.bar,bar);Object.assign(c.island,place || {});
   c.appearance.reducedMotion=true;Store.config=c;
 }
 function check(ok,message){if(!ok)console.error("LAYOUT_FAILED: "+message)}
 Component.onCompleted:update({widthMode:"content",modules:["launcher"]})
 Timer{interval:150;running:true;onTriggered:{
   window.small=island.surface.width;window.check(window.small<360 && window.small>40,"compact width");
   window.update({modules:["launcher","clock","battery","workspaces"]});
 }}
 Timer{interval:300;running:true;onTriggered:{
   window.check(island.surface.width>window.small,"grows with modules");
   window.update({widthMode:"fixed"},{width:900});
 }}
 Timer{interval:450;running:true;onTriggered:{
   window.check(island.surface.width===900,"fixed width preserved");
   window.update({widthMode:"content",modules:["launcher","clock"]},{edge:"right"});
 }}
 Timer{interval:600;running:true;onTriggered:{
   window.check(island.surface.width===48 && island.surface.height<200,"vertical sizing");
   window.height=100;
 }}
 Timer{interval:750;running:true;onTriggered:{
   window.check(island.surface.height<=84,"screen clamp");Qt.quit();
 }}
}
''')
            env=dict(os.environ,QT_QPA_PLATFORM='offscreen',QT_QUICK_BACKEND='software',XDG_RUNTIME_DIR=directory,
                     XDG_CACHE_HOME=directory+'/cache',XDG_CONFIG_HOME=directory+'/config',DBUS_SESSION_BUS_ADDRESS='unix:path='+directory+'/no-bus')
            env.pop('WAYLAND_DISPLAY',None)
            result=subprocess.run(['quickshell','--no-color','-p',str(root/'check.qml')],env=env,capture_output=True,text=True,timeout=15)
            log=result.stdout+result.stderr
            self.assertEqual(result.returncode,0,log)
            self.assertIn('Configuration Loaded',log)
            for error in ('LAYOUT_FAILED','ReferenceError','TypeError','Binding loop','Failed to load configuration'):
                self.assertNotIn(error,log)
