import QtQuick
import QtQuick.Layouts
import QtQuick.Controls.Basic
Item {
 id:root
 implicitHeight:430
 property string kind:"icons"
 property string query:""
 readonly property string settingKey:kind==="brand"?"appearance.mainIcon":kind==="icons"?"appearance.iconTheme":kind==="cursors"?"appearance.cursorTheme":"appearance.font"
 readonly property var brandBuiltins:[
  {id:"isle",name:"Gooba"},
  {id:"home",name:"Home"},
  {id:"action",name:"Bolt"},
  {id:"star",name:"Star"},
  {id:"modules",name:"Grid"},
  {id:"windows",name:"Windows"},
  {id:"terminal",name:"Terminal"},
  {id:"cpu",name:"Chip"},
  {id:"wallpaper",name:"Frame"},
  {id:"weather",name:"Cloud"},
  {id:"monitor",name:"Monitor"},
  {id:"disk",name:"Drive"},
  {id:"media",name:"Music"},
  {id:"clock",name:"Clock"},
  {id:"search",name:"Compass"},
  {id:"settings",name:"Sliders"}
 ]
 readonly property var brandChoices:{
  let rows=brandBuiltins.slice();
  if(Store.brandIconIsImage)rows.unshift({id:Store.brandIconValue,name:"Custom image",image:Store.brandIconSource});
  return rows.filter(x=>x.name.toLowerCase().indexOf(query.toLowerCase())>=0 || x.id.toLowerCase().indexOf(query.toLowerCase())>=0);
 }
 readonly property var choices:kind==="brand"?brandChoices:(Store.appearanceAssets[kind]||[]).filter(x=>x.name.toLowerCase().indexOf(query.toLowerCase())>=0)
 Component.onCompleted:Store.send({op:"appearance-list"})
 ColumnLayout{anchors.fill:parent;spacing:10
  RowLayout{Layout.fillWidth:true
   Repeater{model:[{id:"brand",name:"Logo",icon:"isle"},{id:"icons",name:"Icons",icon:"modules"},{id:"cursors",name:"Cursors",icon:"mouse"},{id:"fonts",name:"Fonts",icon:"edit"}]
    IsleButton{required property var modelData;text:modelData.name;iconName:modelData.icon;showText:true;selected:root.kind===modelData.id;subtle:root.kind!==modelData.id;onClicked:{root.kind=modelData.id;root.query="";filter.clear()}}
   }
   Item{Layout.fillWidth:true}
   IsleButton{visible:root.kind==="brand";iconName:"wallpaper";text:"Custom…";showText:true;subtle:true;hint:"Choose PNG, SVG, or WebP image";onClicked:Store.send({op:"brand-icon-select"})}
   IsleButton{visible:root.kind==="brand"&&Store.brandIconValue!=="isle";iconName:"reboot";subtle:true;hint:"Reset to Gooba logo";onClicked:Store.set("appearance.mainIcon","isle")}
   IsleButton{visible:root.kind!=="brand";iconName:"reboot";subtle:true;hint:"Refresh installed packs and fonts";onClicked:Store.send({op:"appearance-list"})}
  }
  Field{id:filter;Layout.fillWidth:true;placeholderText:"Filter "+(root.kind==="brand"?"logos":root.kind)+"…";onTextChanged:root.query=text}
  GridView{
   id:grid;Layout.fillWidth:true;Layout.fillHeight:true;clip:true
   cellWidth:root.kind==="brand"?width/Math.max(1,Math.floor(width/132)):width/Math.max(1,Math.floor(width/230))
   cellHeight:root.kind==="brand"?116:145
   model:root.choices
   ScrollBar.vertical:ScrollBar{}
   delegate:Rectangle{
    id:card;required property var modelData
    width:grid.cellWidth-8;height:grid.cellHeight-8;radius:14
    property bool selected:Store.setting(root.settingKey)===modelData.id
    color:Qt.alpha(Store.colors.card,.8);border.width:selected?2:1;border.color:selected?Store.accent:Store.colors.border
    ColumnLayout{anchors.fill:parent;anchors.margins:12;spacing:8
     Item{Layout.fillWidth:true;Layout.fillHeight:true
      Image{anchors.centerIn:parent;width:44;height:44;visible:root.kind==="brand"&&!!card.modelData.image;source:card.modelData.image||"";fillMode:Image.PreserveAspectFit;smooth:true;asynchronous:true;sourceSize:Qt.size(96,96)}
      IsleIcon{anchors.centerIn:parent;width:36;height:36;visible:root.kind==="brand"&&!card.modelData.image;name:card.modelData.id;color:card.selected?Store.accent:Store.ink}
      Row{anchors.centerIn:parent;spacing:8;visible:root.kind!=="fonts"&&root.kind!=="brand"
       Repeater{model:card.modelData.previews||[]
        Image{required property string modelData;width:root.kind==="cursors"?46:32;height:width;source:modelData;fillMode:Image.PreserveAspectFit;asynchronous:true;sourceSize:Qt.size(92,92)}
       }
      }
      Column{anchors.centerIn:parent;width:parent.width;visible:root.kind==="fonts";spacing:4
       IsleText{text:"Aa Bb 0123";font.family:card.modelData.id;font.pixelSize:27;color:Store.accent;width:parent.width;horizontalAlignment:Text.AlignHCenter;elide:Text.ElideRight}
       IsleText{text:"Gooba feels like home";font.family:card.modelData.id;font.pixelSize:13;width:parent.width;horizontalAlignment:Text.AlignHCenter;elide:Text.ElideRight}
      }
     }
     IsleText{Layout.fillWidth:true;text:card.modelData.name;font.bold:card.selected;horizontalAlignment:Text.AlignHCenter;elide:Text.ElideRight;color:card.selected?Store.accent:Store.ink;font.pixelSize:root.kind==="brand"?12:Store.config.appearance.fontSize}
    }
    MouseArea{anchors.fill:parent;cursorShape:Qt.PointingHandCursor;enabled:!Store.settingsPending[root.settingKey];onClicked:Store.set(root.settingKey,card.modelData.id)}
    Accessible.role:Accessible.Button;Accessible.name:card.modelData.name;Accessible.onPressAction:Store.set(root.settingKey,card.modelData.id)
    activeFocusOnTab:true;Keys.onReturnPressed:Store.set(root.settingKey,modelData.id);Keys.onSpacePressed:Store.set(root.settingKey,modelData.id)
   }
   IsleText{anchors.centerIn:parent;visible:grid.count===0;text:Store.appearanceError||"No matching assets.";color:Store.muted;width:parent.width;wrapMode:Text.WordWrap;horizontalAlignment:Text.AlignHCenter}
  }
 }
}
