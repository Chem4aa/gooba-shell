import unittest,tempfile,sys,shutil,json,os,zipfile,tarfile,io
from pathlib import Path
ROOT=Path(__file__).resolve().parents[1];sys.path.insert(0,str(ROOT/'backend'))
from file_manager import Files,file,named
from gi.repository import Gio
from tests import test_profile_editor
class FileTests(unittest.TestCase):
 def setUp(self):
  self.temp=tempfile.TemporaryDirectory();self.root=Path(self.temp.name);self.files=Files(self.root/'config');self.source=self.root/'source';self.source.mkdir();self.dest=self.root/'dest';self.dest.mkdir()
 def tearDown(self):self.temp.cleanup()
 def test_listing_search_hidden_and_symlink(self):
  (self.source/'one.txt').write_text('hello');(self.source/'.hidden').write_text('secret');(self.source/'folder').mkdir();(self.source/'folder/two.txt').write_text('hi');(self.source/'link').symlink_to(self.source/'folder',target_is_directory=True)
  rows=self.files.list({'uri':str(self.source)})['entries'];self.assertEqual([r['name'] for r in rows],['folder','link','one.txt'])
  self.assertEqual(len(self.files.list({'uri':str(self.source),'query':'.txt'})['entries']),2)
  self.assertEqual(self.files.preview((self.source/'one.txt').as_uri())['text'],'hello')
 def test_copy_move_conflicts_and_recursive_guard(self):
  (self.source/'space #é.txt').write_text('preserve');src=self.source/'space #é.txt'
  self.files.operation({'action':'copy','sources':[src.as_uri()],'destination':str(self.dest)})
  self.assertEqual((self.dest/src.name).read_text(),'preserve')
  src.write_text('new')
  with self.assertRaisesRegex(ValueError,'already exists'):self.files.operation({'action':'copy','sources':[src.as_uri()],'destination':str(self.dest)})
  self.assertEqual((self.dest/src.name).read_text(),'preserve')
  with self.assertRaisesRegex(ValueError,'inside itself'):self.files.operation({'action':'copy','sources':[str(self.source)],'destination':str(self.source)})
  self.files.operation({'action':'rename','sources':[str(src)],'name':'renamed'});self.assertTrue((self.source/'renamed').exists());self.assertFalse(src.exists())
 def test_recursive_copy_preserves_links_and_cancellation(self):
  (self.source/'dir').mkdir();(self.source/'dir/a').write_text('a');(self.source/'link').symlink_to('dir')
  self.files.operation({'action':'copy','sources':[str(self.source)],'destination':str(self.dest)})
  self.assertTrue((self.dest/'source/link').is_symlink());self.assertEqual((self.dest/'source/dir/a').read_text(),'a')
  cancel=Gio.Cancellable();cancel.cancel()
  with self.assertRaisesRegex(ValueError,'Cancelled'):self.files.operation({'action':'move','sources':[str(self.source)],'destination':str(self.dest)},cancel)
  self.assertTrue(self.source.exists())
 def test_names_and_create_no_overwrite(self):
  for name in ('../escape','a/b','..',''):
   with self.assertRaises(ValueError):named(file(str(self.source)),name)
  self.files.operation({'action':'new-file','name':'new','destination':str(self.source)})
  (self.source/'new').write_text('safe')
  with self.assertRaises(Exception):self.files.operation({'action':'new-file','name':'new','destination':str(self.source)})
  self.assertEqual((self.source/'new').read_text(),'safe')
 def test_archives_roundtrip_and_path_traversal(self):
  (self.source/'note.txt').write_text('hello')
  self.files.operation({'action':'compress','sources':[str(self.source/'note.txt')],'destination':str(self.dest),'name':'bundle.zip'})
  self.files.operation({'action':'extract','sources':[str(self.dest/'bundle.zip')],'destination':str(self.dest),'name':'unpacked'})
  self.assertEqual((self.dest/'unpacked/note.txt').read_text(),'hello')
  bad=self.source/'bad.zip'
  with zipfile.ZipFile(bad,'w') as z:z.writestr('../escape.txt','blocked')
  with self.assertRaisesRegex(ValueError,'Unsafe path'):self.files.operation({'action':'extract','sources':[str(bad)],'destination':str(self.dest),'name':'blocked'})
  self.assertFalse((self.dest/'escape.txt').exists())
  tar=self.source/'bad.tar'
  with tarfile.open(tar,'w') as t:
   member=tarfile.TarInfo('link');member.type=tarfile.SYMTYPE;member.linkname='/tmp';t.addfile(member)
  with self.assertRaisesRegex(ValueError,'links'):self.files.operation({'action':'extract','sources':[str(tar)],'destination':str(self.dest),'name':'blocked-tar'})
 def test_image_preview_bounded_and_bookmark_persistence(self):
  from PIL import Image
  path=self.source/'image.png';Image.new('RGB',(1200,1000),'green').save(path)
  data=self.files.preview(path.as_uri());self.assertTrue(data['image'].startswith('file:'))
  with Image.open(file(data['image']).get_path()) as image:self.assertLessEqual(max(image.size),900)
  self.files.save({'bookmarks':[{'name':'test','uri':self.source.as_uri()}],'view':'list'})
  self.assertEqual(self.files.preferences()['view'],'list')
class FileUiTests(unittest.TestCase):
 def test_window_navigation_and_selection(self):
  with tempfile.TemporaryDirectory() as d:
   root=Path(d);shutil.copytree(ROOT/'ui',root/'ui');shutil.copytree(ROOT/'files',root/'files')
   code='''import QtQuick
import Quickshell
import "ui"
import "files"
ShellRoot {
 FloatingWindow{visible:true;implicitWidth:1300;implicitHeight:850;FileManager{id:fm;anchors.fill:parent}}
 Component.onCompleted:fm.receive({init:{home:'file:///home/test',places:[],preferences:{},config:{},palette:{}}})
 Timer{interval:100;running:true;onTriggered:{let p=fm.activePane;p.accept({uri:'file:///home/test',path:'/home/test',parent:'file:///home',entries:[{name:'folder',uri:'file:///home/test/folder',directory:true,size:0,modified:1,mime:'inode/directory'},{name:'test.txt',uri:'file:///home/test/test.txt',directory:false,size:20,modified:1,mime:'text/plain'}],limited:false,free:1234});p.choose(0,0);p.choose(1,Qt.ControlModifier);if(p.selected.length!==2)console.error('SELECTION_FAILED');p.newTab('file:///tmp');if(p.tabs.length!==2)console.error('TAB_FAILED');p.travel(-1);fm.toggleSplit();fm.view='list';fm.ask('mkdir');}}
 Timer{interval:600;running:true;onTriggered:Qt.quit()}
}'''
   test_profile_editor.UiTests.run_qml(self,root,code)

 def test_standalone_bridge_loads(self):
  with tempfile.TemporaryDirectory() as d:
   root=Path(d)
   for name in ('ui','files','backend'):shutil.copytree(ROOT/name,root/name)
   code=(ROOT/'files.qml').read_text().replace("Quickshell.env('GOOBA_FILES_LOCATION')||''",json.dumps(str(ROOT)))
   code=code.replace(' id:root',' id:root\n Timer{interval:1800;running:true;onTriggered:{if(!manager.activePane.rows.length)console.error("BACKEND_FAILED");Qt.quit();}}',1)
   test_profile_editor.UiTests.run_qml(self,root,code)
