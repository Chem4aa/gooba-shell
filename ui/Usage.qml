import QtQuick
import QtQuick.Layouts
import QtQuick.Controls.Basic
ColumnLayout {
 id:root;spacing:10
 readonly property var snapshot:Store.usage
 function percent(n){return typeof n==="number"?n.toFixed(1)+"%":"Unavailable";}
 function bytes(n){return typeof n==="number"?(n/1073741824).toFixed(1)+" GiB":"—";}
 Component.onCompleted:Store.send({op:"usage"})
 Timer{interval:1000;running:Store.expanded&&Store.panel==="usage";repeat:true;onTriggered:Store.send({op:"usage"})}
 RowLayout{
  Layout.fillWidth:true
  IsleText{text:"Last 60 seconds · updates every second";color:Store.muted;Layout.fillWidth:true;font.pixelSize:11;wrapMode:Text.WordWrap}
  IsleButton{iconName:"tasks";text:"Processes";showText:true;onClicked:Store.open("tasks")}
 }
 ScrollView {
  Layout.fillWidth:true;Layout.fillHeight:true;clip:true;contentWidth:availableWidth
  ColumnLayout{
   width:parent.width;spacing:12
   Repeater{
    model:[{title:"CPU",icon:"cpu",metric:"cpu",value:root.snapshot.cpu,detail:(root.snapshot.cores||[]).length+" logical cores"},
           {title:"RAM",icon:"memory",metric:"memory",value:root.snapshot.memory,detail:root.bytes(root.snapshot.memoryUsed)+" used / "+root.bytes(root.snapshot.memoryTotal)+" total · "+root.bytes(root.snapshot.memoryAvailable)+" available"}].concat((root.snapshot.gpuDetails||[]).map(g=>({title:g.name,icon:"gpu",gpu:g.id,value:g.usage,detail:"VRAM "+root.bytes(g.vramUsed)+" / "+(g.vramTotal>0?root.bytes(g.vramTotal):"—")+(g.temperature===null?"":" · "+g.temperature+" °C")})))
    delegate:Tile{
     required property var modelData
     Layout.fillWidth:true;implicitHeight:modelData.metric==="cpu"?190:174
     ColumnLayout{
      anchors.fill:parent;anchors.margins:14;spacing:6
      RowLayout{
       Layout.fillWidth:true
       IsleIcon{name:modelData.icon;Layout.preferredWidth:24;Layout.preferredHeight:24;color:Store.accent}
       IsleText{text:modelData.title;Layout.fillWidth:true;font.bold:true;elide:Text.ElideRight}
       IsleText{text:root.percent(modelData.value);color:Store.accent;font.pixelSize:19}
      }
      IsleText{text:modelData.detail;Layout.fillWidth:true;wrapMode:Text.WordWrap;font.pixelSize:11;color:Store.muted}
      UsageGraph{Layout.fillWidth:true;Layout.fillHeight:true;Layout.minimumHeight:55;samples:root.snapshot.history||[];metric:modelData.metric||"";gpu:modelData.gpu||""}
      RowLayout{Layout.fillWidth:true;IsleText{text:"−60 s";font.pixelSize:10;color:Store.muted}Item{Layout.fillWidth:true}IsleText{text:"Now · 0–100%";font.pixelSize:10;color:Store.muted}}
     }
    }
   }
   Tile{
    Layout.fillWidth:true;implicitHeight:coreFlow.implicitHeight+54
    ColumnLayout{anchors.fill:parent;anchors.margins:14;spacing:10
     IsleText{text:"CPU cores";font.bold:true}
     Flow{id:coreFlow;Layout.fillWidth:true;spacing:7
      Repeater{model:root.snapshot.cores||[]
       delegate:Rectangle{
        required property var modelData
        width:76;height:37;radius:9;color:Store.colors.background;border.width:1;border.color:Store.colors.border
        Rectangle{anchors.left:parent.left;anchors.bottom:parent.bottom;height:3;radius:2;width:parent.width*(modelData.usage||0)/100;color:Store.accent}
        IsleText{anchors.centerIn:parent;font.pixelSize:10;text:modelData.name.replace("cpu","#")+" · "+(modelData.usage===null?"—":Math.round(modelData.usage)+"%")}
       }
      }
     }
    }
   }
   IsleText{Layout.fillWidth:true;text:"Swap: "+root.bytes(root.snapshot.swapUsed)+" / "+root.bytes(root.snapshot.swapTotal)+" · RAM usage excludes reclaimable memory.";wrapMode:Text.WordWrap;color:Store.muted;font.pixelSize:11}
   IsleText{Layout.fillWidth:true;visible:!(root.snapshot.gpuDetails||[]).length;text:"GPU telemetry is not exposed by this driver.";color:Store.muted}
  }
 }
}
