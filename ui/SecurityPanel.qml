import QtQuick
import QtQuick.Layouts
import QtQuick.Controls.Basic
ColumnLayout {
 id:root;spacing:12
 readonly property var report:Store.security.report
 Component.onCompleted:Store.send({op:"security-status"})
 Tile{
  Layout.fillWidth:true;implicitHeight:96
  ColumnLayout{anchors.fill:parent;anchors.margins:14
   IsleText{text:"Gooba Security · on demand";font.bold:true;font.pixelSize:19;color:Store.accent}
   IsleText{Layout.fillWidth:true;text:"Background scans: off · Real-time detection: off\nOnly checks you start run. Files are never uploaded, removed or quarantined.";color:Store.muted;font.pixelSize:12;wrapMode:Text.WordWrap}
  }
 }
 RowLayout{
  Layout.fillWidth:true
  IsleButton{text:"Local security check";iconName:"lock";showText:true;enabled:!Store.security.running;onClicked:Store.send({op:"security-start",value:"local"})}
  IsleButton{text:"Package advisories (online)";showText:true;enabled:!Store.security.running;onClicked:Store.send({op:"security-start",value:"packages"})}
 }
 RowLayout{
  Layout.fillWidth:true
  Field{id:target;Layout.fillWidth:true;placeholderText:"File or folder path to scan (for example ~/Downloads)";enabled:!Store.security.running}
  IsleButton{text:"Scan files";showText:true;enabled:!Store.security.running&&target.text.trim().length>0;onClicked:Store.send({op:"security-start",value:"files",path:target.text.trim()})}
 }
 IsleText{Layout.fillWidth:true;text:"ClamAV scans can temporarily use substantial RAM while loading signatures. Package checks contact the Arch security tracker. Missing tools, stale signatures and incomplete checks are reported.";color:Store.muted;font.pixelSize:11;wrapMode:Text.WordWrap}
 RowLayout{
  Layout.fillWidth:true
  IsleText{text:Store.security.status;Layout.fillWidth:true;wrapMode:Text.WordWrap}
  BusyIndicator{running:Store.security.running;visible:running;Layout.preferredWidth:24;Layout.preferredHeight:24}
  IsleButton{text:"Cancel";showText:true;visible:Store.security.running;onClicked:Store.send({op:"security-cancel"})}
 }
 IsleText{visible:!!root.report;Layout.fillWidth:true;text:root.report?new Date(root.report.finished*1000).toLocaleString()+" · "+root.report.duration.toFixed(2)+" s · peak process "+root.report.peakProcessMiB.toFixed(1)+" MiB":"";color:Store.muted;font.pixelSize:11;wrapMode:Text.WordWrap}
 ScrollView{
  id:results;Layout.fillWidth:true;Layout.fillHeight:true;clip:true;contentWidth:availableWidth
  ColumnLayout{width:results.availableWidth;spacing:8
   IsleText{Layout.fillWidth:true;text:root.report?"Coverage: "+root.report.coverage.join(" · "):"No scan started. A report describes only what was checked; it cannot certify that a computer is safe.";wrapMode:Text.WordWrap;color:Store.muted;font.pixelSize:12}
   Repeater{model:root.report?root.report.findings:[]
    delegate:Tile{
     required property var modelData;Layout.fillWidth:true;implicitHeight:body.implicitHeight+24
     ColumnLayout{id:body;anchors.left:parent.left;anchors.right:parent.right;anchors.top:parent.top;anchors.margins:12;spacing:6
      IsleText{Layout.fillWidth:true;text:modelData.severity.toUpperCase()+" · "+modelData.title;font.bold:true;wrapMode:Text.WordWrap;color:modelData.severity==="detection"?"#f18c8c":modelData.severity==="review"||modelData.severity==="incomplete"?"#e6b879":Store.accent}
      IsleText{Layout.fillWidth:true;text:modelData.evidence;textFormat:Text.PlainText;wrapMode:Text.WrapAnywhere;font.pixelSize:12}
      IsleText{Layout.fillWidth:true;visible:!!modelData.advice;text:modelData.advice;wrapMode:Text.WordWrap;color:Store.muted;font.pixelSize:11}
     }
    }
   }
   IsleText{visible:!!root.report&&root.report.omitted>0;text:root.report?root.report.omitted+" additional entries omitted from this bounded report.":"";color:Store.muted}
  }
 }
}
