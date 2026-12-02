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
 radius:14;color:Qt.alpha(Store.colors.card,.42);border.color:active?Qt.alpha(Store.accent,.55):Store.colors.border
 function tab(){return tabs[tabIndex]}
 function newTab(location){let a=tabs.slice();a.push({uri:location,history:[location],index:0});tabs=a;tabIndex=a.length-1;navigate(location,false);}
 function closeTab(index){if(tabs.length===1)return;let a=tabs.slice();a.splice(index,1);tabs=a;tabIndex=Math.min(tabIndex,a.length-1);navigate(tab().uri,false);}
 function switchTab(index){tabIndex=index;navigate(tab().uri,false);}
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
  let currentUri=cursor>=0&&rows[cursor]?rows[cursor].uri:'';rows=data.entries;if(refreshOnly&&currentUri)cursor=rows.findIndex(r=>r.uri===currentUri);let existing=new Set(rows.map(r=>r.uri));selected=selected.filter(u=>existing.has(u));cursor=Math.min(cursor,rows.length-1);
  let y=refreshOnly?savedScroll:0;Qt.callLater(()=>{grid.contentY=Math.max(0,Math.min(y,grid.contentHeight-grid.height));list.contentY=Math.max(0,Math.min(y,list.contentHeight-list.height));});
 }
 function choose(index,mods){
  manager.activePane=pane;forceActiveFocus();let u=rows[index].uri;
  if(mods&Qt.ShiftModifier && cursor>=0){selected=rows.slice(Math.min(index,cursor),Math.max(index,cursor)+1).map(r=>r.uri);}
  else if(mods&Qt.ControlModifier){let a=selected.slice(),i=a.indexOf(u);if(i<0)a.push(u);else a.splice(i,1);selected=a;}
  else selected=[u];cursor=index;manager.showPreview(rows[index]);
 }
 function open(row){if(row.directory)navigate(row.uri);else manager.send({op:'open',uri:row.uri});}
 function focusLocation(){path.forceActiveFocus();path.selectAll();}
 function focusSearch(){search.forceActiveFocus();search.selectAll();}
 function selectAll(){selected=rows.map(r=>r.uri);}
 Keys.onPressed:event=>{
  if(!rows.length)return;
  let step=manager.view==='grid'?Math.max(1,Math.floor(grid.width/grid.cellWidth)):1;
  let next=cursor;
  if(event.key===Qt.Key_Down)next+=step;else if(event.key===Qt.Key_Up)next-=step;
  else if(event.key===Qt.Key_Right)next++;else if(event.key===Qt.Key_Left)next--;
  else if(event.key===Qt.Key_Return||event.key===Qt.Key_Enter){if(cursor>=0)open(rows[cursor]);event.accepted=true;return;}
  else return;
  next=Math.max(0,Math.min(rows.length-1,next));choose(next,event.modifiers);if(manager.view==='grid')grid.positionViewAtIndex(next,GridView.Contain);else list.positionViewAtIndex(next,ListView.Contain);event.accepted=true;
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
       IsleButton{text:decodeURIComponent(modelData.uri.replace(/\/$/,'').split('/').pop())||'/';showText:true;selected:pane.tabIndex===index;implicitWidth:Math.min(160,Math.max(60,implicitContentWidth+20));onClicked:pane.switchTab(index)}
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
     IsleButton{required property string modelData;required property int index;implicitHeight:26;subtle:true;text:decodeURIComponent(modelData);showText:true;onClicked:pane.navigate('file:///'+pane.uri.substring(7).split('/').filter(s=>s!=='').slice(0,index+1).join('/'))}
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
   Layout.fillWidth:true;Layout.fillHeight:true
   GridView{id:grid;anchors.fill:parent;clip:true;visible:manager.view==='grid';model:visible?pane.rows:[];cellWidth:118;cellHeight:114;delegate:fileDelegate;ScrollBar.vertical:ScrollBar{}}
   ListView{id:list;anchors.fill:parent;clip:true;visible:manager.view==='list';model:visible?pane.rows:[];spacing:2;delegate:fileDelegate;ScrollBar.vertical:ScrollBar{}}
   IsleText{anchors.centerIn:parent;width:parent.width-30;wrapMode:Text.WordWrap;horizontalAlignment:Text.AlignHCenter;color:Store.muted;visible:pane.loading||!!pane.error||!pane.rows.length;text:pane.loading?'Opening folder…':pane.error|| (pane.query?'No matching files':'This folder is empty')}
   DropArea{anchors.fill:parent
    onEntered:drag=>{drag.accepted=drag.hasUrls;}
    onDropped:drop=>{if(drop.hasUrls){manager.offerTransfer(drop.urls.map(u=>u.toString()),pane.uri);drop.acceptProposedAction();}}
   }
  }
  IsleText{Layout.fillWidth:true;font.pixelSize:11;color:Store.muted;elide:Text.ElideRight;text:pane.rows.length+' items'+(pane.selected.length?' · '+pane.selected.length+' selected':'')+(pane.freeBytes!==null?' · '+manager.bytes(pane.freeBytes)+' free':'')+(pane.limited?' · Partial results; narrow your search':'')+(pane.skipped?' · '+pane.skipped+' inaccessible folders skipped':'')}
 }
 Component {
  id:fileDelegate
  Rectangle {
   id:entry;required property var modelData;required property int index
   width:manager.view==='grid'?grid.cellWidth-6:list.width;height:manager.view==='grid'?108:44;radius:10
   color:pane.selectedUris.has(modelData.uri)?Qt.alpha(Store.accent,.22):mouse.containsMouse?Qt.alpha(Store.accent,.09):'transparent'
   border.color:pane.cursor===index&&pane.active?Qt.alpha(Store.accent,.6):'transparent'
   FileGlyph{x:manager.view==='grid'?(parent.width-width)/2:8;y:manager.view==='grid'?10:7;width:manager.view==='grid'?48:30;height:width;entry:parent.modelData}
   IsleText{x:manager.view==='grid'?5:48;y:manager.view==='grid'?64:0;height:manager.view==='grid'?38:parent.height;width:manager.view==='grid'?parent.width-10:Math.max(60,parent.width-275);text:entry.modelData.name;font.pixelSize:12;horizontalAlignment:manager.view==='grid'?Text.AlignHCenter:Text.AlignLeft;wrapMode:manager.view==='grid'?Text.Wrap:Text.NoWrap;maximumLineCount:2;elide:Text.ElideRight}
   IsleText{visible:manager.view==='list';x:parent.width-225;width:80;height:parent.height;text:entry.modelData.directory?'—':manager.bytes(entry.modelData.size);color:Store.muted;font.pixelSize:11}
   IsleText{visible:manager.view==='list';x:parent.width-135;width:130;height:parent.height;text:new Date(entry.modelData.modified*1000).toLocaleDateString();color:Store.muted;font.pixelSize:11}
   Item {
    id:dragSource;width:1;height:1
    Drag.active:mouse.drag.active
    Drag.dragType:Drag.Automatic
    Drag.supportedActions:Qt.CopyAction | Qt.MoveAction
    Drag.mimeData:({'text/uri-list':pane.selected.join('\r\n')})
    Drag.onDragFinished:{x=0;y=0;}
   }
   MouseArea {
    id:mouse;drag.target:dragSource;anchors.fill:parent;hoverEnabled:true;acceptedButtons:Qt.LeftButton|Qt.RightButton
    onPressed:event=>{if(event.button===Qt.RightButton){if(!pane.selectedUris.has(entry.modelData.uri))pane.choose(entry.index,event.modifiers);manager.activePane=pane;manager.showMenu(mapToItem(manager,event.x,event.y),entry.modelData);}else if(!pane.selectedUris.has(entry.modelData.uri) || event.modifiers)pane.choose(entry.index,event.modifiers);else {manager.activePane=pane;pane.forceActiveFocus();}}
    onDoubleClicked:pane.open(entry.modelData)
   }
   IsleToolTip{visible:mouse.containsMouse;text:entry.modelData.name+'\n'+entry.modelData.mime}
  }
 }
}
