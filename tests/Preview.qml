import QtQuick
import QtQuick.Window
import "../ui"
Window {
    id:window
    width:1440;height:900;visible:true;color:"#100f18"
    property alias island:content
    readonly property string activePanel:Store.panel
    readonly property string searchText:Store.query
    readonly property bool isOpen:Store.expanded
    function showPanel(name){Store.open(name)}
    function setEdge(edge){let c=JSON.parse(JSON.stringify(Store.config));c.island.edge=edge;Store.config=c}
    function showBar(){Store.close()}
    function section(name){Store.section=name;Store.open("settings")}
    function small(){width=800;height=600}
    Component.onCompleted:{
        Store.connected=true;
        Store.transport=function(m){
            if(m.op==="set"){let c=JSON.parse(JSON.stringify(Store.config));let parts=m.key.split('.');let obj=c;for(let i=0;i<parts.length-1;i++)obj=obj[parts[i]];obj[parts[parts.length-1]]=m.value;Store.config=c;}
        };
        Store.state=Object.assign({},Store.state,{user:"Emilio",hostname:"arch",volume:.48,cpu:7,memory:32,wifi:true,bluetooth:false,audioAvailable:true,networkAvailable:true,bluetoothAvailable:true,media:{title:"Midnight Drift",artist:"Fleurie",art:"",status:"Playing"},monitors:[{name:"DP-1",activeWorkspace:{id:1}}]});
        Store.open("home");
    }
    Rectangle{anchors.fill:parent;gradient:Gradient{GradientStop{position:0;color:"#221a35"}GradientStop{position:1;color:"#0d1119"}}}
    Text{anchors.bottom:parent.bottom;anchors.left:parent.left;anchors.margins:20;text:"GOOBA SHELL  /  UI TEST FIXTURE — SAMPLE DATA";color:"#70677f";font.pixelSize:11}
    Island{id:content;anchors.fill:parent;monitorName:"DP-1"}
}
