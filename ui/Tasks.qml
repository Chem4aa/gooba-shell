import QtQuick
import QtQuick.Layouts
import QtQuick.Controls.Basic
ColumnLayout {
    id:root
    spacing:10
    property string query:""
    property string order:"CPU"
    property var pending:null
    readonly property var rows:Store.tasks.filter(t=>(t.name+" "+t.pid).toLowerCase().indexOf(query.toLowerCase())>=0).slice().sort((a,b)=>order==="RAM"?b.memory-a.memory:order==="Name"?a.name.localeCompare(b.name):(b.cpu || 0)-(a.cpu || 0))
    property alias processList:list
    function refreshRows(reset) {
        let y=reset?0:list.contentY-list.originY;
        list.model=root.rows;
        list.forceLayout();
        list.contentY=list.originY+Math.max(0,Math.min(y,Math.max(0,list.contentHeight-list.height)));
    }
    Connections{target:Store;function onTasksChanged(){Qt.callLater(()=>root.refreshRows(false))}}
    onQueryChanged:refreshRows(true)
    onOrderChanged:refreshRows(true)
    Component.onCompleted:{refreshRows(true);Store.send({op:"tasks"})}
    Timer{interval:2500;running:Store.expanded && Store.panel==="tasks";repeat:true;onTriggered:Store.send({op:"tasks"})}
    RowLayout{
        Layout.fillWidth:true
        IsleButton{iconName:"cpu";hint:"Usage graphs";onClicked:Store.open("usage")}
        IsleIcon{name:"tasks";color:Store.accent;Layout.preferredWidth:25;Layout.preferredHeight:25}
        Field{Layout.fillWidth:true;placeholderText:"Find a process or PID…";onTextChanged:root.query=text}
        IsleCombo{model:["CPU","RAM","Name"];onActivated:root.order=model[currentIndex];palette.button:Store.colors.card;palette.buttonText:Store.ink;palette.text:Store.ink;palette.base:Store.colors.card}
        IsleButton{iconName:"reboot";hint:"Refresh processes";onClicked:Store.send({op:"tasks"})}
    }
    RowLayout{
        Layout.fillWidth:true
        IsleText{text:root.rows.length+" processes";color:Store.muted;Layout.fillWidth:true}
        IsleText{text:"CPU: 100% = one core";color:Store.muted;font.pixelSize:11}
    }
    RowLayout{
        Layout.fillWidth:true
        IsleText{text:"Process / PID";Layout.fillWidth:true;color:Store.muted}
        IsleText{text:"CPU";Layout.preferredWidth:64;color:Store.muted}
        IsleText{text:"RAM";Layout.preferredWidth:70;color:Store.muted}
        Item{Layout.preferredWidth:38}
    }
    ListView{
        id:list;Layout.fillWidth:true;Layout.fillHeight:true;clip:true;spacing:5;model:[]
        delegate:Tile{
            required property var modelData
            width:list.width;implicitHeight:56
            RowLayout{
                anchors.fill:parent;anchors.margins:8;spacing:8
                IsleButton{iconName:"cpu";hint:"Usage graphs";onClicked:Store.open("usage")}
        IsleIcon{name:"tasks";color:Store.muted;Layout.preferredWidth:20;Layout.preferredHeight:20}
                ColumnLayout{Layout.fillWidth:true;spacing:1
                    IsleText{text:modelData.name;Layout.fillWidth:true;font.bold:true}
                    IsleText{text:"PID "+modelData.pid+" · "+modelData.state;Layout.fillWidth:true;font.pixelSize:10;color:Store.muted}
                }
                IsleText{text:modelData.cpu===null?"—":modelData.cpu+"%";Layout.preferredWidth:64}
                IsleText{text:(modelData.memory/1048576).toFixed(0)+" MiB";Layout.preferredWidth:70}
                IsleButton{iconName:"close";hint:"End process";enabled:modelData.canEnd;Layout.preferredWidth:36;onClicked:root.pending=modelData}
            }
        }
        IsleText{anchors.centerIn:parent;visible:list.count===0;text:"No processes to show";color:Store.muted}
    }
    Tile{
        visible:root.pending!==null;Layout.fillWidth:true;implicitHeight:88
        ColumnLayout{anchors.fill:parent;anchors.margins:10
            IsleText{text:root.pending?"End "+root.pending.name+" (PID "+root.pending.pid+")? Unsaved work may be lost.":"";Layout.fillWidth:true;wrapMode:Text.WordWrap}
            RowLayout{
                IsleButton{text:"End process";iconName:"close";showText:true;onClicked:{Store.send({op:"task-end",pid:root.pending.pid,start:root.pending.start,confirmed:true});root.pending=null}}
                IsleButton{text:"Cancel";subtle:true;onClicked:root.pending=null}
            }
        }
    }
}
