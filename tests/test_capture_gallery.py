from pathlib import Path
import sys,tempfile,unittest
from PIL import Image
sys.path.insert(0,str(Path(__file__).resolve().parents[1]/'backend'))
from capture import crop_snapshot
from annotations import save_annotations,screenshot_info
from gallery import list_wallpapers,thumbnail

class CaptureGalleryTests(unittest.TestCase):
    def test_negative_origin_crop_and_bounds(self):
        with tempfile.TemporaryDirectory() as d:
            source=Path(d)/'source.png';out=Path(d)/'out.png'
            Image.new('RGB',(800,600),'red').save(source)
            crop_snapshot(source,out,'-90,-30 100x80',(-100,-50))
            with Image.open(out) as image:self.assertEqual(image.size,(100,80))
            with self.assertRaises(ValueError):crop_snapshot(source,out,'-101,-50 10x10',(-100,-50))

    def test_annotations_preserve_original_and_dimensions(self):
        with tempfile.TemporaryDirectory() as d:
            source=Path(d)/'capture.png';Image.new('RGB',(400,250),'white').save(source);before=source.read_bytes()
            points=[{'x':.1,'y':.1},{'x':.8,'y':.7}]
            strokes=[{'tool':tool,'points':points,'width':5,'color':'#ff0000','text':'Note'} for tool in ('pen','arrow','rectangle','text')]
            out=save_annotations(source,strokes)
            self.assertNotEqual(source,out);self.assertEqual(source.read_bytes(),before)
            self.assertEqual(screenshot_info(out)['width'],400)
            with Image.open(out) as image:self.assertNotEqual(image.getpixel((40,25)),(255,255,255,255))

    def test_catalog_and_cached_preview(self):
        with tempfile.TemporaryDirectory() as d:
            folder=Path(d);source=folder/'Wallpaper with spaces.png';Image.new('RGB',(1000,600),'blue').save(source)
            (folder/'video.mp4').write_bytes(b'video');(folder/'ignore.txt').write_text('ignore')
            _,files=list_wallpapers(folder);self.assertEqual(len(files),2)
            preview=thumbnail(source,source,folder/'cache')
            self.assertEqual(preview,thumbnail(source,source,folder/'cache'))
            with Image.open(folder/'cache/thumbnails'/Path(preview).name) as image:self.assertLessEqual(image.width,480)

    def test_picker_annotation_and_logo_load(self):
        import os,shutil,subprocess
        if not shutil.which('quickshell'):self.skipTest('Quickshell required')
        source=Path(__file__).resolve().parents[1]
        with tempfile.TemporaryDirectory() as d:
            root=Path(d);shutil.copytree(source/'ui',root/'ui');Image.new('RGB',(640,360),'#34323e').save(root/'capture.png')
            (root/'check.qml').write_text('''import QtQuick
import QtQuick.Window
import Quickshell
import "ui"
Window {
 width:1100;height:780;visible:true
 AnnotationEditor{id:editor;anchors.fill:parent}
 Wallpapers{width:900;height:600;visible:false}
 IsleIcon{id:logo;width:160;height:160;name:"isle";color:"#b9a0f7"}
 Component.onCompleted:{
  Store.annotation={path:"CAPTURE",url:"file://CAPTURE",width:640,height:360};
  editor.strokes=[{tool:"arrow",points:[{x:.1,y:.1},{x:.8,y:.8}],width:6,color:"#ff5252"},{tool:"text",points:[{x:.2,y:.2}],width:6,color:"#ffffff",text:"Note"}];
  Store.wallpaperLibrary=[{path:"CAPTURE",name:"Preview",preview:"file://CAPTURE",video:false,error:""}];
  Store.state=Object.assign({},Store.state,{monitors:[{name:"DP-1"}]});
 }
 Timer{interval:350;running:true;onTriggered:{console.log("PICKER_ANNOTATION_OK");logo.grabToImage(function(result){result.saveToFile("/tmp/isle-logo-review.png");Qt.quit()})}}
}
'''.replace('CAPTURE',str(root/'capture.png')))
            env=dict(os.environ,QT_QPA_PLATFORM='offscreen',QT_QUICK_BACKEND='software',XDG_RUNTIME_DIR=d,XDG_CONFIG_HOME=d+'/config',XDG_CACHE_HOME=d+'/cache',DBUS_SESSION_BUS_ADDRESS='unix:path='+d+'/none')
            env.pop('WAYLAND_DISPLAY',None)
            result=subprocess.run(['quickshell','--no-color','-p',str(root/'check.qml')],env=env,capture_output=True,text=True,timeout=10)
            output=result.stdout+result.stderr
            self.assertEqual(result.returncode,0,output);self.assertIn('PICKER_ANNOTATION_OK',output)
            for message in ('ReferenceError','TypeError','Error:','Failed to load configuration'):self.assertNotIn(message,output)
