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
 property var disks:[]
 property var bookmarks:[]
 property var preview:({})
 property string previewId:''
 property var propertiesData:({})
 property var propertiesDisk:null
 property var propertiesHistory:[]
 property string propertiesId:''
 property var usageData:null
 property string usageId:''
 property var jobs:({})
 property bool busy:Object.keys(jobs).some(k=>!jobs[k].finished)
 property string notice:''
 property string home:''
 property string initialLocation:''
 property var pickerConfig:null
 property string selectUri:''
 property string propertiesUri:''
 readonly property bool isPicker:!!pickerConfig&&!!pickerConfig.mode
 readonly property string pickerMode:isPicker?pickerConfig.mode:''
 property int activeFilterIndex:0
 property bool pickerFinished:false
 property string overwriteTargetUri:''
 property string overwriteTargetName:''
 signal pickerSubmitted()
 readonly property var pickerFilters:{
  if(!isPicker||!pickerConfig.filters||!pickerConfig.filters.length)return [];
  let list=pickerConfig.filters.slice();
  let hasAll=list.some(f=>(f.globs||[]).indexOf('*')>=0||(f.globs||[]).indexOf('*.*')>=0);
  if(!hasAll)list.push({label:'All files',globs:['*'],mimes:[]});
  return list;
 }
 readonly property var activeFilter:(pickerFilters.length&&activeFilterIndex>=0&&activeFilterIndex<pickerFilters.length)?pickerFilters[activeFilterIndex]:null
 property string dialogAction:''
 property var dialogSources:[]
 property string dialogDestination:''
 property var openApps:[]
 property string openUri:''
 property string openExt:''
 property var contextRow:null
 property var pasteTargets:({})
 property var draggingUris:[]
 function send(msg){msg.id=msg.id||'files-'+(++serial);command(msg);return msg.id;}
 function bytes(n){if(!n||n<1024)return (n||0)+' B';let i=Math.min(4,Math.floor(Math.log(n)/Math.log(1024)));return (n/Math.pow(1024,i)).toFixed(1)+' '+['B','KiB','MiB','GiB','TiB'][i];}
 function receive(msg){
  if(msg.init){let d=msg.init;if(d.config.appearance)Store.config=d.config;if(d.palette.accent)Store.colors=d.palette;places=d.places;disks=d.disks||[];home=d.home;let p=d.preferences;view=p.view||'grid';hidden=!!p.hidden;sortBy=p.sort||'name';descending=!!p.descending;bookmarks=p.bookmarks||[];if(selectUri)leftPane.pendingSelectUri=selectUri;if(!leftPane.tabs.length)leftPane.newTab(initialLocation||home);if(propertiesUri){let pu=propertiesUri;propertiesUri='';Qt.callLater(()=>openProperties({uri:pu,name:decodeURIComponent(pu.replace(/\/$/,'').split('/').pop())||'/'}));}}
  if(msg.disks)disks=msg.disks;
  if(msg.listing){for(let p of [leftPane,rightPane])if(p.requestId===msg.id)p.accept(msg.listing);}
  if(msg.preview&&msg.id===previewId)preview=msg.preview;
  if(msg.properties&&msg.id===propertiesId)propertiesData=msg.properties;
  if(msg.usage&&msg.id===usageId)usageData=msg.usage;
  if(msg.clipboard){let destination=pasteTargets[msg.id];if(destination)operate(msg.clipboard.cut?'move':'copy',msg.clipboard.sources,destination);}
  if(msg.openWith){openApps=msg.openWith;openWith.open();}
  if(msg.job){let j=Object.assign({},jobs);j[msg.job.id]=msg.job;jobs=j;if(msg.job.finished){notice=msg.job.error||(msg.job.action==='empty-trash'?(msg.job.count?('Emptied Trash · '+msg.job.count+' items'):'Trash is already empty'):('Completed '+msg.job.action+' · '+msg.job.count+' items'));leftPane.load(true);if(split)rightPane.load(true);send({op:'disks'});}}
  if(msg.notice)notice=msg.notice;
  if(msg.error){notice=msg.error;for(let p of [leftPane,rightPane])if(p.requestId===msg.id){p.loading=false;p.error=msg.error;p.rows=[];}if(msg.id===usageId&&usageData)usageData=Object.assign({},usageData,{scanning:false});}
 }
 function save(){send({op:'save',view:view,hidden:hidden,sort:sortBy,descending:descending,bookmarks:bookmarks});}
 function refresh(){leftPane.load(true);if(split)rightPane.load(true);send({op:'disks'});save();}
 function openProperties(row,disk,pushHistory){
  let uri=disk?disk.uri:(row?row.uri:activePane.uri);
  if(!uri)return;
  if(pushHistory&&propertiesData&&(propertiesData.uri||propertiesDisk)){let h=propertiesHistory.slice();h.push({row:propertiesData,disk:propertiesDisk});propertiesHistory=h;}
  else if(!pushHistory)propertiesHistory=[];
  send({op:'cancel-usage'});
  propertiesDisk=disk||null;
  propertiesData=row||{uri:uri,path:disk?disk.mountpoint:'',name:disk?disk.name:(decodeURIComponent(uri.replace(/\/$/,'').split('/').pop())||'/'),directory:!!disk||!row};
  let isDir=!!disk||!!propertiesData.directory;
  usageData=isDir?{scanning:true,size:0,files:0,folders:0,skipped:0,top:[]}:null;
  propertiesId=send({op:'properties',uri:uri});
  usageId=isDir?send({op:'folder-usage',uri:uri}):'';
  if(!propertiesDialog.opened)propertiesDialog.open();
 }
 function propertiesBack(){
  if(!propertiesHistory.length)return;
  let h=propertiesHistory.slice(),prev=h.pop();propertiesHistory=h;
  openProperties(prev.row,prev.disk,false);
  propertiesHistory=h;
 }
 function showPreview(row){preview=row;if(previewVisible)previewId=send({op:'preview',uri:row.uri});}
 function operate(action,sources,destination,name){let id=send({op:'operation',action:action,sources:sources||[],destination:destination||'',name:name||''});let j=Object.assign({},jobs);j[id]={id:id,action:action,finished:false};jobs=j;}
 function ask(action){dialogAction=action;dialogSources=activePane.selected.slice();dialogDestination=activePane.uri;nameField.text=action==='rename'&&dialogSources.length?activePane.rows.find(r=>r.uri===dialogSources[0]).name:action==='compress'?'Archive.zip':action==='extract'?'Extracted':'';dialog.open();if(action!=='trash'&&action!=='empty-trash')nameField.forceActiveFocus();}
 function askEmptyTrash(){dialogAction='empty-trash';dialogSources=[];dialogDestination='trash:///';nameField.text='';dialog.open();}
 function acceptDialog(){
  if(dialogAction==='transfer'){operate(moveChoice.checked?'move':'copy',dialogSources,dialogDestination);}
  else if(dialogAction==='empty-trash'){operate('empty-trash',[],'trash:///');}
  else operate(dialogAction,dialogSources,dialogDestination,nameField.text);
  dialog.close();
 }
 function offerTransfer(sources,destination){dialogAction='transfer';dialogSources=sources;dialogDestination=destination;moveChoice.checked=false;dialog.open();}
 function normUri(u){return (u||'').replace(/\/+$/,'');}
 function parentOfUri(u){let s=normUri(u),i=s.lastIndexOf('/');return i>7?s.slice(0,i):(s.startsWith('file://')?'file:///':'');}
 function extractDropUris(drop){
  let uris=[];
  if(drop&&drop.hasUrls&&drop.urls&&drop.urls.length){
   for(let i=0;i<drop.urls.length;i++)uris.push(drop.urls[i].toString());
  } else if(drop&&drop.formats&&drop.formats.indexOf('text/uri-list')>=0){
   let raw=drop.getDataAsString('text/uri-list')||'';
   for(let line of raw.split(/\r?\n/)){let s=line.trim();if(s&&!s.startsWith('#'))uris.push(s);}
  }
  if(!uris.length&&draggingUris.length)uris=draggingUris.slice();
  return uris;
 }
 function moveDropped(sources,destination){
  if(!sources||!sources.length||!destination)return false;
  if(destination==='trash:///'){operate('trash',sources,'');return true;}
  let dest=normUri(destination);
  let filtered=sources.filter(u=>{let s=normUri(u);return s&&s!==dest&&parentOfUri(s)!==dest;});
  if(!filtered.length)return false;
  operate('move',filtered,destination);
  return true;
 }
 function copy(cut){if(activePane.selected.length)send({op:'clipboard',sources:activePane.selected,cut:cut});}
 function paste(targetUri){let id=send({op:'paste'}),t=Object.assign({},pasteTargets);t[id]=targetUri||activePane.uri;pasteTargets=t;}
 function bookmark(row){let uri=row?row.uri:activePane.uri,a=bookmarks.slice(),i=a.findIndex(b=>b.uri===uri);if(i>=0)a.splice(i,1);else a.push({uri:uri,name:row?row.name:decodeURIComponent(uri.replace(/\/$/,'').split('/').pop())||'/'});bookmarks=a;save();}
 function openContextMenu(point){menu.targetX=point.x;menu.targetY=point.y;menu.x=Math.max(8,Math.min(point.x,root.width-menu.width-8));menu.y=Math.max(8,point.y);menu.open();}
 function showMenu(point,row){contextRow=row||selectedRow();openContextMenu(point);}
 function showBlankMenu(point){contextRow=null;openContextMenu(point);}
 function showTrashMenu(point){trashMenu.targetX=point.x;trashMenu.targetY=point.y;trashMenu.x=Math.max(8,Math.min(point.x,root.width-trashMenu.width-8));trashMenu.y=Math.max(8,point.y);trashMenu.open();}
 function extensionOf(name){if(!name)return '';if(name.startsWith('.')&&name.indexOf('.',1)<0)return '';let i=name.lastIndexOf('.');return i>0?name.slice(i).toLowerCase():'';}
 function globToRegex(pat){return new RegExp('^'+pat.replace(/[.+^${}()|[\]\\]/g,'\\$&').replace(/\*/g,'.*').replace(/\?/g,'.')+'$','i');}
 function matchesPickerFilter(row){
  if(!row||row.directory||!activeFilter)return true;
  let globs=activeFilter.globs||[],mimes=activeFilter.mimes||[];
  if(!globs.length&&!mimes.length)return true;
  for(let g of globs){if(g==='*'||g==='*.*'||globToRegex(g).test(row.name||''))return true;}
  for(let m of mimes){if(m==='*/*'||m===row.mime||(m.endsWith('/*')&&(row.mime||'').startsWith(m.slice(0,-1))))return true;}
  return false;
 }
 function setSaveName(name){if(pickerMode==='save'&&name)saveNameField.text=name;}
 function childUri(baseUri,name){let clean=(baseUri||'').replace(/\/+$/,'');return clean+'/'+encodeURIComponent(name);}
 function finishPicker(ok,uris,expandFolders){
  if(pickerFinished)return;
  pickerFinished=true;
  send({op:'picker-finish',ok:ok,uris:uris||[],expandFolders:!!expandFolders,resultFile:(pickerConfig&&pickerConfig.resultFile)||''});
  pickerSubmitted();
 }
 function cancelPicker(){finishPicker(false,[]);}
 function confirmPicker(explicitUris,skipOverwrite){
  if(!isPicker)return;
  if(pickerMode==='save'){
   let name=(saveNameField.text||'').trim();
   if(!name||name.indexOf('/')>=0){notice='Enter a valid file name.';return;}
   let target=childUri(activePane.uri,name);
   let exists=!skipOverwrite&&activePane.rows.some(r=>!r.directory&&r.name===name);
   if(exists){overwriteTargetUri=target;overwriteTargetName=name;overwriteDialog.open();return;}
   finishPicker(true,[target]);
  } else if(pickerMode==='directory'){
   let sel=activePane.rows.filter(r=>r.directory&&activePane.selectedUris.has(r.uri));
   if(sel.length>1 && pickerConfig && pickerConfig.multiple){
    finishPicker(true,sel.map(r=>normUri(r.uri)||r.uri));
   } else if(sel.length>=1){
    finishPicker(true,[normUri(sel[0].uri)||sel[0].uri]);
   } else {
    finishPicker(true,[normUri(activePane.uri)||activePane.uri]);
   }
  } else if(pickerMode==='save-files'){
   let names=(pickerConfig&&pickerConfig.files)||[];
   let out=names.length?names.map(n=>childUri(activePane.uri,n)):[activePane.uri];
   finishPicker(true,out);
  } else if(pickerMode==='open-multiple'){
   let chosen=explicitUris&&explicitUris.length?explicitUris:activePane.rows.filter(r=>activePane.selectedUris.has(r.uri)).map(r=>r.uri);
   if(!chosen.length){notice='Select files or a folder first.';return;}
   let hasDir=activePane.rows.some(r=>r.directory&&chosen.indexOf(r.uri)>=0);
   finishPicker(true,chosen,hasDir);
  } else {
   let selDirs=activePane.rows.filter(r=>r.directory&&activePane.selectedUris.has(r.uri));
   let uris=explicitUris&&explicitUris.length?explicitUris:activePane.rows.filter(r=>!r.directory&&activePane.selectedUris.has(r.uri)).map(r=>r.uri);
   if(!uris.length&&selDirs.length===1){activePane.navigate(selDirs[0].uri);return;}
   if(!uris.length){notice='Select a file first.';return;}
   finishPicker(true,[uris[0]]);
  }
 }
 function selectedRow(){return activePane.rows.find(r=>r.uri===activePane.selected[0]);}
 function isImageRow(row){return !!row && !row.directory && ((!!row.mime && row.mime.indexOf('image/')===0) || /\.(png|jpe?g|webp|gif|bmp|tiff?|avif|heic|heif|svg|ico|jxl|tga|qoi|ppm|pgm|pbm)$/i.test(row.name||''));}
 function copyNames(row){let srcs=activePane.selected.length>0?activePane.selected:(row?[row.uri]:[]);if(srcs.length)send({op:'copy-name',sources:srcs});}
 function copyPaths(row){let srcs=activePane.selected.length>0?activePane.selected:(row?[row.uri]:[activePane.uri]);if(srcs.length)send({op:'copy-path',sources:srcs});}
 function copyImage(row){let target=row||selectedRow();if(isImageRow(target))send({op:'copy-image',uri:target.uri});}
 function toggleSplit(){split=!split;if(split&&!rightPane.tabs.length)rightPane.newTab(leftPane.uri);if(!split)activePane=leftPane;}
 ColumnLayout {
  anchors.fill:parent;anchors.margins:18;spacing:12
  RowLayout{Layout.fillWidth:true;spacing:12
   IsleIcon{name:'folder';color:Store.accent;Layout.preferredWidth:36;Layout.preferredHeight:36}
   ColumnLayout{spacing:0;IsleText{text:root.isPicker?(root.pickerConfig.title||'Choose file'):'Gooba Files';font.pixelSize:23;font.bold:true}IsleText{text:root.isPicker?'Gooba Files':'Your space, in order';color:Store.muted;font.pixelSize:11}}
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
   Rectangle{Layout.preferredWidth:208;Layout.fillHeight:true;radius:14;color:Qt.alpha(Store.colors.card,.42);border.color:Qt.alpha(Store.colors.border,.55)
   ScrollView{id:placesScroll;anchors.fill:parent;anchors.margins:10;clip:true;contentWidth:availableWidth
    ColumnLayout{width:placesScroll.availableWidth;spacing:5
     IsleText{text:'PLACES';color:Store.muted;font.pixelSize:10;font.bold:true;Layout.bottomMargin:6}
     Repeater{model:root.places
      IsleButton{required property var modelData;Layout.fillWidth:true;text:modelData.name;iconName:modelData.uri==='trash:///'?'trash':modelData.uri===root.home?'home':modelData.uri==='file:///'?'disk':'folder';showText:true;alignLeft:true;subtle:!placeDrop.containsDrag;selected:root.activePane.uri===modelData.uri||placeDrop.containsDrag;hint:modelData.uri==='trash:///'?'Trash · Right-click for options':modelData.uri;onClicked:root.activePane.navigate(modelData.uri)
       DropArea{id:placeDrop;anchors.fill:parent;onEntered:drag=>{drag.accepted=drag.hasUrls||root.draggingUris.length>0;};onDropped:drop=>{if(root.moveDropped(root.extractDropUris(drop),modelData.uri))drop.accept(Qt.MoveAction);}}
       MouseArea{
        id:trashRightMouse
        anchors.fill:parent;acceptedButtons:Qt.RightButton;visible:modelData.uri==='trash:///'
        onClicked:mouse=>{let pt=trashRightMouse.mapToItem(root,mouse.x,mouse.y);root.showTrashMenu(pt);}
       }
      }
     }
     RowLayout{visible:root.disks.length>0;Layout.fillWidth:true;Layout.topMargin:14;Layout.bottomMargin:4
      IsleText{text:'DISKS';color:Store.muted;font.pixelSize:10;font.bold:true}
      Item{Layout.fillWidth:true}
      IsleButton{subtle:true;iconName:'reboot';iconSize:12;implicitWidth:22;implicitHeight:22;hint:'Refresh disk space';onClicked:root.send({op:'disks'})}
     }
     Repeater{model:root.disks
      Rectangle {
       required property var modelData
       readonly property bool isCurrent:root.activePane.uri===modelData.uri
       Layout.fillWidth:true;implicitHeight:diskCol.implicitHeight+14;radius:12
       color:isCurrent?Qt.alpha(Store.accent,.18):diskMouse.containsMouse?Qt.alpha(Store.accent,.10):Qt.alpha(Store.colors.background,.35)
       border.width:diskDrop.containsDrag?2:1;border.color:diskDrop.containsDrag?Store.accent:isCurrent?Qt.alpha(Store.accent,.55):Qt.alpha(Store.colors.border,.45)
       DropArea{id:diskDrop;anchors.fill:parent;onEntered:drag=>{drag.accepted=drag.hasUrls||root.draggingUris.length>0;};onDropped:drop=>{if(root.moveDropped(root.extractDropUris(drop),modelData.uri))drop.accept(Qt.MoveAction);}}
       MouseArea {
        id:diskMouse;anchors.fill:parent;hoverEnabled:true;acceptedButtons:Qt.LeftButton|Qt.RightButton;cursorShape:Qt.PointingHandCursor
        onClicked:mouse=>{if(mouse.button===Qt.RightButton)root.openProperties(null,modelData);else root.activePane.navigate(modelData.uri);}
       }
       IsleToolTip{visible:diskMouse.containsMouse;text:modelData.name+' ('+modelData.mountpoint+')\n'+root.bytes(modelData.used)+' / '+root.bytes(modelData.total)+' ('+modelData.percent+'%)\nClick to open · Right-click or info for space breakdown'}
       ColumnLayout {
        id:diskCol;spacing:5
        anchors{left:parent.left;right:parent.right;top:parent.top;margins:7}
        RowLayout {
         Layout.fillWidth:true;spacing:6
         IsleIcon{Layout.preferredWidth:15;Layout.preferredHeight:15;name:'disk';color:Store.accent}
         IsleText{Layout.fillWidth:true;text:modelData.name;font.pixelSize:11;font.bold:true;elide:Text.ElideRight}
         IsleButton{subtle:true;iconName:'info';iconSize:12;implicitWidth:22;implicitHeight:22;hint:'Disk properties & largest folders';onClicked:root.openProperties(null,modelData)}
        }
        Rectangle {
         Layout.fillWidth:true;height:4;radius:2;color:Qt.alpha(Store.colors.border,.45);clip:true
         Rectangle{height:parent.height;radius:2;width:Math.max(3,parent.width*Math.min(1,(modelData.percent||0)/100));color:Store.accent}
        }
        RowLayout {
         Layout.fillWidth:true
         IsleText{text:root.bytes(modelData.free)+' free';color:Store.muted;font.pixelSize:10;elide:Text.ElideRight;Layout.fillWidth:true}
         IsleText{text:Math.round(modelData.percent||0)+'%';color:Store.muted;font.pixelSize:10}
        }
       }
      }
     }
     IsleText{text:'BOOKMARKS';color:Store.muted;font.pixelSize:10;font.bold:true;Layout.topMargin:14;Layout.bottomMargin:6}
     Repeater{model:root.bookmarks
      IsleButton{required property var modelData;Layout.fillWidth:true;text:modelData.name;iconName:'star';showText:true;alignLeft:true;subtle:!bmDrop.containsDrag;selected:bmDrop.containsDrag;hint:modelData.uri;onClicked:root.activePane.navigate(modelData.uri)
       DropArea{id:bmDrop;anchors.fill:parent;onEntered:drag=>{drag.accepted=drag.hasUrls||root.draggingUris.length>0;};onDropped:drop=>{if(root.moveDropped(root.extractDropUris(drop),modelData.uri))drop.accept(Qt.MoveAction);}}
      }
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
  Rectangle {
   visible:root.isPicker;Layout.fillWidth:true;implicitHeight:pickerRow.implicitHeight+20;radius:14
   color:Qt.alpha(Store.colors.card,.62);border.width:1;border.color:Qt.alpha(Store.accent,.55)
   RowLayout {
    id:pickerRow;anchors{left:parent.left;right:parent.right;verticalCenter:parent.verticalCenter;leftMargin:14;rightMargin:14}
    spacing:10
    IsleText{visible:root.pickerMode==='save';text:'File name';color:Store.muted;font.pixelSize:12}
    Field{id:saveNameField;visible:root.pickerMode==='save';Layout.fillWidth:true;text:(root.pickerConfig&&root.pickerConfig.currentName)||'';placeholderText:'File name…';onAccepted:root.confirmPicker()}
    IsleText{visible:root.pickerMode!=='save';Layout.fillWidth:true;elide:Text.ElideMiddle;color:Store.muted;font.pixelSize:12;text:{
     if(root.pickerMode==='directory'){
      let dirs=root.activePane.rows.filter(r=>r.directory&&root.activePane.selectedUris.has(r.uri));
      if(dirs.length>1 && root.pickerConfig && root.pickerConfig.multiple)return dirs.length+' folders selected';
      if(dirs.length>=1)return 'Selected folder: '+dirs[0].name;
      return 'Current folder: '+(root.activePane.displayPath||root.activePane.uri);
     }
     if(root.pickerMode==='save-files')return 'Folder: '+(root.activePane.displayPath||root.activePane.uri);
     let items=root.activePane.rows.filter(r=>root.activePane.selectedUris.has(r.uri));
     if(root.pickerMode==='open-multiple'){
      let dirs=items.filter(r=>r.directory);
      if(items.length===0)return 'Select files or a folder';
      if(items.length===1&&dirs.length===1)return 'Folder: '+dirs[0].name+' (all files inside)';
      return items.length===1?items[0].name:items.length+' items selected'+(dirs.length?' (includes folder)':'');
     }
     let files=items.filter(r=>!r.directory);
     return files.length===0?'Select a file':files[0].name;
    }}
    IsleCombo{visible:root.pickerFilters.length>0;implicitWidth:190;model:root.pickerFilters.map(f=>f.label);currentIndex:root.activeFilterIndex;onActivated:root.activeFilterIndex=currentIndex}
    IsleButton{text:'Cancel';showText:true;subtle:true;onClicked:root.cancelPicker()}
    IsleButton{text:(root.pickerConfig&&root.pickerConfig.acceptLabel)||'Open';showText:true;selected:true
     enabled:root.pickerMode==='save'?saveNameField.text.trim().length>0:(root.pickerMode==='directory'||root.pickerMode==='save-files'||(root.pickerMode==='open-multiple'?root.activePane.selected.length>0:root.activePane.selected.length>0))
     onClicked:root.confirmPicker()
    }
   }
  }
 }
 Popup {
  id:menu;width:215;padding:8
  property real targetX:0
  property real targetY:0
  onAboutToShow:{
   let h=implicitHeight||(contentItem?contentItem.implicitHeight+topPadding+bottomPadding:240);
   x=Math.max(8,Math.min(targetX,root.width-width-8));
   y=Math.max(8,Math.min(targetY,root.height-h-8));
  }
  background:Rectangle{radius:12;color:Store.colors.background;border.color:Store.colors.border}
  contentItem:ColumnLayout{spacing:4
   Repeater{
    model:root.contextRow?[
     {id:'open',label:'Open',icon:'folder'},
     {id:'open-with',label:'Open with…',icon:'modules'},
     {id:'new-tab',label:'Open in new tab',icon:'plus'},
     {id:'copy',label:'Copy',icon:'copy'},
     {id:'cut',label:'Cut',icon:'cut'},
     {id:'copy-name',label:'Copy name',icon:'file'},
     {id:'copy-path',label:'Copy path',icon:'file'},
     {id:'copy-image',label:'Copy image',icon:'wallpaper'},
     {id:'paste-into',label:'Paste into folder',icon:'paste'},
     {id:'rename',label:'Rename',icon:'edit'},
     {id:'trash',label:'Move to Trash',icon:'trash'},
     {id:'restore',label:'Restore from Trash',icon:'reboot'},
     {id:'places',label:'Add to Places',icon:'star'},
     {id:'props',label:'Properties',icon:'info'}
    ]:[]
    IsleButton{
     required property var modelData
     Layout.fillWidth:true
     text:modelData.id==='places'&&root.contextRow&&root.bookmarks.some(b=>b.uri===root.contextRow.uri)?'Remove from Places':modelData.label
     iconName:modelData.icon;showText:true;alignLeft:true;subtle:true
     visible:(modelData.id!=='copy-image'||root.isImageRow(root.contextRow))
          &&(modelData.id!=='paste-into'||(!!root.contextRow&&root.contextRow.directory&&!root.contextRow.uri.startsWith('trash:')))
          &&(modelData.id!=='restore'||root.activePane.uri.startsWith('trash:'))
          &&(modelData.id!=='places'||(!!root.contextRow&&root.contextRow.directory&&!root.contextRow.uri.startsWith('trash:')))
     enabled:!!root.contextRow&&(modelData.id!=='open-with'||!root.contextRow.directory)&&(modelData.id!=='new-tab'||root.contextRow.directory)
     onClicked:{
      menu.close();let row=root.contextRow;let act=modelData.id;
      if(act==='open')root.activePane.open(row);
      else if(act==='open-with'){root.openUri=row.uri;root.openExt=root.extensionOf(row.name);root.send({op:'open-with-list',uri:row.uri});}
      else if(act==='new-tab'){if(row.directory)root.activePane.newTab(row.uri);}
      else if(act==='copy')root.copy(false);
      else if(act==='cut')root.copy(true);
      else if(act==='copy-name')root.copyNames(row);
      else if(act==='copy-path')root.copyPaths(row);
      else if(act==='copy-image')root.copyImage(row);
      else if(act==='paste-into')root.paste(row.uri);
      else if(act==='rename')root.ask('rename');
      else if(act==='trash')root.ask('trash');
      else if(act==='restore')root.operate('restore',root.activePane.selected);
      else if(act==='places')root.bookmark(row);
      else root.openProperties(row,null);
     }
    }
   }
   Repeater{
    model:root.contextRow?[]:[
     {id:'paste',label:'Paste',icon:'paste'},
     {id:'mkdir',label:'New folder',icon:'plus'},
     {id:'new-file',label:'New file',icon:'file'},
     {id:'copy-dir-path',label:'Copy folder path',icon:'copy'},
     {id:'terminal',label:'Open terminal here',icon:'terminal'},
     {id:'refresh',label:'Refresh',icon:'reboot'},
     {id:'select-all',label:'Select all',icon:'modules'},
     {id:'empty-trash',label:'Empty Trash',icon:'trash'},
     {id:'places',label:'Add to Places',icon:'star'},
     {id:'props',label:'Properties',icon:'info'}
    ]
    IsleButton{
     required property var modelData
     Layout.fillWidth:true
     text:modelData.id==='places'&&root.bookmarks.some(b=>b.uri===root.activePane.uri)?'Remove from Places':modelData.label
     iconName:modelData.icon;showText:true;alignLeft:true;subtle:true
     visible:(modelData.id!=='empty-trash'||root.activePane.uri.startsWith('trash:'))&&(modelData.id!=='places'||!root.activePane.uri.startsWith('trash:'))
     onClicked:{
      menu.close();let act=modelData.id;
      if(act==='paste')root.paste();
      else if(act==='mkdir')root.ask('mkdir');
      else if(act==='new-file')root.ask('new-file');
      else if(act==='copy-dir-path')root.send({op:'copy-path',sources:[root.activePane.uri]});
      else if(act==='terminal')root.send({op:'terminal',uri:root.activePane.uri});
      else if(act==='refresh')root.activePane.load(true);
      else if(act==='select-all')root.activePane.selectAll();
      else if(act==='empty-trash')root.askEmptyTrash();
      else if(act==='places')root.bookmark();
      else root.openProperties(null,null);
     }
    }
   }
  }
 }
 Popup {
  id:trashMenu;width:205;padding:8
  property real targetX:0
  property real targetY:0
  onAboutToShow:{
   let h=implicitHeight||(contentItem?contentItem.implicitHeight+topPadding+bottomPadding:140);
   x=Math.max(8,Math.min(targetX,root.width-width-8));
   y=Math.max(8,Math.min(targetY,root.height-h-8));
  }
  background:Rectangle{radius:12;color:Store.colors.background;border.color:Store.colors.border}
  contentItem:ColumnLayout{spacing:4
   IsleButton{Layout.fillWidth:true;text:'Open';iconName:'folder';showText:true;alignLeft:true;subtle:true;onClicked:{trashMenu.close();root.activePane.navigate('trash:///');}}
   IsleButton{Layout.fillWidth:true;text:'Empty Trash';iconName:'trash';showText:true;alignLeft:true;subtle:true;onClicked:{trashMenu.close();root.askEmptyTrash();}}
   IsleButton{Layout.fillWidth:true;text:'Properties';iconName:'info';showText:true;alignLeft:true;subtle:true;onClicked:{trashMenu.close();root.openProperties({uri:'trash:///',name:'Trash',directory:true,path:'trash:///'},null);}}
  }
 }
 Popup {
  id:dialog;anchors.centerIn:parent;width:Math.min(460,root.width-40);padding:22;modal:true;focus:true
  background:Rectangle{radius:18;color:Store.colors.background;border.color:Store.accent}
  contentItem:ColumnLayout{spacing:16
   IsleText{text:root.dialogAction==='mkdir'?'New folder':root.dialogAction==='new-file'?'New file':root.dialogAction==='rename'?'Rename':root.dialogAction==='compress'?'Create ZIP archive':root.dialogAction==='extract'?'Extract archive':root.dialogAction==='transfer'?'Transfer files':root.dialogAction==='empty-trash'?'Empty Trash?':'Move to Trash?';font.pixelSize:22;font.bold:true}
   IsleText{Layout.fillWidth:true;wrapMode:Text.WordWrap;color:Store.muted;text:root.dialogAction==='empty-trash'?'All items in Trash will be permanently deleted. This cannot be undone.':root.dialogAction==='trash'?root.dialogSources.length+' selected items will move to Trash. They can be restored from the sidebar.':root.dialogAction==='transfer'?'Transfer '+root.dialogSources.length+' items to '+decodeURIComponent(root.dialogDestination):'Existing files will never be overwritten.'}
   Field{id:nameField;Layout.fillWidth:true;visible:['mkdir','new-file','rename','compress','extract'].indexOf(root.dialogAction)>=0;placeholderText:'Name';onAccepted:if(text)root.acceptDialog()}
   CheckBox{id:moveChoice;visible:root.dialogAction==='transfer';text:'Move instead of copy';palette.windowText:Store.ink;palette.buttonText:Store.ink}
   RowLayout{Layout.alignment:Qt.AlignRight
    IsleButton{text:'Cancel';showText:true;onClicked:dialog.close()}
    IsleButton{text:root.dialogAction==='empty-trash'?'Empty Trash':root.dialogAction==='trash'?'Move to Trash':'Confirm';showText:true;selected:true;enabled:!nameField.visible||nameField.text.length>0;onClicked:root.acceptDialog()}
   }
  }
 }
 Popup{id:openWith;anchors.centerIn:parent;width:390;padding:18;modal:true;focus:true
  onAboutToShow:rememberExt.checked=false
  background:Rectangle{radius:16;color:Store.colors.background;border.color:Store.colors.border}
  contentItem:ColumnLayout{spacing:10
   IsleText{text:'Open with';font.pixelSize:20;font.bold:true}
   IsleText{visible:!root.openApps.length;text:'No associated applications found.';color:Store.muted}
   CheckBox{id:rememberExt;visible:root.openApps.length>0;checked:false;text:root.openExt?('Use this for '+root.openExt+' files'):'Use this for this file type';palette.windowText:Store.ink;palette.buttonText:Store.ink;palette.highlight:Store.accent}
   ScrollView{id:appsScroll;visible:root.openApps.length>0;Layout.fillWidth:true;Layout.preferredHeight:Math.min(300,appsCol.implicitHeight);clip:true;contentWidth:availableWidth
    ColumnLayout{id:appsCol;width:appsScroll.availableWidth;spacing:6
     Repeater{model:root.openApps
      IsleButton{required property var modelData;Layout.fillWidth:true;text:modelData.name;showText:true;alignLeft:true;onClicked:{root.send({op:'open-with',uri:root.openUri,app:modelData.id,remember:rememberExt.checked});openWith.close();}}
     }
    }
   }
   IsleButton{text:'Cancel';showText:true;subtle:true;Layout.alignment:Qt.AlignRight;onClicked:openWith.close()}
  }
 }
 Popup{id:overwriteDialog;anchors.centerIn:parent;width:Math.min(420,root.width-40);padding:20;modal:true;focus:true
  background:Rectangle{radius:18;color:Store.colors.background;border.color:Store.accent}
  contentItem:ColumnLayout{spacing:14
   IsleText{text:'Replace existing file?';font.pixelSize:19;font.bold:true}
   IsleText{Layout.fillWidth:true;wrapMode:Text.WordWrap;color:Store.muted;text:'"'+root.overwriteTargetName+'" already exists in this folder.'}
   RowLayout{Layout.alignment:Qt.AlignRight
    IsleButton{text:'Cancel';showText:true;subtle:true;onClicked:overwriteDialog.close()}
    IsleButton{text:'Replace';showText:true;selected:true;onClicked:{overwriteDialog.close();root.finishPicker(true,[root.overwriteTargetUri]);}}
   }
  }
 }
 PropertiesDialog {
  id:propertiesDialog;manager:root;info:root.propertiesData;diskInfo:root.propertiesDisk;usage:root.usageData;canGoBack:root.propertiesHistory.length>0
  onGoBack:root.propertiesBack()
  onOpenFolder:uri=>root.activePane.navigate(uri)
  onDrillDown:row=>root.openProperties(row,null,true)
  onStopScan:root.send({op:'cancel-usage'})
  onRescan:uri=>{root.usageData={scanning:true,size:0,files:0,folders:0,skipped:0,top:[]};root.usageId=root.send({op:'folder-usage',uri:uri});}
  onCancelled:root.send({op:'cancel-usage'})
 }
 Shortcut{sequence:'Escape';enabled:root.isPicker&&!menu.opened&&!dialog.opened&&!openWith.opened&&!propertiesDialog.opened&&!overwriteDialog.opened;onActivated:root.cancelPicker()}
 Shortcut{sequence:'Alt+Tab';onActivated:root.activePane.cycleTab(1)}
 Shortcut{sequence:'Alt+Backtab';onActivated:root.activePane.cycleTab(-1)}
 Shortcut{sequence:'Ctrl+Tab';onActivated:root.activePane.cycleTab(1)}
 Shortcut{sequence:'Ctrl+Backtab';onActivated:root.activePane.cycleTab(-1)}
 Shortcut{sequence:'Alt+Return';onActivated:root.openProperties(root.selectedRow(),null)}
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
 Shortcut{sequence:'Ctrl+Shift+C';enabled:root.activePane.activeFocus;onActivated:root.copyPaths(root.selectedRow())}
 Shortcut{sequence:'Ctrl+X';enabled:root.activePane.activeFocus;onActivated:root.copy(true)}
 Shortcut{sequence:'Ctrl+V';enabled:root.activePane.activeFocus;onActivated:root.paste()}
 Shortcut{sequence:'Delete';enabled:root.activePane.activeFocus&&root.activePane.selected.length>0;onActivated:root.ask('trash')}
 Shortcut{sequence:'F2';enabled:root.activePane.selected.length===1;onActivated:root.ask('rename')}
}
