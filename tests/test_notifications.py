import os
from pathlib import Path
import shutil
import subprocess
import tempfile
import unittest

ROOT=Path(__file__).resolve().parents[1]

@unittest.skipUnless(shutil.which('quickshell'),'Quickshell is required')
class NotificationTests(unittest.TestCase):
    def test_placement_sound_suppression_replacement_and_dismissal(self):
        with tempfile.TemporaryDirectory(prefix='isle-notification-test-') as directory:
            root=Path(directory);shutil.copytree(ROOT/'ui',root/'ui')
            (root/'check.qml').write_text('''import QtQuick
import QtQuick.Window
import Quickshell
import "ui"
Window {
 id:w;width:1000;height:700;visible:true
 property int sounds:0
 Island{anchors.fill:parent}
 NotificationPopup{id:popup;anchors.fill:parent}
 function check(ok,message){if(!ok)console.error("CHECK_FAILED: "+message)}
 function prefs(changes){let c=JSON.parse(JSON.stringify(Store.config));Object.assign(c.notifications,changes);c.appearance.reducedMotion=true;Store.receive({config:c})}
 Component.onCompleted:{
   Store.transport=function(m){if(m.op==="notification-sound")w.sounds++};
   prefs({});Store.notify({id:7,app:"Test",summary:"Hello",body:"Notification body",icon:"",image:"",silent:false});
 }
 Timer{interval:100;running:true;onTriggered:{
   w.check(popup.card.visible,"popup visible");w.check(popup.card.x===600 && popup.card.y===20,"top right position");
   w.check(w.sounds===1,"sound requested once");
   Store.notify({id:7,app:"Test",summary:"Updated",silent:true});
   w.check(Store.notifications.length===1 && Store.banner.summary==="Updated","replace same id");
   w.check(w.sounds===1,"suppress sound respected");
   w.prefs({position:"custom",x:0,y:100});
 }}
 Timer{interval:200;running:true;onTriggered:{
   w.check(popup.card.x===20 && popup.card.y+popup.card.height===680,"custom bottom left");
   w.prefs({dnd:true});Store.notify({id:8,summary:"DND",silent:false});
   w.check(Store.banner===null && w.sounds===1,"DND silences and hides");
   w.prefs({dnd:false,sound:false});Store.notify({id:9,summary:"No sound",silent:false});
   w.check(w.sounds===1,"sound toggle");Store.dismissById(9);
   w.check(Store.banner===null && Store.notifications.every(n=>n.id!==9),"dismissal");
   Store.open("tasks");
 }}
 Timer{interval:350;running:true;onTriggered:{Store.open("session")}}
 Timer{interval:500;running:true;onTriggered:Qt.quit()}
}
''')
            env=dict(os.environ,QT_QPA_PLATFORM='offscreen',QT_QUICK_BACKEND='software',XDG_RUNTIME_DIR=directory,
                     XDG_CACHE_HOME=directory+'/cache',XDG_CONFIG_HOME=directory+'/config',DBUS_SESSION_BUS_ADDRESS='unix:path='+directory+'/no-bus')
            env.pop('WAYLAND_DISPLAY',None)
            result=subprocess.run(['quickshell','--no-color','-p',str(root/'check.qml')],env=env,capture_output=True,text=True,timeout=15)
            log=result.stdout+result.stderr
            self.assertEqual(result.returncode,0,log)
            for error in ('CHECK_FAILED','ReferenceError','TypeError','Failed to load configuration'):
                self.assertNotIn(error,log)
