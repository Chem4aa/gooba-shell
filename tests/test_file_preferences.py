import sys,tempfile,unittest,shutil
from pathlib import Path
from unittest.mock import Mock,patch
ROOT=Path(__file__).resolve().parents[1];sys.path.insert(0,str(ROOT/'backend'))
from file_manager import Files,Gio
from tests import test_profile_editor
class Preferences(unittest.TestCase):
 def test_remember_by_type_after_success_and_preserve_on_save(self):
  with tempfile.TemporaryDirectory() as d:
   root=Path(d);first=root/'one.txt';second=root/'two.txt';first.write_text('hello');second.write_text('world');f=Files(root/'config')
   app=Mock();app.launch.return_value=True;app.get_display_name.return_value='Test Editor'
   with patch.object(Gio.DesktopAppInfo,'new',return_value=app) as lookup:
    f.open_file(str(first),'editor.desktop');f.save({'view':'list','bookmarks':[{'uri':root.as_uri(),'name':'Test'}]})
    Files(f.base).open_file(str(second));self.assertEqual(lookup.call_args.args,('editor.desktop',));self.assertEqual(app.launch.call_count,2)
   self.assertEqual(f.preferences()['fileApps']['text/plain'],'editor.desktop');self.assertEqual(f.preferences()['view'],'list')
 def test_failed_launch_does_not_replace_preference_and_missing_app_falls_back(self):
  with tempfile.TemporaryDirectory() as d:
   root=Path(d);p=root/'x.txt';p.write_text('hello');f=Files(root/'config');f.update_preferences(lambda v:v.update(fileApps={'text/plain':'old.desktop'}))
   app=Mock();app.launch.return_value=False
   with patch.object(Gio.DesktopAppInfo,'new',return_value=app):
    with self.assertRaises(ValueError):f.open_file(str(p),'bad.desktop')
   self.assertEqual(f.preferences()['fileApps']['text/plain'],'old.desktop')
   with patch.object(Gio.DesktopAppInfo,'new',return_value=None),patch.object(Gio.AppInfo,'launch_default_for_uri',return_value=True) as fallback:
    f.open_file(str(p));fallback.assert_called_once_with(p.as_uri(),None)
   self.assertNotIn('text/plain',f.preferences()['fileApps'])
 def test_bookmark_context_target_is_not_current_folder(self):
  with tempfile.TemporaryDirectory() as d:
   root=Path(d)
   for name in ('ui','files'):shutil.copytree(ROOT/name,root/name)
   test_profile_editor.UiTests.run_qml(self,root,'''import QtQuick
import Quickshell
import "ui"
import "files"
ShellRoot{
 property var sent:[]
 FloatingWindow{visible:true;implicitWidth:1100;implicitHeight:720;FileManager{id:manager;anchors.fill:parent;onCommand:message=>sent.push(message)}}
 Timer{interval:150;running:true;onTriggered:{let row={uri:"file:///tmp/a%20folder",name:"a folder",directory:true};manager.showMenu(Qt.point(100,100),row);if(manager.contextRow!==row)console.error("TARGET_FAILED");manager.bookmark(row);if(manager.bookmarks.length!==1||manager.bookmarks[0].uri!==row.uri)console.error("ADD_FAILED");if(!sent.some(m=>m.op==="save"&&m.bookmarks.length===1))console.error("SAVE_FAILED");manager.bookmark(row);if(manager.bookmarks.length)console.error("REMOVE_FAILED");}}
 Timer{interval:400;running:true;onTriggered:Qt.quit()}
}''')
