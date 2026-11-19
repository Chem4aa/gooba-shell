import QtQuick
import QtQuick.Layouts
import "ShortcutKeys.js" as ShortcutKeys
ColumnLayout {
 id:root
 property string filter:""
 Component.onDestruction:Store.recordingShortcut=false
 Component.onCompleted:Store.send({op:"shortcuts-list"})
 IsleText{text:"Change a shortcut, then Apply. Leave its keys empty to disable it; Reset restores its default. Layout switching is configured under Keyboard.";Layout.fillWidth:true;wrapMode:Text.WordWrap;color:Store.muted}
 Field{Layout.fillWidth:true;placeholderText:"Filter actions or keys…";onTextChanged:root.filter=text.toLowerCase()}
 IsleText{text:"Reload Hyprland once to discover configured bindings.";visible:Store.shortcuts.length===0;color:Store.muted}
 Repeater {
  model:Store.shortcuts.filter(r=>(r.title+" "+r.value+" "+r.default).toLowerCase().includes(root.filter))
  delegate:Tile {
   required property var modelData
   Layout.fillWidth:true;implicitHeight:100
   ColumnLayout{
    anchors.fill:parent;anchors.margins:12;spacing:6
    IsleText{text:modelData.title;Layout.fillWidth:true;elide:Text.ElideRight}
    RowLayout{
     Field{
      id:shortcutField;Layout.fillWidth:true;text:modelData.value;placeholderText:capturing?"Press shortcut · Escape cancels":"Disabled";selectByMouse:true
      property bool capturing:false
      property string previous:""
      onActiveFocusChanged:if(!activeFocus){if(capturing)text=previous;capturing=false;Store.recordingShortcut=false}
      Keys.priority:Keys.BeforeItem
      Keys.onPressed:event=>{
       if(!capturing)return;
       event.accepted=true;
       if(event.key===Qt.Key_Escape){text=previous;capturing=false;Store.recordingShortcut=false;return;}
       let value=ShortcutKeys.fromEvent(event);
       if(!value)return;
       text=value;capturing=false;
       Store.send({op:"shortcut-set",id:modelData.id,value:value});
      }
      Keys.onReleased:event=>{
       if(!Store.recordingShortcut)return;
       event.accepted=true;
       if(capturing && event.key===Qt.Key_Meta){
        text="SUPER + Super_L";capturing=false;Store.send({op:"shortcut-set",id:modelData.id,value:text});
       }
       if(!capturing && event.modifiers===Qt.NoModifier)Qt.callLater(()=>Store.recordingShortcut=false);
      }
     }
     IsleButton{text:shortcutField.capturing?"Listening…":"Record";showText:true;onClicked:{shortcutField.previous=shortcutField.text;shortcutField.text="";shortcutField.capturing=true;Store.recordingShortcut=true;shortcutField.forceActiveFocus()}}
     IsleButton{text:"Apply";showText:true;onClicked:Store.send({op:"shortcut-set",id:modelData.id,value:shortcutField.text})}
     IsleButton{text:"Reset";showText:true;hint:modelData.default;onClicked:Store.send({op:"shortcut-set",id:modelData.id,value:null})}
    }
   }
  }
 }
}
