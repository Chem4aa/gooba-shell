import QtQuick
import QtQuick.Layouts
import QtQuick.Controls.Basic
import "../ui"
Rectangle {
 id:pane
 required property var manager
 property string paneId:'left'
 property var tabs:[]
 property int tabIndex:0
 property var rows:[]
 readonly property var visibleRows:manager.isPicker?rows.filter(r=>manager.matchesPickerFilter(r)):rows
 property string pendingSelectUri:''
 property var selected:[]
 property var selectedUris:new Set(selected)
 property string signature:""
 property int cursor:-1
 property string uri:''
 property string parentUri:''
 property string requestId:''
 property string query:''
 property bool loading:false
 property string error:''
 property bool limited:false
 property int skipped:0
 property var freeBytes:null
 property bool active:manager.activePane===pane
 property string displayPath:''
 property real savedScroll:0
 property bool refreshOnly:false
 radius:14;color:Qt.alpha(Store.colors.card,.42);border.width:paneDrop.containsDrag?2:1;border.color:paneDrop.containsDrag?Store.accent:active?Qt.alpha(Store.accent,.55):Store.colors.border
 function tab(){return tabs[tabIndex]}
 function newTab(location){let a=tabs.slice();a.push({uri:location,history:[location],index:0});tabs=a;tabIndex=a.length-1;navigate(location,false);}
 function closeTab(index){if(tabs.length===1)return;let a=tabs.slice();a.splice(index,1);tabs=a;tabIndex=Math.min(tabIndex,a.length-1);navigate(tab().uri,false);}
 function switchTab(index){tabIndex=index;navigate(tab().uri,false);}
 function cycleTab(step){if(tabs.length<2)return;switchTab((tabIndex+step+tabs.length)%tabs.length);}
 function navigate(location,history=true){
  manager.activePane=pane;if(!tabs.length){newTab(location);return;}
  if(!location)return;query='';search.text='';let a=JSON.parse(JSON.stringify(tabs));
  if(history){a[tabIndex].history=a[tabIndex].history.slice(0,a[tabIndex].index+1);a[tabIndex].history.push(location);a[tabIndex].index++;}
  a[tabIndex].uri=location;tabs=a;uri=location;selected=[];cursor=-1;load(false);
 }
 function travel(offset){let a=JSON.parse(JSON.stringify(tabs)),t=a[tabIndex];if(t.index+offset<0||t.index+offset>=t.history.length)return;t.index+=offset;tabs=a;navigate(t.history[t.index],false);}
 function load(refresh){if(!uri)return;refreshOnly=refresh;savedScroll=manager.view==='grid'?grid.contentY:list.contentY;loading=!refresh;error='';requestId=manager.send({op:'list',uri:uri,query:query,hidden:manager.hidden,sort:manager.sortBy,descending:manager.descending,signature:refresh?signature:''});}
 function accept(data){
  loading=false;uri=data.uri;displayPath=data.path;parentUri=data.parent;freeBytes=data.free;limited=data.limited;skipped=data.skipped||0;signature=data.signature||'';
  if(data.unchanged)return;
  let currentUri=cursor>=0&&visibleRows[cursor]?visibleRows[cursor].uri:'';rows=data.entries;if(refreshOnly&&currentUri)cursor=visibleRows.findIndex(r=>r.uri===currentUri);let existing=new Set(visibleRows.map(r=>r.uri));selected=selected.filter(u=>existing.has(u));cursor=Math.min(cursor,visibleRows.length-1);
  if(pendingSelectUri){
   let idx=visibleRows.findIndex(r=>r.uri===pendingSelectUri);
   pendingSelectUri='';
   if(idx>=0){selected=[visibleRows[idx].uri];cursor=idx;manager.showPreview(visibleRows[idx]);Qt.callLater(()=>{if(manager.view==='grid')grid.positionViewAtIndex(idx,GridView.Center);else list.positionViewAtIndex(idx,ListView.Center);});return;}
  }
  let y=refreshOnly?savedScroll:0;Qt.callLater(()=>{grid.contentY=Math.max(0,Math.min(y,grid.contentHeight-grid.height));list.contentY=Math.max(0,Math.min(y,list.contentHeight-list.height));});
 }
 function choose(index,mods){
  if(index<0||index>=visibleRows.length)return;
  manager.activePane=pane;forceActiveFocus();let row=visibleRows[index],u=row.uri;
  if(manager.isPicker&&manager.pickerMode==='open'){selected=[u];}
  else if(mods&Qt.ShiftModifier && cursor>=0){selected=visibleRows.slice(Math.min(index,cursor),Math.max(index,cursor)+1).map(r=>r.uri);}
  else if(mods&Qt.ControlModifier){let a=selected.slice(),i=a.indexOf(u);if(i<0)a.push(u);else a.splice(i,1);selected=a;}
  else selected=[u];cursor=index;manager.showPreview(row);
  if(manager.isPicker&&manager.pickerMode==='save'&&!row.directory)manager.setSaveName(row.name);
 }
 function open(row){
  if(row.directory){navigate(row.uri);return;}
  if(manager.isPicker){
   if(manager.pickerMode==='open'||manager.pickerMode==='open-multiple')manager.confirmPicker([row.uri]);
   else if(manager.pickerMode==='save'){manager.setSaveName(row.name);manager.confirmPicker();}
   return;
  }
  manager.send({op:'open',uri:row.uri});
 }
 function focusLocation(){path.forceActiveFocus();path.selectAll();}
 function focusSearch(){search.forceActiveFocus();search.selectAll();}
 function selectAll(){selected=visibleRows.map(r=>r.uri);}
 Keys.onPressed:event=>{
  if(!visibleRows.length)return;
  let step=manager.view==='grid'?Math.max(1,Math.floor(grid.width/grid.cellWidth)):1;
  let next=cursor;
  if(event.key===Qt.Key_Down)next+=step;else if(event.key===Qt.Key_Up)next-=step;
  else if(event.key===Qt.Key_Right)next++;else if(event.key===Qt.Key_Left)next--;
  else if(event.key===Qt.Key_Return||event.key===Qt.Key_Enter){if(cursor>=0&&cursor<visibleRows.length)open(visibleRows[cursor]);event.accepted=true;return;}
  else return;
  next=Math.max(0,Math.min(visibleRows.length-1,next));choose(next,event.modifiers);if(manager.view==='grid')grid.positionViewAtIndex(next,GridView.Contain);else list.positionViewAtIndex(next,ListView.Contain);event.accepted=true;
 }
 Timer{interval:4000;repeat:true;running:pane.visible && manager.visible && pane.uri!=='' && !pane.loading && pane.query==='' && !manager.busy;onTriggered:pane.load(true)}
 ColumnLayout {
  anchors.fill:parent;anchors.margins:10;spacing:10
  RowLayout {
   Layout.fillWidth:true;spacing:4
   Flickable {Layout.fillWidth:true;implicitHeight:34;contentWidth:tabRow.width;clip:true
    Row{id:tabRow;spacing:4
     Repeater{model:pane.tabs
      Row{required property var modelData;required property int index;spacing:0
       IsleButton{text:decodeURIComponent(modelData.uri.replace(/\/$/,'').split('/').pop())||'/';showText:true;selected:pane.tabIndex===index||tabDrop.containsDrag;implicitWidth:Math.min(160,Math.max(60,implicitContentWidth+20));onClicked:pane.switchTab(index)
        DropArea{id:tabDrop;anchors.fill:parent;onEntered:drag=>{drag.accepted=drag.hasUrls||manager.draggingUris.length>0;};onDropped:drop=>{if(manager.moveDropped(manager.extractDropUris(drop),modelData.uri))drop.accept(Qt.MoveAction);}}
       }
       IsleButton{iconName:'close';iconSize:12;implicitWidth:26;subtle:true;visible:pane.tabs.length>1;hint:'Close tab';onClicked:pane.closeTab(index)}
      }
     }
    }
   }
   IsleButton{subtle:true;iconName:'plus';hint:'New tab · Ctrl+T';onClicked:pane.newTab(pane.uri)}
  }
  RowLayout{Layout.fillWidth:true;spacing:4
   IsleButton{subtle:true;iconName:'back';hint:'Back · Alt+Left';enabled:pane.tabs.length>0&&pane.tab().index>0;onClicked:pane.travel(-1)}
   IsleButton{subtle:true;iconName:'forward';hint:'Forward · Alt+Right';enabled:pane.tabs.length>0&&pane.tab().index<pane.tab().history.length-1;onClicked:pane.travel(1)}
   IsleButton{subtle:true;iconName:'up';hint:'Parent folder · Alt+Up';enabled:pane.parentUri!=='';onClicked:pane.navigate(pane.parentUri)}
   Field{id:path;onActiveFocusChanged:if(activeFocus)manager.activePane=pane;Layout.fillWidth:true;text:pane.displayPath;placeholderText:'Path or mounted location…';onAccepted:pane.navigate(text)}
   IsleButton{subtle:true;iconName:'reboot';hint:'Refresh · F5';onClicked:pane.load(true)}
  }
  Flickable{Layout.fillWidth:true;implicitHeight:26;clip:true;contentWidth:crumbs.width
   Row{id:crumbs;spacing:2
    Repeater{model:pane.uri.startsWith('file:')?pane.uri.substring(7).split('/').filter(s=>s!==''):[]
     IsleButton{required property string modelData;required property int index;readonly property string targetUri:'file:///'+pane.uri.substring(7).split('/').filter(s=>s!=='').slice(0,index+1).join('/');implicitHeight:26;subtle:!crumbDrop.containsDrag;selected:crumbDrop.containsDrag;text:decodeURIComponent(modelData);showText:true;onClicked:pane.navigate(targetUri)
      DropArea{id:crumbDrop;anchors.fill:parent;onEntered:drag=>{drag.accepted=drag.hasUrls||manager.draggingUris.length>0;};onDropped:drop=>{if(manager.moveDropped(manager.extractDropUris(drop),targetUri))drop.accept(Qt.MoveAction);}}
     }
    }
   }
  }
  Field{id:search;onActiveFocusChanged:if(activeFocus)manager.activePane=pane;Layout.fillWidth:true;placeholderText:'Search this folder and subfolders…';onTextEdited:searchDelay.restart();onAccepted:{searchDelay.stop();pane.query=text;pane.load(false);}}
  Timer{id:searchDelay;interval:450;onTriggered:{pane.query=search.text;pane.load(false);}}
  RowLayout{visible:manager.view==='list';Layout.fillWidth:true
   IsleText{text:'Name';Layout.fillWidth:true;color:Store.muted}
   IsleText{text:'Size';Layout.preferredWidth:80;color:Store.muted}
   IsleText{text:'Modified';Layout.preferredWidth:135;color:Store.muted}
  }
  Item {
   id:filesArea
   Layout.fillWidth:true;Layout.fillHeight:true
   DropArea{id:paneDrop;anchors.fill:parent
    onEntered:drag=>{drag.accepted=drag.hasUrls||manager.draggingUris.length>0;}
    onDropped:drop=>{if(manager.moveDropped(manager.extractDropUris(drop),pane.uri))drop.accept(Qt.MoveAction);}
   }
   MouseArea{anchors.fill:parent;acceptedButtons:Qt.LeftButton
    onPressed:{manager.activePane=pane;pane.selected=[];pane.cursor=-1;pane.forceActiveFocus();}
   }
   GridView{id:grid;anchors.fill:parent;clip:true;visible:manager.view==='grid';model:visible?pane.visibleRows:[];cellWidth:118;cellHeight:114;delegate:fileDelegate;ScrollBar.vertical:ScrollBar{}}
   ListView{id:list;anchors.fill:parent;clip:true;visible:manager.view==='list';model:visible?pane.visibleRows:[];spacing:2;delegate:fileDelegate;ScrollBar.vertical:ScrollBar{}}
   IsleText{anchors.centerIn:parent;width:parent.width-30;wrapMode:Text.WordWrap;horizontalAlignment:Text.AlignHCenter;color:Store.muted;visible:pane.loading||!!pane.error||!pane.visibleRows.length;text:pane.loading?'Opening folder…':pane.error|| (pane.query?'No matching files':'This folder is empty')}
   MouseArea {
    anchors.fill:parent;acceptedButtons:Qt.RightButton
    onPressed:event=>{
     let view=manager.view==='grid'?grid:list;
     let pt=mapToItem(view,event.x,event.y);
     let idx=view.indexAt(pt.x+view.contentX,pt.y+view.contentY);
     manager.activePane=pane;pane.forceActiveFocus();
     if(idx>=0&&idx<pane.visibleRows.length){
      let row=pane.visibleRows[idx];
      if(!pane.selectedUris.has(row.uri))pane.choose(idx,event.modifiers);
      manager.showMenu(mapToItem(manager,event.x,event.y),row);
     } else {
      pane.selected=[];pane.cursor=-1;
      manager.showBlankMenu(mapToItem(manager,event.x,event.y));
     }
    }
   }
  }
  IsleText{Layout.fillWidth:true;font.pixelSize:11;color:Store.muted;elide:Text.ElideRight;text:pane.visibleRows.length+' items'+(pane.selected.length?' · '+pane.selected.length+' selected':'')+(pane.freeBytes!==null?' · '+manager.bytes(pane.freeBytes)+' free':'')+(pane.limited?' · Partial results; narrow your search':'')+(pane.skipped?' · '+pane.skipped+' inaccessible folders skipped':'')}
 }
 Component {
  id:fileDelegate
  Rectangle {
   id:entry;required property var modelData;required property int index
   width:manager.view==='grid'?grid.cellWidth-6:list.width;height:manager.view==='grid'?108:44;radius:10
   color:folderDrop.containsDrag?Qt.alpha(Store.accent,.32):pane.selectedUris.has(modelData.uri)?Qt.alpha(Store.accent,.22):mouse.containsMouse?Qt.alpha(Store.accent,.09):'transparent'
   border.width:folderDrop.containsDrag?2:1
   border.color:folderDrop.containsDrag?Store.accent:pane.cursor===index&&pane.active?Qt.alpha(Store.accent,.6):'transparent'
   FileGlyph{x:manager.view==='grid'?(parent.width-width)/2:8;y:manager.view==='grid'?10:7;width:manager.view==='grid'?48:30;height:width;entry:parent.modelData}
   IsleText{x:manager.view==='grid'?5:48;y:manager.view==='grid'?64:0;height:manager.view==='grid'?38:parent.height;width:manager.view==='grid'?parent.width-10:Math.max(60,parent.width-275);text:entry.modelData.name;font.pixelSize:12;horizontalAlignment:manager.view==='grid'?Text.AlignHCenter:Text.AlignLeft;wrapMode:manager.view==='grid'?Text.Wrap:Text.NoWrap;maximumLineCount:2;elide:Text.ElideRight}
   IsleText{visible:manager.view==='list';x:parent.width-225;width:80;height:parent.height;text:entry.modelData.directory?'—':manager.bytes(entry.modelData.size);color:Store.muted;font.pixelSize:11}
   IsleText{visible:manager.view==='list';x:parent.width-135;width:130;height:parent.height;text:new Date(entry.modelData.modified*1000).toLocaleDateString();color:Store.muted;font.pixelSize:11}
   Item {
    id:dragSource;width:1;height:1
    readonly property var uris:pane.selectedUris.has(entry.modelData.uri)&&pane.selected.length?pane.selected:[entry.modelData.uri]
    Drag.active:mouse.drag.active
    Drag.dragType:Drag.Automatic
    Drag.proposedAction:Qt.MoveAction
    Drag.supportedActions:Qt.MoveAction | Qt.CopyAction
    Drag.mimeData:({'text/uri-list':uris.join('\r\n')+'\r\n'})
    Drag.onActiveChanged:if(Drag.active)manager.draggingUris=uris.slice()
    Drag.onDragFinished:{x=0;y=0;manager.draggingUris=[];}
   }
   MouseArea {
    id:mouse;preventStealing:true;drag.target:dragSource;drag.threshold:8;anchors.fill:parent;hoverEnabled:true;acceptedButtons:Qt.LeftButton
    onPressed:event=>{if(!pane.selectedUris.has(entry.modelData.uri) || event.modifiers)pane.choose(entry.index,event.modifiers);else {manager.activePane=pane;pane.forceActiveFocus();}}
    onDoubleClicked:pane.open(entry.modelData)
   }
   DropArea {
    id:folderDrop;anchors.fill:parent;enabled:entry.modelData.directory
    onEntered:drag=>{let uris=manager.extractDropUris(drag);drag.accepted=uris.length>0&&!uris.some(u=>manager.normUri(u)===manager.normUri(entry.modelData.uri));}
    onDropped:drop=>{if(manager.moveDropped(manager.extractDropUris(drop),entry.modelData.uri))drop.accept(Qt.MoveAction);}
   }
   IsleToolTip{visible:mouse.containsMouse;text:entry.modelData.name+'\n'+entry.modelData.mime}
  }
 }
}
