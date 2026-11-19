import QtQuick
import Quickshell
import "../ui"
Item {
 id:root
 property var entry:({})
 // Gooba's own file symbols must never inherit a different desktop icon pack.
 readonly property bool useGooba:Store.config.appearance.iconTheme==="Gooba"
 readonly property string goobaGlyph:{
  if(entry.directory)return "folder";
  let mime=entry.mime||"";
  if(mime.startsWith("image/"))return "wallpaper";
  if(mime.startsWith("audio/"))return "media";
  if(mime.startsWith("video/"))return "play";
  if(["application/x-executable","application/x-sharedlib","application/x-desktop","application/x-shellscript","text/x-shellscript"].indexOf(mime)>=0)return "terminal";
  return "file";
 }
 Image{id:icon;anchors.fill:parent;source:root.useGooba?'':Store.themedIcon(root.entry.icon||'text-x-generic');fillMode:Image.PreserveAspectFit;sourceSize:Qt.size(width*2,height*2);visible:!root.useGooba && status===Image.Ready}
 IsleIcon{anchors.fill:parent;visible:root.useGooba || !icon.visible;name:root.goobaGlyph;color:root.entry.directory?Store.accent:Store.muted}
 IsleText{anchors.right:parent.right;anchors.bottom:parent.bottom;text:'↗';visible:!!root.entry.symlink;color:Store.accent;font.bold:true}
}
