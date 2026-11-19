import shutil,tempfile,unittest
from pathlib import Path
from tests import test_profile_editor
ROOT=Path(__file__).resolve().parents[1]

class FileIconSelectionTests(unittest.TestCase):
 def test_switching_back_to_gooba_ignores_inherited_and_stale_icons(self):
  with tempfile.TemporaryDirectory() as d:
   root=Path(d)
   for name in ('ui','files'):shutil.copytree(ROOT/name,root/name)
   test_profile_editor.UiTests.run_qml(self,root,'''import QtQuick
import Quickshell
import "ui"
import "files"
ShellRoot {
 FloatingWindow{visible:true;implicitWidth:300;implicitHeight:180
  FileGlyph{id:glyph;width:64;height:64;entry:({icon:"application-x-executable",mime:"application/x-executable"})}
 }
 function theme(name){let c=JSON.parse(JSON.stringify(Store.config));c.appearance.iconTheme=name;Store.config=c;}
 function check(ok,label){if(!ok)console.error(label+"_FAILED")}
 Component.onCompleted:{Store.themeIcons={"application-x-executable":"file:///usr/share/icons/Adwaita/scalable/mimetypes/application-x-executable.svg"};theme("Adwaita");}
 Timer{interval:100;running:true;onTriggered:{check(!glyph.useGooba,"OTHER_THEME");theme("Gooba");}}
 Timer{interval:200;running:true;onTriggered:{
  check(glyph.useGooba && glyph.children[0].source.toString()==="" && !glyph.children[0].visible,"NO_INHERITED_IMAGE");
  check(glyph.children[1].visible && glyph.goobaGlyph==="terminal","NATIVE_EXECUTABLE");
  for(let row of [{directory:true,mime:"inode/directory",expect:"folder"},{mime:"image/png",expect:"wallpaper"},{mime:"audio/flac",expect:"media"},{mime:"video/mp4",expect:"play"},{mime:"application/json",expect:"file"},{mime:"application/x-unknown",expect:"file"}]){glyph.entry=row;check(glyph.goobaGlyph===row.expect,"FILE_TYPE");}
  Store.colors=Object.assign({},Store.colors,{accent:"#123456"});glyph.entry={directory:true};check(glyph.children[1].color.toString()==="#123456","LIVE_ACCENT");theme("Adwaita");}}
 Timer{interval:300;running:true;onTriggered:{check(!glyph.useGooba && glyph.children[0].source.toString()!=="","RESTORE_OTHER_THEME");theme("Gooba");}}
 Timer{interval:450;running:true;onTriggered:{check(glyph.useGooba && glyph.children[0].source.toString()==="","SECOND_SWITCH");Qt.quit();}}
}''')
