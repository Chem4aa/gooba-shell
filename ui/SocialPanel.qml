import QtQuick
import QtQuick.Layouts
import QtQuick.Controls.Basic
ScrollView {
 id:root;clip:true;contentWidth:availableWidth
 ColumnLayout{width:root.availableWidth;spacing:14
  IsleText{text:"Social";font.pixelSize:22;color:Store.accent}
  IsleText{Layout.fillWidth:true;text:"Keep your team close";color:Store.muted;wrapMode:Text.WordWrap}
  Repeater{model:Store.state.social||[{id:"discord",name:"Discord",installed:false,running:false},{id:"teams",name:"Microsoft Teams",installed:false,running:false}]
   Tile{
    required property var modelData;Layout.fillWidth:true;implicitHeight:130
    ColumnLayout{anchors.fill:parent;anchors.margins:12;spacing:8
     RowLayout{Layout.fillWidth:true
      IsleIcon{name:"windows";color:Store.accent;Layout.preferredWidth:25;Layout.preferredHeight:25}
      IsleText{text:modelData.name;Layout.fillWidth:true;font.bold:true;elide:Text.ElideRight}
      Rectangle{width:7;height:7;radius:4;color:modelData.running?Store.accent:Store.muted}
     }
     IsleText{Layout.fillWidth:true;text:modelData.running?"App running":modelData.installed?"Desktop app available":"Continue in your browser";color:Store.muted;font.pixelSize:11;wrapMode:Text.WordWrap}
     IsleButton{Layout.fillWidth:true;text:modelData.running?"Switch to app":modelData.installed?"Open app":"Open web app";showText:true;onClicked:Store.send({op:"social-open",value:modelData.id})}
    }
   }
  }
  IsleText{Layout.fillWidth:true;text:"Sign in, chat and join calls in the app. Escape or click outside to return to your game.";font.pixelSize:11;color:Store.muted;wrapMode:Text.WordWrap}
 }
}
