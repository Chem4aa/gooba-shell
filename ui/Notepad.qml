import QtQuick
import QtQuick.Layouts
import QtQuick.Controls.Basic
Item {
 id:root
 Connections{target:Store;function onFlushDrafts(){root.persist()}}
 property alias editorObject:editor
 property var tabs:[]
 property int current:0
 property bool loading:false
 property bool ready:false
 property string pendingClose:""
 property var saveSnapshots:({})
 readonly property var active:tabs[current] || ({id:"",text:"",path:"",revision:"",savedText:""})
 readonly property bool dirty:editor.text!==active.savedText
 function blank(){return {id:Date.now().toString()+Math.random(),text:"",path:"",revision:"",savedText:""}}
 function htmlEscape(s){return s.replace(/&/g,"&amp;").replace(/</g,"&lt;").replace(/>/g,"&gt;").replace(/"/g,"&quot;")}
 function flush(){if(loading || !tabs.length)return;tabs[current].text=editor.text;tabs[current].path=path.text;tabs=tabs.slice();}
 function persist(){if(!ready)return;flush();Store.send({op:"notes-session-save",tabs:tabs,active:current})}
 function show(index,skipFlush){if(!skipFlush)flush();loading=true;current=index;let n=tabs[index];path.text=n.path;
  let clean=n.text===n.savedText;editor.text=/^\s*(<!DOCTYPE|<html|<p[ >])/i.test(n.text)?n.text:htmlEscape(n.text).replace(/\n/g,"<br>");
  n.text=editor.text;if(clean)n.savedText=editor.text;tabs=tabs.slice();loading=false;editor.forceActiveFocus();images.update();
 }
 function newTab(){if(tabs.length>=24){Store.message="Close a tab before opening another.";return;}flush();tabs=tabs.concat([blank()]);show(tabs.length-1);persist()}
 function closeTab(index,force){flush();let n=tabs[index];if(!force && n.text!==n.savedText){pendingClose=n.id;return;}let keep=active.id;loading=true;let list=tabs.slice();list.splice(index,1);if(!list.length)list=[blank()];tabs=list;let found=tabs.findIndex(t=>t.id===keep);current=found>=0?found:Math.min(index,tabs.length-1);loading=false;show(current,true);pendingClose="";persist()}
 function save(){flush();let n=active;if(!path.text.trim()){Store.message="Choose a .html file to preserve formatting and images, or .txt for plain text.";return;}
  saveSnapshots[n.id]=editor.text;
  Store.send({op:"note-save",tabId:n.id,path:path.text,revision:n.revision,text:/\.html?$/i.test(path.text)?editor.text:editor.getText(0,editor.length)});
 }
 function insertList(ordered){let selected=editor.selectedText || "List item";let start=editor.selectionStart;editor.remove(start,editor.selectionEnd);let tag=ordered?"ol":"ul";editor.insert(start,"<"+tag+"><li>"+selected.split("\n").map(htmlEscape).join("</li><li>")+"</li></"+tag+">");editor.forceActiveFocus()}
 function paste(){Store.send({op:"note-paste",tabId:active.id,position:editor.cursorPosition})}
 function format(name){let font=editor.cursorSelection.font;font[name]=!font[name];editor.cursorSelection.font=font;editor.forceActiveFocus()}
 Component.onCompleted:{tabs=[blank()];show(0);Store.send({op:"notes-session"})}
 Connections {
  target:Store
  function onNoteSessionChanged(){if(root.ready)return;let s=Store.noteSession;if(!s)return;root.loading=true;root.tabs=s.tabs;root.current=s.active;root.loading=false;root.show(s.active,true);root.ready=true}
  function onNoteChanged(){let n=Store.note;root.flush();let index=root.tabs.findIndex(t=>t.path===n.path && n.path!=="");if(index<0){if(root.tabs.length>=24){Store.message="Close a tab before opening another.";return;}root.tabs=root.tabs.concat([Object.assign({},n,{id:root.blank().id})]);index=root.tabs.length-1;}root.show(index);root.persist()}
  function onNoteSavedChanged(){let n=Store.noteSaved;let index=root.tabs.findIndex(t=>t.id===n.tabId);if(index<0)return;let t=root.tabs[index];t.revision=n.revision;t.path=n.path;t.savedText=root.saveSnapshots[t.id];delete root.saveSnapshots[t.id];if(index===root.current)path.text=n.path;root.tabs=root.tabs.slice();root.persist()}
  function onNotePasteChanged(){let result=Store.notePaste;if(!result || result.tabId!==root.active.id)return;
   if(result.image){let im=result.image;let w=Math.min(480,im.width);editor.insert(Math.min(result.position,editor.length),'<img src="'+im.url+'" width="'+w+'" height="'+Math.round(w*im.height/im.width)+'" />');images.update()}
   else editor.paste();editor.forceActiveFocus();
  }
  function onNoteOpenChanged(){if(!Store.noteOpen)root.persist()}
 }
 Timer{id:draft;interval:500;onTriggered:root.persist()}
 Shortcut{sequence:"Ctrl+S";enabled:Store.noteOpen;onActivated:root.save()}
 Shortcut{sequence:"Ctrl+N";enabled:Store.noteOpen;onActivated:root.newTab()}
 Shortcut{sequence:"Ctrl+B";enabled:Store.noteOpen;onActivated:root.format("bold")}
 Shortcut{sequence:"Ctrl+I";enabled:Store.noteOpen;onActivated:root.format("italic")}
 ColumnLayout {
  anchors.fill:parent;spacing:10
  RowLayout{IsleIcon{name:"edit";color:Store.accent} IsleText{text:"Notepad";font.pixelSize:22;Layout.fillWidth:true} IsleButton{text:"New tab";onClicked:root.newTab()} IsleButton{text:"Save";selected:root.dirty;onClicked:root.save()}}
  ScrollView{Layout.fillWidth:true;Layout.preferredHeight:44;clip:true
   Row{spacing:6
    Repeater{model:root.tabs
     delegate:Row{required property var modelData;required property int index;spacing:2
      IsleButton{text:(modelData.path.split('/').pop() || "Untitled")+(modelData.text!==modelData.savedText?" •":"");selected:index===root.current;onClicked:root.show(index)}
      IsleButton{iconName:"close";implicitWidth:30;hint:"Close tab";onClicked:root.closeTab(index,false)}
     }
    }
   }
  }
  RowLayout{Field{id:path;Layout.fillWidth:true;placeholderText:"~/Documents/note.html"} IsleButton{text:"Open in tab";onClicked:Store.send({op:"note-open",value:path.text})}}
  RowLayout{
   IsleButton{text:"Bold";onClicked:root.format("bold")}
   IsleButton{text:"Italic";onClicked:root.format("italic")}
   IsleButton{text:"Underline";onClicked:root.format("underline")}
   IsleButton{text:"• List";onClicked:root.insertList(false)}
   IsleButton{text:"1. List";onClicked:root.insertList(true)}
   IsleButton{text:"Paste";onClicked:root.paste()}
   IsleButton{text:"Undo";enabled:editor.canUndo;onClicked:editor.undo()}
   IsleButton{text:"Redo";enabled:editor.canRedo;onClicked:editor.redo()}
  }
  RowLayout{visible:root.pendingClose!=="";IsleText{text:"Close this tab and discard unsaved changes?";color:Store.accent;Layout.fillWidth:true} IsleButton{text:"Cancel";onClicked:root.pendingClose=""} IsleButton{text:"Discard";onClicked:root.closeTab(root.tabs.findIndex(t=>t.id===root.pendingClose),true)}}
  RowLayout {
   id:images
   property var entries:[]
   function update(){let found=[];let pattern=/<img\b[^>]*>/gi;let match;while((match=pattern.exec(editor.text))!==null)found.push(match[0]);entries=found;}
   visible:entries.length>0
   IsleText{text:"Resize image";color:Store.muted}
   IsleCombo{id:imageChoice;model:images.entries.map((_,i)=>"Image "+(i+1));Layout.preferredWidth:150}
   SpinBox{id:imageWidth;from:40;to:1600;value:480;editable:true;palette.text:Store.ink;palette.base:Store.colors.card;palette.button:Store.colors.card}
   IsleText{text:"px";color:Store.muted}
   IsleButton{text:"Apply size";onClicked:{let old=images.entries[imageChoice.currentIndex];if(!old)return;let w=/width="([0-9.]+)"/.exec(old);let h=/height="([0-9.]+)"/.exec(old);let ratio=w && h?Number(h[1])/Number(w[1]):1;let next=old.replace(/\s(?:width|height)="[^"]*"/g,"").replace(/\s*\/?\s*>$/, ' width="'+imageWidth.value+'" height="'+Math.round(imageWidth.value*ratio)+'" />');editor.text=editor.text.replace(old,next);images.update()}}
  }
  ScrollView {
   Layout.fillWidth:true;Layout.fillHeight:true;clip:true
   TextArea{
    id:editor;objectName:"noteEditor";textFormat:TextEdit.RichText;wrapMode:TextEdit.Wrap;selectByMouse:true;persistentSelection:true
    color:Store.ink;selectionColor:Store.accent;selectedTextColor:Store.colors.background;font.family:Store.config.appearance.font;font.pixelSize:16
    placeholderText:"Write something…";placeholderTextColor:Store.muted
    background:Rectangle{color:Store.colors.card;radius:12}
    onTextChanged:if(!root.loading){draft.restart();images.update()}
    Keys.onPressed:event=>{if(event.key===Qt.Key_V && (event.modifiers&Qt.ControlModifier)){event.accepted=true;root.paste()}}
   }
  }
  IsleText{text:Store.message || "HTML preserves formatting and pictures · .txt exports plain text · Tabs recover automatically";color:Store.muted;Layout.fillWidth:true;wrapMode:Text.WordWrap}
 }
}
