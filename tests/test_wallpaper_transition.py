"""Exercise the actual Qt scene, including decoding, without a Wayland session."""
import json,os,shutil,subprocess,tempfile,threading,unittest
from pathlib import Path
from PIL import Image
from tests import test_profile_editor
ROOT=Path(__file__).resolve().parents[1]
class NativeSceneTests(unittest.TestCase):
 def test_images_blend_and_latest_queued_selection_wins(self):
  with tempfile.TemporaryDirectory() as d:
   root=Path(d);shutil.copytree(ROOT/'wallpapers',root/'wallpapers')
   for name,color in [('red','red'),('blue','blue'),('green','lime')]:Image.new('RGB',(80,60),color).save(root/(name+'.png'))
   test_profile_editor.UiTests.run_qml(self,root,'''import QtQuick
import QtQuick.Window
import Quickshell
import "wallpapers"
ShellRoot {
 Window {visible:true;width:160;height:120;WallpaperScene{id:scene;anchors.fill:parent}}
 function request(n,g){return {generation:g,url:"file://ROOT/"+n+".png",poster:"",video:false,fit:"crop",duration:700,preset:"balanced",paused:false};}
 Component.onCompleted:scene.submit(request("red",1))
 Timer{interval:250;running:true;onTriggered:{if(scene.active<0)console.error("INITIAL_FAILED");scene.submit(request("blue",2));}}
 Timer{interval:600;running:true;onTriggered:{scene.grabToImage(r=>r.saveToFile("ROOT/blend.png"));scene.submit(request("red",3));scene.submit(request("green",4));}}
 Timer{interval:2000;running:true;onTriggered:{if(scene.busy||scene.slot(scene.active).request.generation!==4)console.error("QUEUE_FAILED");scene.grabToImage(r=>r.saveToFile("ROOT/final.png"));}}
 Timer{interval:2300;running:true;onTriggered:Qt.quit()}
}'''.replace('ROOT',str(root)))
   red,green,blue,*_=Image.open(root/'blend.png').getpixel((80,60));self.assertGreater(red,25);self.assertGreater(blue,25);self.assertLess(green,15)
   self.assertEqual(Image.open(root/'final.png').getpixel((80,60))[:3],(0,255,0))
 def test_video_first_frame_pause_resume_fallback_and_cleanup(self):
  with tempfile.TemporaryDirectory() as d:
   root=Path(d);shutil.copytree(ROOT/'wallpapers',root/'wallpapers');Image.new('RGB',(80,60),'red').save(root/'poster.png')
   subprocess.run(['ffmpeg','-v','error','-f','lavfi','-i','color=c=blue:s=160x120:r=24','-t','2','-c:v','mpeg4',str(root/'test.mp4')],check=True)
   test_profile_editor.UiTests.run_qml(self,root,'''import QtQuick
import QtQuick.Window
import Quickshell
import "wallpapers"
ShellRoot {
 Window{visible:true;width:160;height:120;WallpaperScene{id:scene;anchors.fill:parent}}
 function request(g,url,paused){return {generation:g,url:"file://ROOT/"+url,poster:"file://ROOT/poster.png",video:true,fit:"crop",duration:150,preset:"balanced",paused:paused};}
 Component.onCompleted:scene.submit(request(1,"test.mp4",true))
 Timer{interval:300;running:true;onTriggered:{if(scene.active<0||scene.slot(scene.active).hasFrame)console.error("POSTER_PAUSE_FAILED");scene.submit(request(1,"test.mp4",false));}}
 Timer{interval:1300;running:true;onTriggered:{if(!scene.slot(scene.active).hasFrame)console.error("DECODE_FAILED");scene.grabToImage(r=>r.saveToFile("ROOT/video.png"));scene.submit(request(1,"test.mp4",true));}}
 Timer{interval:1600;running:true;onTriggered:{if(!scene.slot(scene.active).paused)console.error("PAUSE_FAILED");scene.submit(request(2,"missing.mp4",false));}}
 Timer{interval:2600;running:true;onTriggered:{let slot=scene.slot(scene.active);if(slot.request.generation!==2||!slot.failure)console.error("FALLBACK_FAILED");if(scene.slot(scene.active===0?1:0).request)console.error("RELEASE_FAILED");Qt.quit();}}
}'''.replace('ROOT',str(root)))
   # Qt's software scenegraph cannot grab VideoOutput pixels; first-frame readiness is checked above.

 def test_atomic_control_file_updates_reach_renderer(self):
  with tempfile.TemporaryDirectory() as d:
   root=Path(d);shutil.copytree(ROOT/'wallpapers',root/'wallpapers')
   Image.new('RGB',(30,20),'red').save(root/'red.png');Image.new('RGB',(30,20),'blue').save(root/'blue.png')
   control=root/'control.json'
   def update(g,name):
    value={'generation':g,'url':(root/name).as_uri(),'poster':'','video':False,'fit':'crop','duration':100,'preset':'balanced','paused':False}
    tmp=root/'next.json';tmp.write_text(json.dumps(value));tmp.replace(control)
   update(1,'red.png')
   # Replace only the unavailable headless layer surface; use the actual control watcher and scene.
   shell=root/'wallpapers/shell.qml';code=shell.read_text().replace('PanelWindow {','FloatingWindow {').replace('anchors{left:true;right:true;top:true;bottom:true}','implicitWidth:160;implicitHeight:120').replace('exclusionMode:ExclusionMode.Ignore;','').replace('visible:!!screen','visible:true')
   code='\n'.join(l for l in code.splitlines() if 'WlrLayershell.' not in l)
   code=code.replace('ShellRoot {','ShellRoot { Timer{interval:1800;running:true;onTriggered:Qt.quit()}');shell.write_text(code)
   env=dict(os.environ,QT_QPA_PLATFORM='offscreen',QT_QUICK_BACKEND='software',XDG_RUNTIME_DIR=d,GOOBA_WALLPAPER_MONITOR='',GOOBA_WALLPAPER_CONTROL=str(control),DBUS_SESSION_BUS_ADDRESS='unix:path='+d+'/no-bus')
   timer=threading.Timer(.6,update,args=(2,'blue.png'));timer.start()
   try:p=subprocess.run(['quickshell','--no-color','-p',str(shell)],env=env,capture_output=True,text=True,timeout=6)
   finally:timer.join()
   output=p.stdout+p.stderr;self.assertEqual(p.returncode,0,output)
   reports=[json.loads(line.split('GOOBA_WALLPAPER ',1)[1]) for line in output.splitlines() if 'GOOBA_WALLPAPER ' in line]
   self.assertEqual([r['generation'] for r in reports],[1,2],output)
   self.assertTrue(all(not r['error'] for r in reports),output)
