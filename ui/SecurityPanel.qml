import QtQuick
import QtQuick.Layouts
import QtQuick.Controls.Basic
ColumnLayout {
 id:root;spacing:10
 readonly property var report:Store.security.report
 Component.onCompleted:Store.send({op:"security-status"})
 RowLayout{
  Layout.fillWidth:true
  IsleButton{text:"Local check";iconName:"lock";showText:true;enabled:!Store.security.running;onClicked:Store.send({op:"security-start",value:"local"})}
  IsleButton{text:"Advisories";iconName:"network";showText:true;enabled:!Store.security.running;onClicked:Store.send({op:"security-start",value:"packages"})}
  Item{Layout.fillWidth:true}
  IsleText{text:"On-demand only";color:Store.muted;font.pixelSize:11}
 }
 RowLayout{
  Layout.fillWidth:true
  Field{id:target;Layout.fillWidth:true;placeholderText:"Path to scan (e.g. ~/Downloads)";enabled:!Store.security.running}
  IsleButton{iconName:"search";text:"Scan";showText:true;enabled:!Store.security.running&&target.text.trim().length>0;onClicked:Store.send({op:"security-start",value:"files",path:target.text.trim()})}
 }
 RowLayout{
  Layout.fillWidth:true
  IsleText{text:Store.security.status;Layout.fillWidth:true;wrapMode:Text.WordWrap;font.pixelSize:12}
  BusyIndicator{running:Store.security.running;visible:running;Layout.preferredWidth:22;Layout.preferredHeight:22}
  IsleButton{iconName:"close";subtle:true;hint:"Cancel scan";visible:Store.security.running;onClicked:Store.send({op:"security-cancel"})}
 }
 IsleText{visible:!!root.report;Layout.fillWidth:true;text:root.report?new Date(root.report.finished*1000).toLocaleString()+" · "+root.report.duration.toFixed(1)+" s · "+root.report.peakProcessMiB.toFixed(0)+" MiB":"";color:Store.muted;font.pixelSize:11}
 ScrollView{
  id:results;Layout.fillWidth:true;Layout.fillHeight:true;clip:true;contentWidth:availableWidth
  ColumnLayout{width:results.availableWidth;spacing:8
   IsleText{Layout.fillWidth:true;text:root.report?root.report.coverage.join(" · "):"No scan run yet.";wrapMode:Text.WordWrap;color:Store.muted;font.pixelSize:11}
   Repeater{model:root.report?root.report.findings:[]
    delegate:Tile{
     required property var modelData;Layout.fillWidth:true;implicitHeight:body.implicitHeight+24
     ColumnLayout{id:body;anchors.left:parent.left;anchors.right:parent.right;anchors.top:parent.top;anchors.margins:12;spacing:5
      IsleText{Layout.fillWidth:true;text:modelData.severity.toUpperCase()+" · "+modelData.title;font.bold:true;wrapMode:Text.WordWrap;color:modelData.severity==="detection"?"#f18c8c":modelData.severity==="review"||modelData.severity==="incomplete"?"#e6b879":Store.accent}
      IsleText{Layout.fillWidth:true;text:modelData.evidence;textFormat:Text.PlainText;wrapMode:Text.WrapAnywhere;font.pixelSize:12}
      IsleText{Layout.fillWidth:true;visible:!!modelData.advice;text:modelData.advice;wrapMode:Text.WordWrap;color:Store.muted;font.pixelSize:11}
     }
    }
   }
   IsleText{visible:!!root.report&&root.report.omitted>0;text:root.report?root.report.omitted+" more entries omitted.":"";color:Store.muted}
  }
 }
}
