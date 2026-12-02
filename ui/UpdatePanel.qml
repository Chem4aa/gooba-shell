import QtQuick
import QtQuick.Layouts
Tile {
 id:root
 implicitHeight:body.implicitHeight+32
 readonly property var info:Store.updates
 readonly property var release:info.release
 Component.onCompleted:Store.send({op:"update-status"})
 ColumnLayout {
  id:body;anchors.left:parent.left;anchors.right:parent.right;anchors.top:parent.top;anchors.margins:16;spacing:10
  IsleText{text:"Gooba Shell updates";font.pixelSize:17;font.bold:true}
  IsleText{Layout.fillWidth:true;text:"Installed: "+root.info.installed+" · Stable releases from Chem4aa/gooba-shell";color:Store.muted;font.pixelSize:11;wrapMode:Text.WordWrap}
  IsleText{Layout.fillWidth:true;text:root.info.status;textFormat:Text.PlainText;wrapMode:Text.WordWrap}
  RowLayout {
   IsleButton{text:root.info.busy?"Working…":"Check for updates";enabled:Store.connected&&!root.info.busy&&!root.info.restartRequired;onClicked:Store.send({op:"update-check"})}
   IsleButton{text:"Install update";selected:true;visible:!!root.release&&root.release.available&&root.release.installable&&!root.info.restartRequired;enabled:!root.info.busy&&!Store.recording.active&&!Store.displayPreview&&!Store.placementPending;onClicked:Store.send({op:"update-install",value:root.release.tag})}
   IsleButton{text:"Release page";visible:!!root.release;onClicked:Qt.openUrlExternally(root.release.url)}
  }
  IsleText{Layout.fillWidth:true;visible:!!root.release&&root.release.available;text:"Installation keeps a backup and preserves your settings and user data. Restart the shell below after installing.";color:Store.muted;font.pixelSize:11;wrapMode:Text.WordWrap}
  IsleText{Layout.fillWidth:true;visible:!!root.release&&!!root.release.notes;text:root.release?root.release.notes:"";textFormat:Text.PlainText;wrapMode:Text.WrapAnywhere;font.pixelSize:12;maximumLineCount:12;elide:Text.ElideRight}
  IsleText{Layout.fillWidth:true;visible:!!root.info.backup;text:"Backup: "+(root.info.backup||"");textFormat:Text.PlainText;wrapMode:Text.WrapAnywhere;color:Store.muted;font.pixelSize:11}
 }
}
