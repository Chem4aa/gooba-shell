import QtQuick
import QtQuick.Layouts
Item {
 id:root
 property string pending:""
 readonly property var actions:[{id:"lock",title:"Lock",icon:"lock"},{id:"suspend",title:"Suspend",icon:"suspend"},{id:"hibernate",title:"Hibernate",icon:"hibernate"},{id:"reboot",title:"Restart",icon:"reboot"},{id:"poweroff",title:"Shut down",icon:"session"},{id:"logout",title:"Log out",icon:"logout"}]
 GridLayout {
  anchors.fill:parent;columns:3;rowSpacing:12;columnSpacing:12;visible:!root.pending
  Repeater {model:root.actions
   delegate:Tile {
    required property var modelData
    Layout.fillWidth:true;Layout.fillHeight:true
    glowing:hit.containsMouse || activeFocus
    radius:Store.slimeTheme ? 22 : Store.config.appearance.cardRadius
    color:(hit.containsMouse || activeFocus)?Qt.alpha(Store.accent,Store.slimeTheme ? .24 : .18):Qt.alpha(Store.colors.card, Store.slimeTheme ? .76 : 1)
    border.color:(hit.containsMouse || activeFocus)?Store.accent:(Store.slimeTheme ? Qt.alpha(Store.accent,.24) : Store.colors.border)
    Behavior on color { ColorAnimation { duration: Store.motion ? 120 : 0 } }
    ColumnLayout{anchors.centerIn:parent;spacing:12
     IsleIcon{name:modelData.icon;color:Store.accent;Layout.preferredWidth:48;Layout.preferredHeight:48;Layout.alignment:Qt.AlignHCenter}
     IsleText{text:modelData.title;Layout.alignment:Qt.AlignHCenter;font.pixelSize:16}
    }
    MouseArea{id:hit;anchors.fill:parent;hoverEnabled:true;onClicked:if(modelData.id==="lock")Store.send({op:"lock"});else root.pending=modelData.id}
    Accessible.role:Accessible.Button;Accessible.name:modelData.title
    activeFocusOnTab:true;Keys.onReturnPressed:hit.clicked(null)
   }
  }
 }
 ColumnLayout {
  id:confirmation;objectName:"confirmation"
  anchors.centerIn:parent;width:Math.min(parent.width-24,420);visible:!!root.pending;spacing:18
  IsleIcon{name:root.pending==="poweroff"?"session":root.pending;Layout.preferredWidth:56;Layout.preferredHeight:56;Layout.alignment:Qt.AlignHCenter;color:Store.accent}
  IsleText{text:"Confirm "+(root.actions.find(a=>a.id===root.pending) || {}).title+"?";font.pixelSize:24;Layout.fillWidth:true;horizontalAlignment:Text.AlignHCenter;wrapMode:Text.WordWrap}
  IsleText{text:"Save your work before continuing.";color:Store.muted;Layout.fillWidth:true;horizontalAlignment:Text.AlignHCenter;wrapMode:Text.WordWrap}
  RowLayout{
   objectName:"confirmationButtons";Layout.alignment:Qt.AlignHCenter;spacing:12
   IsleButton{text:"Cancel";Layout.preferredWidth:130;showText:true;onClicked:root.pending=""}
   IsleButton{text:"Confirm";Layout.preferredWidth:130;showText:true;selected:true;onClicked:{Store.send({op:"power",value:root.pending,confirmed:true});root.pending=""}}
  }
 }
}
