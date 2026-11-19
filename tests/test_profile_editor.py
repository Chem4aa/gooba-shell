import unittest,tempfile,json,sys,shutil,subprocess,os,re
from pathlib import Path
from PIL import Image
ROOT=Path(__file__).resolve().parents[1];sys.path.insert(0,str(ROOT/'backend'))
from profile_theme import set_picture,write_lock
from annotations import save_annotations
from notepad import Notes,session,remember_session

class DataTests(unittest.TestCase):
 def test_profile_is_managed_and_lock_uses_palette(self):
  with tempfile.TemporaryDirectory() as d:
   base=Path(d);source=base/'original.png';Image.new('RGB',(800,400),'red').save(source)
   dest=set_picture(base,source);source.unlink()
   with Image.open(dest) as picture:self.assertEqual(picture.size,(512,512))
   (base/'cache').mkdir();(base/'cache/palette.json').write_text('{"accent":"#123456"}')
   text=write_lock(base).read_text();self.assertIn('123456ff',text);self.assertIn(str(dest),text)
 def test_highlighter_is_translucent_and_original_preserved(self):
  with tempfile.TemporaryDirectory() as d:
   path=Path(d)/'source.png';Image.new('RGB',(50,50),'white').save(path)
   out=save_annotations(path,[{'tool':'highlighter','color':'#ff0000','width':10,'points':[{'x':.2,'y':.5},{'x':.8,'y':.5}]}])
   pixel=Image.open(out).getpixel((25,25));self.assertEqual(pixel[0],255);self.assertTrue(150<pixel[1]<220);self.assertEqual(Image.open(path).getpixel((25,25)),(255,255,255))
 def test_session_migrates_and_images_export_inline(self):
  with tempfile.TemporaryDirectory() as d:
   notes=Notes(Path(d)/'notes');notes.remember({'text':'draft'})
   data=session(notes);self.assertEqual(data['tabs'][0]['text'],'draft');remember_session(notes,data);self.assertEqual(session(notes),data)
   images=notes.folder/'images';images.mkdir();image=images/'test.png';Image.new('RGB',(10,10),'green').save(image)
   target=Path(d)/'rich.html';notes.save({'path':str(target),'text':'<html><b>Bold</b><img src="'+image.as_uri()+'" width="20" /></html>'})
   self.assertIn('data:image/png;base64,',target.read_text());self.assertNotIn('file://',target.read_text())

class UiTests(unittest.TestCase):
 def run_qml(self,root,code):
  (root/'check.qml').write_text(code)
  env=dict(os.environ,QT_QPA_PLATFORM='offscreen',QT_QUICK_BACKEND='software',XDG_RUNTIME_DIR=str(root),XDG_CONFIG_HOME=str(root/'config'),DBUS_SESSION_BUS_ADDRESS='unix:path='+str(root/'no-bus'))
  proc=subprocess.run(['quickshell','--no-color','-p',str(root/'check.qml')],env=env,capture_output=True,text=True,timeout=15)
  output=proc.stdout+proc.stderr;self.assertEqual(proc.returncode,0,output)
  for error in ['ReferenceError','TypeError','Failed to load','Cannot assign','Unexpected token','_FAILED','Binding loop']:self.assertNotIn(error,output)
 def test_rich_editor_tabs_and_scroll(self):
  with tempfile.TemporaryDirectory() as d:
   root=Path(d);shutil.copytree(ROOT/'ui',root/'ui')
   self.run_qml(root,'''import QtQuick
import Quickshell
import "ui"
ShellRoot {
 FloatingWindow{visible:true;implicitWidth:1000;implicitHeight:800;Notepad{id:notes;anchors.fill:parent}}
 FloatingWindow{visible:true;implicitWidth:900;implicitHeight:600;Tasks{id:tasks;anchors.fill:parent}}
 FloatingWindow{visible:true;implicitWidth:1050;implicitHeight:180;CaptureBar{anchors.fill:parent}}
 FloatingWindow{visible:true;implicitWidth:1100;implicitHeight:800;AnnotationEditor{anchors.fill:parent}}
 Component.onCompleted:{Store.noteSession={active:0,tabs:[{id:"a",text:"First",path:"",revision:"",savedText:"First"}]};Store.tasks=Array.from({length:100},(_,i)=>({pid:i,start:i,name:"Task "+i,state:"S",cpu:1,memory:1024,canEnd:false}));}
 Timer{interval:100;running:true;onTriggered:{notes.editorObject.select(0,5);notes.format("bold");if(notes.editorObject.text.indexOf("font-weight:700")<0)console.error("BOLD_FAILED");notes.newTab();notes.editorObject.text="Second";notes.show(0);if(notes.editorObject.getText(0,notes.editorObject.length)!=="First")console.error("TAB_FAILED");notes.closeTab(1,true);if(notes.editorObject.getText(0,notes.editorObject.length)!=="First")console.error("CLOSE_FAILED");}}
 Timer{interval:200;running:true;onTriggered:{tasks.processList.contentY=600;Store.tasks=Store.tasks.map(t=>Object.assign({},t,{cpu:2}));}}
 Timer{interval:350;running:true;onTriggered:if(Math.abs(tasks.processList.contentY-600)>1)console.error("SCROLL_FAILED")}
 Timer{interval:650;running:true;onTriggered:Qt.quit()}
}''')
 def test_greeter_qml_parses_in_preview(self):
  with tempfile.TemporaryDirectory() as d:
   root=Path(d);code=(ROOT/'greeter/login.qml').read_text();code=code.replace('model:Quickshell.screens','model:[null]');code=code.replace('PanelWindow {','FloatingWindow {').replace('screen:modelData;anchors{top:true;bottom:true;left:true;right:true}','visible:true;implicitWidth:1000;implicitHeight:800')
   code='\n'.join(line for line in code.splitlines() if 'WlrLayershell.' not in line)
   code=code.replace(' id:root',' Timer{interval:600;running:true;onTriggered:Qt.quit()}\n id:root',1)
   (root/'theme.json').write_text((ROOT/'greeter/theme.json').read_text());self.run_qml(root,code)
