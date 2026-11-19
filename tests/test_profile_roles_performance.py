import copy,json,os,shutil,sys,tempfile,unittest
from pathlib import Path
from unittest.mock import patch
from PIL import Image
ROOT=Path(__file__).resolve().parents[1];sys.path.insert(0,str(ROOT/'backend'))
from profile_theme import set_picture
from apps import applications,roles_for,_metadata
from core import Config
from file_manager import Files
from tests import test_profile_editor

class ProfileRoleTests(unittest.TestCase):
 def test_circle_keeps_png_alpha(self):
  with tempfile.TemporaryDirectory() as d:
   base=Path(d);original=base/'transparent.png';Image.new('RGBA',(120,80),(20,140,70,96)).save(original)
   managed=set_picture(base,original)
   with Image.open(managed) as image:
    self.assertEqual(image.mode,'RGBA');self.assertEqual(image.getpixel((0,0))[3],0);self.assertEqual(image.getpixel((511,511))[3],0)
    self.assertEqual(image.getpixel((256,256))[3],96);self.assertEqual(image.size,(512,512))
 def test_roles_do_not_confuse_helpers_and_editors_with_file_managers(self):
  for data,expected in [({'Categories':'System;FileManager;'},['fileExplorer']),({'Categories':'Development;TextEditor;','MimeType':'text/plain;inode/directory;'},['notepad']),({'Categories':'Development;IDE;','MimeType':'inode/directory;'},[]),({'Categories':'System;TerminalEmulator;','Exec':'foot --server'},[]),({'Categories':'System;TerminalEmulator;','Exec':'kitty'},['terminal']),({'Categories':'Network;WebBrowser;'},['browser']),({'MimeType':'text/html;','Categories':'Development;TextEditor;'},['notepad']),({'Categories':'Utility;Filesystem;','Exec':'thunar --bulk-rename %F'},[])]:
   self.assertEqual(roles_for(data),expected)
 def test_cache_invalidates_on_edit_and_removal(self):
  with tempfile.TemporaryDirectory() as d:
   root=Path(d);folder=root/'applications';folder.mkdir();path=folder/'editor.desktop'
   path.write_text('[Desktop Entry]\nType=Application\nName=Editor\nCategories=TextEditor;\nExec=editor\n')
   with patch.dict(os.environ,{'XDG_DATA_HOME':d,'XDG_DATA_DIRS':str(root/'none')}):
    rows=applications();before=_metadata.cache_info().hits;applications();self.assertGreater(_metadata.cache_info().hits,before)
    self.assertEqual(next(r for r in rows if r['title']=='Editor')['roles'],['notepad'])
    replacement=folder/'replacement';replacement.write_text('[Desktop Entry]\nType=Application\nName=Browser\nCategories=WebBrowser;\nExec=browser\n');replacement.replace(path)
    self.assertEqual(next(r for r in applications() if r['title']=='Browser')['roles'],['browser'])
    path.unlink();self.assertFalse(any(r['id']==str(path) for r in applications()))
 def test_unchanged_listing_payload_and_content_updates(self):
  with tempfile.TemporaryDirectory() as d:
   root=Path(d);folder=root/'files';folder.mkdir();item=folder/'note';item.write_text('first');files=Files(root/'config')
   first=files.list({'uri':str(folder)});second=files.list({'uri':str(folder),'signature':first['signature']})
   self.assertTrue(second['unchanged']);self.assertNotIn('entries',second)
   item.write_text('longer replacement');third=files.list({'uri':str(folder),'signature':first['signature']});self.assertIn('entries',third)
 def test_config_reload_skips_unchanged_parse_and_detects_external_change(self):
  with tempfile.TemporaryDirectory() as d:
   path=Path(d)/'settings.json';cfg=Config(path);cfg.change('appearance.opacity',.8);cfg.reload()
   with patch.object(cfg,'read',wraps=cfg.read) as read:
    self.assertFalse(cfg.reload());read.assert_not_called()
    Config(path).change('appearance.opacity',.7);self.assertTrue(cfg.reload());self.assertEqual(cfg.data['appearance']['opacity'],.7)

class UiTests(unittest.TestCase):
 def test_filtered_selection_and_themed_avatar(self):
  with tempfile.TemporaryDirectory() as d:
   root=Path(d);shutil.copytree(ROOT/'ui',root/'ui')
   code='''import QtQuick
import Quickshell
import "ui"
ShellRoot {
 property var sent:[]
 function find(item,name){if(item.objectName===name)return item;for(let c of item.children||[]){let result=find(c,name);if(result)return result;}return null;}
 FloatingWindow{visible:true;implicitWidth:850;implicitHeight:800;DefaultApps{id:apps;anchors.fill:parent}ProfileAvatar{id:avatar;width:64;height:64}}
 Component.onCompleted:{Store.transport=function(msg){sent.push(msg)};Store.applications=[{id:'unrelated',title:'Game',roles:[]},{id:'kitty.desktop',title:'Kitty',roles:['terminal']},{id:'gooba-files',title:'Gooba Files',roles:['fileExplorer']},{id:'firefox.desktop',title:'Firefox',roles:['browser']},{id:'gooba-notepad',title:'Gooba Notepad',roles:['notepad']}];}
 Timer{interval:150;running:true;onTriggered:{
  let picker=find(apps,'default-app-fileExplorer');if(picker.count!==1 || picker.model[0].id!=='gooba-files')console.error('FILTER_FAILED');picker.activated(0);
  if(!sent.some(m=>m.key==='applications.fileExplorer'&&m.value==='gooba-files'))console.error('SELECTION_FAILED');
  Store.colors=Object.assign({},Store.colors,{card:'#123456'});if(avatar.color.toString()!=='#123456' || avatar.radius!==32)console.error('AVATAR_FAILED');
 }}
 Timer{interval:400;running:true;onTriggered:Qt.quit()}
}'''
   test_profile_editor.UiTests.run_qml(self,root,code)
