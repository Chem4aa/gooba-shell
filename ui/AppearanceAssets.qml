import QtQuick
import QtQuick.Layouts
import QtQuick.Controls.Basic
Item {
 id:root
 implicitHeight:430
 property string kind:"icons"
 property string query:""
 readonly property string settingKey:kind==="icons"?"appearance.iconTheme":kind==="cursors"?"appearance.cursorTheme":"appearance.font"
 readonly property var choices:(Store.appearanceAssets[kind]||[]).filter(x=>x.name.toLowerCase().indexOf(query.toLowerCase())>=0)
 Component.onCompleted:Store.send({op:"appearance-list"})
 ColumnLayout{anchors.fill:parent;spacing:10
  RowLayout{Layout.fillWidth:true
   Repeater{model:[{id:"icons",name:"Icons",icon:"modules"},{id:"cursors",name:"Cursors",icon:"mouse"},{id:"fonts",name:"Fonts",icon:"edit"}]
    IsleButton{required property var modelData;text:modelData.name;iconName:modelData.icon;showText:true;selected:root.kind===modelData.id;onClicked:{root.kind=modelData.id;root.query="";filter.clear()}}
   }
   Item{Layout.fillWidth:true}
   IsleButton{iconName:"reboot";subtle:true;hint:"Refresh installed packs and fonts";onClicked:Store.send({op:"appearance-list"})}
  }
  Field{id:filter;Layout.fillWidth:true;placeholderText:"Filter installed "+root.kind+"…";onTextChanged:root.query=text}
  IsleText{Layout.fillWidth:true;text:root.kind==="icons"?"Application and file icons · Gooba action icons keep their rounded design":root.kind==="cursors"?"Pointer, link and text cursor previews · size is adjustable below":"The quick brown fox · each card uses its own installed font";color:Store.muted;font.pixelSize:11;wrapMode:Text.WordWrap}
  GridView{
   id:grid;Layout.fillWidth:true;Layout.fillHeight:true;clip:true
   cellWidth:width/Math.max(1,Math.floor(width/230));cellHeight:145
   model:root.choices
   ScrollBar.vertical:ScrollBar{}
   delegate:Rectangle{
    id:card;required property var modelData
    width:grid.cellWidth-8;height:grid.cellHeight-8;radius:14
    property bool selected:Store.setting(root.settingKey)===modelData.id
    color:Qt.alpha(Store.colors.card,.8);border.width:selected?2:1;border.color:selected?Store.accent:Store.colors.border
    ColumnLayout{anchors.fill:parent;anchors.margins:12;spacing:8
     Item{Layout.fillWidth:true;Layout.fillHeight:true
      Row{anchors.centerIn:parent;spacing:8;visible:root.kind!=="fonts"
       Repeater{model:card.modelData.previews||[]
        Image{required property string modelData;width:root.kind==="cursors"?46:32;height:width;source:modelData;fillMode:Image.PreserveAspectFit;asynchronous:true;sourceSize:Qt.size(92,92)}
       }
      }
      Column{anchors.centerIn:parent;width:parent.width;visible:root.kind==="fonts";spacing:4
       IsleText{text:"Aa Bb 0123";font.family:card.modelData.id;font.pixelSize:27;color:Store.accent;width:parent.width;horizontalAlignment:Text.AlignHCenter;elide:Text.ElideRight}
       IsleText{text:"Gooba feels like home";font.family:card.modelData.id;font.pixelSize:13;width:parent.width;horizontalAlignment:Text.AlignHCenter;elide:Text.ElideRight}
      }
     }
     IsleText{Layout.fillWidth:true;text:card.modelData.name;font.bold:card.selected;horizontalAlignment:Text.AlignHCenter;elide:Text.ElideRight;color:card.selected?Store.accent:Store.ink}
    }
    MouseArea{anchors.fill:parent;cursorShape:Qt.PointingHandCursor;enabled:!Store.settingsPending[root.settingKey];onClicked:Store.set(root.settingKey,card.modelData.id)}
    Accessible.role:Accessible.Button;Accessible.name:card.modelData.name;Accessible.onPressAction:Store.set(root.settingKey,card.modelData.id)
    activeFocusOnTab:true;Keys.onReturnPressed:Store.set(root.settingKey,modelData.id);Keys.onSpacePressed:Store.set(root.settingKey,modelData.id)
   }
   IsleText{anchors.centerIn:parent;visible:grid.count===0;text:Store.appearanceError||"No matching assets. Refresh to scan installed packs.";color:Store.muted;width:parent.width;wrapMode:Text.WordWrap;horizontalAlignment:Text.AlignHCenter}
  }
 }
}
