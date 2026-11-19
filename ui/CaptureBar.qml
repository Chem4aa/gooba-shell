import QtQuick
import QtQuick.Layouts
import QtQuick.Controls.Basic
ColumnLayout {
 Component.onCompleted:Store.send({op:"record-status"})
 IsleText{text:Store.message;visible:text!=="";color:Store.accent;Layout.fillWidth:true;elide:Text.ElideRight}
 RowLayout{
  Layout.fillWidth:true
  IsleText{text:"Game bar";font.pixelSize:20;Layout.fillWidth:true}
  IsleText{text:Store.recording.active?"● Recording":"Capture & controls";color:Store.accent}
  IsleButton{iconName:"close";hint:"Close · Super+G";onClicked:Store.close()}
 }
 RowLayout{
  IsleCombo{id:monitor;Layout.fillWidth:true;model:Store.screenNames;currentIndex:Math.max(0,Store.screenNames.indexOf(Store.dashboardMonitor));enabled:!Store.recording.active}
  CheckBox{id:audio;text:"System audio";checked:true;palette.windowText:Store.ink;palette.highlight:Store.accent}
  IsleButton{iconName:Store.recording.active?"stop":"record";text:Store.recording.active?"Stop recording":"Record";showText:true;enabled:!Store.recording.stopping && Store.recording.available;onClicked:Store.send(Store.recording.active?{op:"record-stop"}:{op:"record-start",monitor:monitor.currentText,audio:audio.checked})}
  IsleButton{iconName:"camera";text:"Screenshot";showText:true;onClicked:Store.send({op:"screenshot"})}
  IsleButton{iconName:"cpu";text:"Game mode";showText:true;selected:Store.config.gaming.enabled;onClicked:Store.send({op:"game-mode"})}
 }
}
