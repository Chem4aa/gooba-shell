import QtQuick
import QtQuick.Layouts
import QtQuick.Controls.Basic
import "../ui"
Rectangle {
 id:root;color:Qt.alpha(Store.colors.background,Store.config.appearance.opacity)
 signal command(var message)
 property int serial:0
 property var activePane:leftPane
 property bool split:false
 property bool previewVisible:true
 property string view:'grid'
 property bool hidden:false
 property string sortBy:'name'
 property bool descending:false
 property var places:[]
 property var bookmarks:[]
 property var preview:({})
 property string previewId:''
 property var jobs:({})
 property bool busy:Object.keys(jobs).some(k=>!jobs[k].finished)
 property string notice:''
 property string home:''
 property string initialLocation:''
 property string dialogAction:''
 property var dialogSources:[]
 property string dialogDestination:''
 property var openApps:[]
 property string openUri:''
 property var contextRow:null
 property var pasteTargets:({})
 function send(msg){msg.id=msg.id||'files-'+(++serial);command(msg);return msg.id;}
 function bytes(n){if(n<1024)return n+' B';let i=Math.min(3,Math.floor(Math.log(n)/Math.log(1024)));return (n/Math.pow(1024,i)).toFixed(1)+' '+['B','KiB','MiB','GiB'][i];}
 function receive(msg){
  if(msg.init){let d=msg.init;if(d.config.appearance)Store.config=d.config;if(d.palette.accent)Store.colors=d.palette;places=d.places;home=d.home;let p=d.preferences;view=p.view||'grid';hidden=!!p.hidden;sortBy=p.sort||'name';descending=!!p.descending;bookmarks=p.bookmarks||[];if(!leftPane.tabs.length)leftPane.newTab(initialLocation||home);}
  if(msg.listing){for(let p of [leftPane,rightPane])if(p.requestId===msg.id)p.accept(msg.listing);}
  if(msg.preview&&msg.id===previewId)preview=msg.preview;
  if(msg.clipboard){let destination=pasteTargets[msg.id];if(destination)operate(msg.clipboard.cut?'move':'copy',msg.clipboard.sources,destination);}
  if(msg.openWith){openApps=msg.openWith;openWith.open();}
  if(msg.job){let j=Object.assign({},jobs);j[msg.job.id]=msg.job;jobs=j;if(msg.job.finished){notice=msg.job.error||'Completed '+msg.job.action+' · '+msg.job.count+' items';leftPane.load(true);if(split)rightPane.load(true);}}
  if(msg.notice)notice=msg.notice;
  if(msg.error){notice=msg.error;for(let p of [leftPane,rightPane])if(p.requestId===msg.id){p.loading=false;p.error=msg.error;p.rows=[];}}
 }
 function save(){send({op:'save',view:view,hidden:hidden,sort:sortBy,descending:descending,bookmarks:bookmarks});}
 function refresh(){leftPane.load(true);if(split)rightPane.load(true);save();}
 function showPreview(row){preview=row;if(previewVisible)previewId=send({op:'preview',uri:row.uri});}
 function operate(action,sources,destination,name){let id=send({op:'operation',action:action,sources:sources||[],destination:destination||'',name:name||''});let j=Object.assign({},jobs);j[id]={id:id,action:action,finished:false};jobs=j;}
 function ask(action){dialogAction=action;dialogSources=activePane.selected.slice();dialogDestination=activePane.uri;nameField.text=action==='rename'&&dialogSources.length?activePane.rows.find(r=>r.uri===dialogSources[0]).name:action==='compress'?'Archive.zip':action==='extract'?'Extracted':'';dialog.open();if(action!=='trash')nameField.forceActiveFocus();}
 function acceptDialog(){
  if(dialogAction==='transfer'){operate(moveChoice.checked?'move':'copy',dialogSources,dialogDestination);}
  else operate(dialogAction,dialogSources,dialogDestination,nameField.text);
  dialog.close();
 }
 function offerTransfer(sources,destination){dialogAction='transfer';dialogSources=sources;dialogDestination=destination;moveChoice.checked=false;dialog.open();}
 function copy(cut){if(activePane.selected.length)send({op:'clipboard',sources:activePane.selected,cut:cut});}
 function paste(){let id=send({op:'paste'}),t=Object.assign({},pasteTargets);t[id]=activePane.uri;pasteTargets=t;}
 function bookmark(row){let uri=row?row.uri:activePane.uri,a=bookmarks.slice(),i=a.findIndex(b=>b.uri===uri);if(i>=0)a.splice(i,1);else a.push({uri:uri,name:row?row.name:decodeURIComponent(uri.replace(/\/$/,'').split('/').pop())||'/'});bookmarks=a;save();}
 function showMenu(point,row){contextRow=row||selectedRow();menu.x=Math.min(point.x,root.width-menu.width-8);menu.y=Math.min(point.y,root.height-menu.implicitHeight-8);menu.open();}
 function selectedRow(){return activePane.rows.find(r=>r.uri===activePane.selected[0]);}
 function toggleSplit(){split=!split;if(split&&!rightPane.tabs.length)rightPane.newTab(leftPane.uri);if(!split)activePane=leftPane;}
 ColumnLayout {
  anchors.fill:parent;anchors.margins:18;spacing:12
  RowLayout{Layout.fillWidth:true;spacing:12
   IsleIcon{name:'folder';color:Store.accent;Layout.preferredWidth:36;Layout.preferredHeight:36}
   ColumnLayout{spacing:0;IsleText{text:'Gooba Files';font.pixelSize:23;font.bold:true}IsleText{text:'Your space, in order';color:Store.muted;font.pixelSize:11}}
   Item{Layout.fillWidth:true}
   IsleButton{iconName:'plus';text:'New folder';showText:width>100;hint:'New folder · Ctrl+Shift+N';onClicked:root.ask('mkdir')}
   IsleButton{subtle:true;iconName:'file';hint:'New empty file';onClicked:root.ask('new-file')}
   IsleButton{subtle:true;iconName:'split';selected:root.split;hint:'Split view · F3';onClicked:root.toggleSplit()}
   IsleButton{subtle:true;iconName:'info';selected:root.previewVisible;hint:'Preview and properties · F4';onClicked:{root.previewVisible=!root.previewVisible;if(root.previewVisible&&root.selectedRow())root.showPreview(root.selectedRow());}}
  }
  RowLayout{Layout.fillWidth:true;spacing:6
   IsleButton{subtle:true;iconName:'cut';hint:'Cut · Ctrl+X';enabled:root.activePane.selected.length>0;onClicked:root.copy(true)}
   IsleButton{subtle:true;iconName:'copy';hint:'Copy · Ctrl+C';enabled:root.activePane.selected.length>0;onClicked:root.copy(false)}
   IsleButton{subtle:true;iconName:'paste';hint:'Paste · Ctrl+V';onClicked:root.paste()}
   IsleButton{subtle:true;iconName:'edit';hint:'Rename · F2';enabled:root.activePane.selected.length===1;onClicked:root.ask('rename')}
   IsleButton{subtle:true;iconName:'trash';hint:'Move to Trash · Delete';enabled:root.activePane.selected.length>0;onClicked:root.ask('trash')}
   IsleButton{subtle:true;iconName:'folder';hint:'Create ZIP archive';enabled:root.activePane.selected.length>0;onClicked:root.ask('compress')}
   IsleButton{subtle:true;iconName:'up';hint:'Extract ZIP or TAR archive into a new folder';enabled:root.activePane.selected.length===1&&!root.selectedRow().directory;onClicked:root.ask('extract')}
   IsleButton{subtle:true;iconName:'terminal';hint:'Terminal here';onClicked:root.send({op:'terminal',uri:root.activePane.uri})}
   IsleButton{subtle:true;iconName:'star';hint:'Bookmark this folder';selected:root.bookmarks.some(b=>b.uri===root.activePane.uri);onClicked:root.bookmark()}
   Item{Layout.fillWidth:true}
   IsleCombo{implicitWidth:125;model:['Name','Size','Modified','Type'];currentIndex:['name','size','modified','mime'].indexOf(root.sortBy);onActivated:{root.sortBy=['name','size','modified','mime'][currentIndex];root.refresh();}}
   IsleButton{subtle:true;iconName:root.descending?'up':'forward';hint:root.descending?'Descending order':'Ascending order';onClicked:{root.descending=!root.descending;root.refresh();}}
   IsleButton{subtle:true;iconName:'modules';selected:root.view==='grid';hint:'Icon view';onClicked:{root.view='grid';root.save();}}
   IsleButton{subtle:true;iconName:'list';selected:root.view==='list';hint:'Details view';onClicked:{root.view='list';root.save();}}
   IsleButton{text:'Hidden';showText:true;selected:root.hidden;hint:'Show hidden files · Ctrl+H';onClicked:{root.hidden=!root.hidden;root.refresh();}}
  }
  RowLayout {
   Layout.fillWidth:true;Layout.fillHeight:true;spacing:12
   Rectangle{Layout.preferredWidth:175;Layout.fillHeight:true;radius:14;color:Qt.alpha(Store.colors.card,.42);border.color:Qt.alpha(Store.colors.border,.55)
   ScrollView{id:placesScroll;anchors.fill:parent;anchors.margins:10;clip:true;contentWidth:availableWidth
    ColumnLayout{width:placesScroll.availableWidth;spacing:5
     IsleText{text:'PLACES';color:Store.muted;font.pixelSize:10;font.bold:true;Layout.bottomMargin:8}
     Repeater{model:root.places
      IsleButton{required property var modelData;Layout.fillWidth:true;text:modelData.name;iconName:modelData.uri==='trash:///'?'trash':modelData.uri===root.home?'home':'folder';showText:true;alignLeft:true;subtle:true;selected:root.activePane.uri===modelData.uri;hint:modelData.uri;onClicked:root.activePane.navigate(modelData.uri)}
     }
     IsleText{text:'BOOKMARKS';color:Store.muted;font.pixelSize:10;font.bold:true;Layout.topMargin:18;Layout.bottomMargin:8}
     Repeater{model:root.bookmarks
      IsleButton{required property var modelData;Layout.fillWidth:true;text:modelData.name;iconName:'star';showText:true;alignLeft:true;subtle:true;hint:modelData.uri;onClicked:root.activePane.navigate(modelData.uri)}
     }
     IsleText{visible:!root.bookmarks.length;Layout.fillWidth:true;text:'Right-click a folder and choose Add to Places.';color:Store.muted;wrapMode:Text.WordWrap;font.pixelSize:11}
    }
   }
   }
   FilePane{id:leftPane;manager:root;paneId:'left';Layout.fillWidth:true;Layout.fillHeight:true;Layout.minimumWidth:280}
   FilePane{id:rightPane;manager:root;paneId:'right';visible:root.split;Layout.fillWidth:true;Layout.fillHeight:true;Layout.minimumWidth:280}
   Rectangle{visible:root.previewVisible && (!root.split||root.width>1350);Layout.preferredWidth:230;Layout.fillHeight:true;color:Qt.alpha(Store.colors.card,.42);radius:14;border.color:Qt.alpha(Store.colors.border,.55)
    ScrollView{id:previewScroll;anchors.fill:parent;anchors.margins:14;clip:true;contentWidth:availableWidth
     ColumnLayout{width:previewScroll.availableWidth;spacing:14
      FileGlyph{entry:root.preview;Layout.preferredWidth:64;Layout.preferredHeight:64;Layout.alignment:Qt.AlignHCenter}
      IsleText{Layout.fillWidth:true;text:root.preview.name||'Select a file';font.bold:true;wrapMode:Text.WrapAnywhere;horizontalAlignment:Text.AlignHCenter}
      Image{visible:!!root.preview.image;source:root.preview.image||'';Layout.fillWidth:true;Layout.preferredHeight:190;fillMode:Image.PreserveAspectFit;asynchronous:true}
      IsleText{Layout.fillWidth:true;text:root.preview.mime||'Preview and properties';wrapMode:Text.WrapAnywhere;color:Store.muted;font.pixelSize:11}
      IsleText{visible:!!root.preview.uri;Layout.fillWidth:true;text:(root.preview.directory?'Folder':root.bytes(root.preview.size||0))+'\n'+(root.preview.modified?new Date(root.preview.modified*1000).toLocaleString():'')+'\nPermissions: '+((root.preview.mode||0)&511).toString(8);wrapMode:Text.WordWrap;color:Store.muted;font.pixelSize:11}
      IsleText{Layout.fillWidth:true;text:root.preview.path||root.preview.uri||'';wrapMode:Text.WrapAnywhere;color:Store.muted;font.pixelSize:11}
      TextArea{visible:!!root.preview.text;Layout.fillWidth:true;text:root.preview.text||'';readOnly:true;selectByMouse:true;wrapMode:Text.WrapAnywhere;color:Store.ink;font.family:'monospace';font.pixelSize:11;background:Rectangle{color:'transparent'}textFormat:TextEdit.PlainText}
     }
    }
   }
  }
  Repeater{model:Object.values(root.jobs).filter(j=>!j.finished)
   RowLayout{required property var modelData;Layout.fillWidth:true
    IsleText{text:modelData.action;Layout.preferredWidth:70;color:Store.accent}
    ProgressBar{Layout.fillWidth:true;from:0;to:modelData.total||1;value:modelData.current||0;indeterminate:!modelData.total;background:Rectangle{implicitHeight:4;color:Store.colors.card;radius:2}contentItem:Item{Rectangle{width:parent.width*parent.parent.visualPosition;height:4;radius:2;color:Store.accent}}}
    IsleText{text:modelData.total?root.bytes(modelData.current)+' / '+root.bytes(modelData.total):'Working…';font.pixelSize:11;color:Store.muted}
    IsleButton{text:'Cancel';showText:true;onClicked:root.send({op:'cancel',id:modelData.id})}
   }
  }
  RowLayout{visible:!!root.notice;Layout.fillWidth:true
   IsleText{Layout.fillWidth:true;text:root.notice;wrapMode:Text.WordWrap;color:Store.accent;font.pixelSize:12;maximumLineCount:4;elide:Text.ElideRight}
   IsleButton{subtle:true;iconName:'close';hint:'Dismiss message';onClicked:root.notice=''}
  }
 }
 Popup {
  id:menu;width:210;padding:8
  background:Rectangle{radius:12;color:Store.colors.background;border.color:Store.colors.border}
  contentItem:ColumnLayout{spacing:4
   Repeater{model:[['Open','folder'],['Open with…','modules'],['Open in new tab','plus'],['Copy','copy'],['Cut','cut'],['Rename','edit'],['Move to Trash','trash'],['Restore from Trash','reboot'],['Add to Places','star']]
    IsleButton{required property var modelData;required property int index;Layout.fillWidth:true;text:index===8&&root.contextRow&&root.bookmarks.some(b=>b.uri===root.contextRow.uri)?"Remove from Places":modelData[0];iconName:modelData[1];showText:true;alignLeft:true;subtle:true;visible:(index!==7||root.activePane.uri.startsWith('trash:'))&&(index!==8||(!!root.contextRow&&root.contextRow.directory&&!root.contextRow.uri.startsWith('trash:')));enabled:!!root.contextRow&&(index!==1||!root.contextRow.directory)
     onClicked:{menu.close();let row=root.contextRow;if(index===0)root.activePane.open(row);else if(index===1){root.openUri=row.uri;root.send({op:'open-with-list',uri:row.uri});}else if(index===2){if(row.directory)root.activePane.newTab(row.uri);}else if(index===3)root.copy(false);else if(index===4)root.copy(true);else if(index===5)root.ask('rename');else if(index===6)root.ask('trash');else if(index===7)root.operate('restore',root.activePane.selected);else root.bookmark(row);}
    }
   }
  }
 }
 Popup {
  id:dialog;anchors.centerIn:parent;width:Math.min(460,root.width-40);padding:22;modal:true;focus:true
  background:Rectangle{radius:18;color:Store.colors.background;border.color:Store.accent}
  contentItem:ColumnLayout{spacing:16
   IsleText{text:root.dialogAction==='mkdir'?'New folder':root.dialogAction==='new-file'?'New file':root.dialogAction==='rename'?'Rename':root.dialogAction==='compress'?'Create ZIP archive':root.dialogAction==='extract'?'Extract archive':root.dialogAction==='transfer'?'Transfer files':'Move to Trash?';font.pixelSize:22;font.bold:true}
   IsleText{Layout.fillWidth:true;wrapMode:Text.WordWrap;color:Store.muted;text:root.dialogAction==='trash'?root.dialogSources.length+' selected items will move to Trash. They can be restored from the sidebar.':root.dialogAction==='transfer'?'Transfer '+root.dialogSources.length+' items to '+decodeURIComponent(root.dialogDestination):'Existing files will never be overwritten.'}
   Field{id:nameField;Layout.fillWidth:true;visible:['mkdir','new-file','rename','compress','extract'].indexOf(root.dialogAction)>=0;placeholderText:'Name';onAccepted:if(text)root.acceptDialog()}
   CheckBox{id:moveChoice;visible:root.dialogAction==='transfer';text:'Move instead of copy';palette.windowText:Store.ink;palette.buttonText:Store.ink}
   RowLayout{Layout.alignment:Qt.AlignRight
    IsleButton{text:'Cancel';showText:true;onClicked:dialog.close()}
    IsleButton{text:root.dialogAction==='trash'?'Move to Trash':'Confirm';showText:true;selected:true;enabled:!nameField.visible||nameField.text.length>0;onClicked:root.acceptDialog()}
   }
  }
 }
 Popup{id:openWith;anchors.centerIn:parent;width:380;padding:18;modal:true;focus:true
  background:Rectangle{radius:16;color:Store.colors.background;border.color:Store.colors.border}
  contentItem:ColumnLayout{spacing:10
   IsleText{text:'Open with';font.pixelSize:21;font.bold:true}
   IsleText{visible:!root.openApps.length;text:'No associated applications found.';color:Store.muted}
   IsleText{Layout.fillWidth:true;text:"Your selection will be remembered for this file type in Gooba Files.";wrapMode:Text.WordWrap;color:Store.muted;font.pixelSize:11}
  Repeater{model:root.openApps
    IsleButton{required property var modelData;Layout.fillWidth:true;text:modelData.name;showText:true;onClicked:{root.send({op:'open-with',uri:root.openUri,app:modelData.id});openWith.close();}}
   }
   IsleButton{text:'Cancel';showText:true;onClicked:openWith.close()}
  }
 }
 Shortcut{sequence:'Ctrl+T';onActivated:root.activePane.newTab(root.activePane.uri)}
 Shortcut{sequence:'Ctrl+W';onActivated:root.activePane.closeTab(root.activePane.tabIndex)}
 Shortcut{sequence:'Ctrl+L';onActivated:root.activePane.focusLocation()}
 Shortcut{sequence:'Ctrl+F';onActivated:root.activePane.focusSearch()}
 Shortcut{sequence:'Alt+Left';onActivated:root.activePane.travel(-1)}
 Shortcut{sequence:'Alt+Right';onActivated:root.activePane.travel(1)}
 Shortcut{sequence:'Alt+Up';onActivated:root.activePane.navigate(root.activePane.parentUri)}
 Shortcut{sequence:'F5';onActivated:root.activePane.load(true)}
 Shortcut{sequence:'F3';onActivated:root.toggleSplit()}
 Shortcut{sequence:'F4';onActivated:root.previewVisible=!root.previewVisible}
 Shortcut{sequence:'Ctrl+H';onActivated:{root.hidden=!root.hidden;root.refresh();}}
 Shortcut{sequence:'Ctrl+Shift+N';onActivated:root.ask('mkdir')}
 Shortcut{sequence:'Ctrl+A';enabled:root.activePane.activeFocus;onActivated:root.activePane.selectAll()}
 Shortcut{sequence:'Ctrl+C';enabled:root.activePane.activeFocus;onActivated:root.copy(false)}
 Shortcut{sequence:'Ctrl+X';enabled:root.activePane.activeFocus;onActivated:root.copy(true)}
 Shortcut{sequence:'Ctrl+V';enabled:root.activePane.activeFocus;onActivated:root.paste()}
 Shortcut{sequence:'Delete';enabled:root.activePane.activeFocus&&root.activePane.selected.length>0;onActivated:root.ask('trash')}
 Shortcut{sequence:'F2';enabled:root.activePane.selected.length===1;onActivated:root.ask('rename')}
}
