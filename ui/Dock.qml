import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
PanelWindow {
    id:root
    required property var modelData
    screen:modelData
    readonly property string target:Store.screenNames.indexOf(Store.config.dock.monitor)>=0?Store.config.dock.monitor:Store.screenNames[0] || ""
    // Keep the layer surface mapped while panels change; only its content/input hides.
    visible:Store.config.dock.enabled && modelData.name===target
    readonly property bool suppressed:Store.expanded || Store.gameOpen || (Store.state.fullscreenMonitors || []).includes(modelData.name)
    onSuppressedChanged:if(suppressed){revealed=false;hideTimer.stop()}
    property bool revealed:false
    readonly property bool shown:!suppressed && (!Store.config.dock.autoHide || revealed)
    Timer{id:hideTimer;interval:Store.config.dock.hideDelay;onTriggered:root.revealed=false}
    mask:Region{x:0;y:root.shown?0:root.height-3;width:root.suppressed?0:root.width;height:root.suppressed?0:root.shown?root.height:3}
    HoverHandler{enabled:!root.suppressed;onHoveredChanged:if(hovered && !root.suppressed){root.revealed=true;hideTimer.stop()}else hideTimer.restart()}
    anchors.bottom:true
    readonly property real bottomGap:Store.config.dock.margin+(Store.config.island.edge==="bottom"?Store.config.island.thickness+Store.config.island.margin:0)
    implicitWidth:Math.min(modelData.width-32,buttons.implicitWidth+Store.config.dock.padding*2)
    implicitHeight:Store.config.dock.iconSize+4+Store.config.dock.padding*2+bottomGap
    color:"transparent"
    exclusionMode:ExclusionMode.Ignore
    WlrLayershell.layer:WlrLayer.Top
    WlrLayershell.namespace:"gooba-dock"
    WlrLayershell.keyboardFocus:WlrKeyboardFocus.None
    function app(id){return Store.applications.find(a=>a.id===id || a.id.endsWith("/"+id))}
    function pin(id){let role=["browser","fileExplorer","terminal","notepad"].includes(id);let a=app(role?Store.config.applications[id]:id);return {kind:role?"role":"app",id:id,title:a?a.title:Store.pretty(id),icon:a?a.icon:"application-x-executable"}}
    function icon(value){return value.startsWith("/")?"file://"+value:Store.themedIcon(value)}
    Component.onCompleted:Store.send({op:"applications"})
    Rectangle {
        visible:!root.suppressed
        width:parent.width;height:parent.height-root.bottomGap;y:root.shown?0:root.height;
        Behavior on y{NumberAnimation{duration:Store.motion;easing.type:Easing.OutCubic}}
        radius:Store.config.appearance.radius;color:Qt.alpha(Store.colors.background,.95);border.width:1;border.color:Store.colors.border
        Flickable {
            anchors.fill:parent;anchors.margins:Store.config.dock.padding;contentWidth:buttons.implicitWidth;contentHeight:height;clip:true;flickableDirection:Flickable.HorizontalFlick
            Row {
                id:buttons;spacing:Store.config.dock.spacing
                Repeater {
                    model:Store.config.dock.pins.map(id=>root.pin(id))
                    delegate:IsleButton {
                        required property var modelData
                        implicitWidth:Store.config.dock.iconSize+6;implicitHeight:Store.config.dock.iconSize+4
                        iconSize:Store.config.dock.iconSize-6;iconName:"modules";iconSource:root.icon(modelData.icon);hint:modelData.title
                        subtle:true;onClicked:if(modelData.kind==="role")Store.send({op:"launch-role",value:modelData.id});else Store.activate(modelData)
                    }
                }
                Rectangle{width:1;height:Store.config.dock.iconSize-8;anchors.verticalCenter:parent.verticalCenter;color:Store.colors.border;visible:Store.config.dock.showRunning && (Store.state.windows || []).length>0}
                Repeater {
                    model:Store.config.dock.showRunning?(Store.state.windows || []):[]
                    delegate:IsleButton {
                        required property var modelData
                        readonly property var application:Store.applications.find(a=>a.id.toLowerCase().endsWith("/"+modelData.class.toLowerCase()+".desktop") || a.title.toLowerCase()===modelData.class.toLowerCase())
                        implicitWidth:Store.config.dock.iconSize+6;implicitHeight:Store.config.dock.iconSize+4
                        iconSize:Store.config.dock.iconSize-6;iconName:"windows";iconSource:root.icon(application?application.icon:modelData.class);hint:modelData.title
                        subtle:true;onClicked:Store.activate({kind:"window",id:modelData.address})
                        Rectangle{width:5;height:3;radius:1.5;color:Store.accent;anchors.bottom:parent.bottom;anchors.horizontalCenter:parent.horizontalCenter}
                    }
                }
            }
        }
    }
}
