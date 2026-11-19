import os,sys,tempfile,shutil,subprocess,json,unittest
from pathlib import Path
ROOT=Path(__file__).resolve().parents[1]
sys.path.insert(0,str(ROOT/'backend'))
from notification_policy import game_visible
import shortcuts

class Policy(unittest.TestCase):
 def test_only_visible_games_quiet_popups(self):
  monitors=[{'id':1,'activeWorkspace':{'id':2},'specialWorkspace':{'id':0}}]
  c={'monitor':1,'workspace':{'id':2},'class':'firefox','fullscreen':2}
  self.assertFalse(game_visible(monitors,[c]))
  for extra in [{'class':'steam_app_123'},{'class':'gamescope'},{'tags':['game*'],'class':'custom-game'}]:
   game=dict(c,**extra);self.assertTrue(game_visible(monitors,[game]))
   self.assertFalse(game_visible(monitors,[dict(game,hidden=True)]))
   self.assertFalse(game_visible(monitors,[dict(game,workspace={'id':3})]))
 def test_applied_mapping_requires_new_ack(self):
  with tempfile.TemporaryDirectory() as d:
   base=Path(d);(base/'hypr').mkdir();(base/'hypr/shortcuts-catalog.tsv').write_text('alt+w\tALT + W\tWallpaper\n')
   shortcuts.save(base,'alt+w','SUPER + ALT + W')
   with self.assertRaises(ValueError):shortcuts.verify_applied(base,'alt+w',0)
   ack=base/'hypr/shortcuts-applied.tsv';ack.write_text('alt+w\tALT + W\n')
   with self.assertRaises(ValueError):shortcuts.verify_applied(base,'alt+w',0)
   ack.write_text('alt+w\tSUPER + ALT + W\n');shortcuts.verify_applied(base,'alt+w',0)
   with self.assertRaises(ValueError):shortcuts.verify_applied(base,'alt+w',ack.stat().st_mtime_ns)

class QmlChecks(unittest.TestCase):
 def test_popup_policy_dropdown_and_recording(self):
  with tempfile.TemporaryDirectory() as d:
   root=Path(d);shutil.copytree(ROOT/'ui',root/'ui')
   (root/'check.qml').write_text('''import QtQuick
import Quickshell
import "ui"
import "ui/ShortcutKeys.js" as ShortcutKeys
ShellRoot {
 property var sent:[]
 FloatingWindow{visible:true;implicitWidth:1080;implicitHeight:760;Settings{anchors.fill:parent}}
 FloatingWindow{visible:true;implicitWidth:400;implicitHeight:400;IsleCombo{id:combo;model:["One","Two"];anchors.centerIn:parent}}
 Component.onCompleted:{
  Store.transport=m=>sent.push(m);
  Store.config.notifications.sound=true;Store.config.notifications.dnd=false;Store.config.notifications.monitorMode="active";
  Store.state={gameActive:true,monitors:[{name:"DP-2",focused:true}]};
  Store.notify({id:1,summary:"Gaming",silent:false});
  if(Store.banner!==null || Store.notifications.length!==1 || sent.filter(m=>m.op==="notification-sound").length!==1)console.error("POLICY_FAILED");
  Store.config.gaming.enabled=true;Store.state={gameActive:false,monitors:[{name:"DP-2",focused:true}]};
  Store.notify({id:2,summary:"Desktop",silent:false});
  if(!Store.banner || Store.bannerMonitor!=="DP-2")console.error("MONITOR_FAILED");
  Store.config.notifications.dnd=true;Store.banner=null;let n=sent.length;Store.notify({id:3,summary:"Quiet"});
  if(Store.banner || sent.length!==n)console.error("DND_FAILED");
  let result=ShortcutKeys.fromEvent({key:Qt.Key_W,modifiers:Qt.MetaModifier|Qt.AltModifier,isAutoRepeat:false});
  if(result!=="SUPER + ALT + W")console.error("RECORD_FAILED");
  Store.section="Shortcuts";Store.shortcuts=[{id:"alt+w",value:"SUPER + ALT + W",default:"ALT + W",title:"Wallpaper"}];combo.popup.open();
 }
 Timer{interval:300;running:true;onTriggered:Store.section="Keyboard"}
 Timer{interval:650;running:true;onTriggered:Qt.quit()}
}''')
   env=dict(os.environ,QT_QPA_PLATFORM='offscreen',QT_QUICK_BACKEND='software',XDG_RUNTIME_DIR=d,XDG_CONFIG_HOME=d+'/config',DBUS_SESSION_BUS_ADDRESS='unix:path='+d+'/no-bus')
   r=subprocess.run(['quickshell','--no-color','-p',str(root/'check.qml')],env=env,text=True,capture_output=True,timeout=15)
   out=r.stdout+r.stderr;self.assertEqual(r.returncode,0,out);self.assertIn('Configuration Loaded',out)
   for error in ['ReferenceError','TypeError','Cannot assign','Binding loop','Failed to load','_FAILED']:self.assertNotIn(error,out)
