import QtQuick
import QtQuick.Layouts
import QtQuick.Controls.Basic
Item {
    id:root
    property bool vertical:false
    property bool active:true
    property Component trayComponent:null
    property string monitorName:""
    signal mediaHoverChanged(bool hovered)
    readonly property var displayModules:Store.recording.active?["recording"].concat(Store.config.bar.modules):Store.config.bar.modules
    readonly property real naturalLength:Math.max(36,vertical?modules.implicitHeight:modules.implicitWidth)
    Flickable {
        anchors.fill:parent;clip:true
        contentWidth:root.vertical?width:Math.max(width,modules.implicitWidth)
        contentHeight:root.vertical?Math.max(height,modules.implicitHeight):height
        flickableDirection:root.vertical?Flickable.VerticalFlick:Flickable.HorizontalFlick
        boundsBehavior:Flickable.StopAtBounds
        Grid {
            id:modules
            columns:root.vertical?1:Math.max(1,root.displayModules.length)
            x:root.vertical?0:Math.max(0,(parent.width-implicitWidth)/2)
            y:root.vertical?Math.max(0,(parent.height-implicitHeight)/2):0
            spacing:4
            Repeater {
                model:root.displayModules
                delegate:Loader {
                    id:module
                    required property string modelData
                    width:root.vertical?root.width:(item?item.implicitWidth:0)
                    height:root.vertical?(item?item.implicitHeight:0):root.height
                    sourceComponent:modelData==="media"?mediaModule:modelData==="workspaces"?(Store.slimeTheme && !root.vertical ? slimeWorkspaces : workspaces):modelData==="tray"?root.trayComponent:button
                    property string name:modelData
                }
            }
        }
    }
    Component { id:mediaModule; MediaBar{vertical:root.vertical;monitorName:root.monitorName;active:root.active;onMediaHoverChanged:h=>root.mediaHoverChanged(h)} }
    Component { id:slimeWorkspaces; SlimeWorkspaces{monitorName:root.monitorName} }
    Component {
        id:workspaces
        Grid {
            columns:root.vertical?1:Store.config.bar.workspaceCount
            spacing:2
            Repeater {
                model:Store.config.bar.workspaceCount
                delegate:IsleButton {
                    required property int index
                    text:String(index+1);implicitWidth:26;implicitHeight:root.vertical?30:root.height
                    subtle:true
                    selected:Store.state.monitors.some(m=>m.name===root.monitorName && m.activeWorkspace && m.activeWorkspace.id===index+1)
                    onClicked:Store.send({op:"workspace",value:index+1,monitor:root.monitorName})
                }
            }
        }
    }
    Component {
        id:button
        IsleButton {
            property string name:parent?parent.name:""
            subtle:true
            implicitHeight:root.vertical?36:root.height
            padding:root.vertical?2:7
            implicitWidth:root.vertical?root.width:Math.max(36,Math.min(name==="media"?200:120,contentItem.implicitWidth+18))
            hint:Store.pretty(name)
            iconName:name==="launcher"?Store.brandIconName:(({recording:"record",media:"media",network:"network",volume:"volume",battery:"battery",settings:"settings",session:"session"})[name] || "")
            iconSource:name==="launcher"?Store.brandIconSource:""
            iconSize:22
            selected:name==="recording"
            showText:name==="recording" || name==="clock" || (!root.vertical && (["battery","volume"].indexOf(name)>=0 || (name==="media" && Store.config.bar.showMediaTitle)))
            accentIcon:name==="launcher" || name==="settings" || name==="session"
            text:name==="recording"?"REC":name==="launcher"?"◈":name==="clock"?Qt.formatTime(Store.now,Store.config.bar.clock24?"HH:mm":"h:mm AP"):
                name==="media"?(root.vertical||!Store.config.bar.showMediaTitle?"♫":Store.state.media.title):
                name==="network"?(root.vertical?"⌁":Store.state.wifi?"Wi-Fi":"Net"):
                name==="volume"?(root.vertical?"♪":Store.state.muted?"Muted":Math.round(Store.state.volume*100)+"%"):
                name==="battery"?(Store.state.battery<0?"AC":Store.state.battery+"%"):"⚙"
            onClicked:{if(name==="recording")Store.open("gamebar",root.monitorName);else if(name==="launcher")Store.toggle(root.monitorName);else Store.open((name==="settings" || name==="session")?name:name==="clock"?"calendar":name==="media"?"home":name==="volume"?"sound":"devices",root.monitorName)}
        }
    }
}
