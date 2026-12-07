import QtQuick
import QtQuick.Layouts
Tile {
 id:root
 implicitHeight:body.implicitHeight+28
 readonly property var info:Store.updates
 readonly property var release:info.release
 Component.onCompleted:Store.send({op:"update-status"})
 ColumnLayout {
  id:body;anchors.left:parent.left;anchors.right:parent.right;anchors.top:parent.top;anchors.margins:14;spacing:8
  RowLayout {
   Layout.fillWidth:true
   IsleText{text:"Updates";font.pixelSize:15;font.bold:true}
   IsleText{text:root.info.installed;color:Store.muted;font.pixelSize:11;Layout.fillWidth:true}
   IsleButton{iconName:"reboot";subtle:true;hint:root.info.busy?"Checking…":"Check for updates";enabled:Store.connected&&!root.info.busy&&!root.info.restartRequired;onClicked:Store.send({op:"update-check"})}
   IsleButton{text:"Install";selected:true;visible:!!root.release&&root.release.available&&root.release.installable&&!root.info.restartRequired;enabled:!root.info.busy&&!Store.replay.active&&!Store.replay.starting&&!Store.recording.active&&!Store.displayPreview&&!Store.placementPending;onClicked:Store.send({op:"update-install",value:root.release.tag})}
   IsleButton{iconName:"forward";subtle:true;hint:"Release page";visible:!!root.release;onClicked:Qt.openUrlExternally(root.release.url)}
  }
  IsleText{Layout.fillWidth:true;text:root.info.status;color:Store.muted;font.pixelSize:11;textFormat:Text.PlainText;wrapMode:Text.WordWrap}
  IsleText{Layout.fillWidth:true;visible:!!root.release&&!!root.release.notes;text:root.release?root.release.notes:"";textFormat:Text.PlainText;wrapMode:Text.WrapAnywhere;font.pixelSize:11;maximumLineCount:10;elide:Text.ElideRight}
 }
}
