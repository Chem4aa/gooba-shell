import QtQuick
import QtQuick.Layouts
import QtQuick.Controls.Basic
Item {
    id:root
    property string monitorName:""
    property bool expanded:Store.expanded
    property Component trayComponent:null
    property bool hoverReveal:false
    property real morph:expanded?1:0
    Behavior on morph{NumberAnimation{duration:Store.motion?Math.round(Store.motion*1.6):0;easing.type:Easing.InOutCubic}}
    function smooth(value){let t=Math.max(0,Math.min(1,value));return t*t*(3-2*t);}
    readonly property real pinch:smooth(morph/.24)
    readonly property real bloom:smooth((morph-.24)/.76)
    readonly property real travel:smooth(morph)
    readonly property real dropSize:cfg.thickness*1.2
    readonly property real dropOffset:Math.min(cfg.thickness+18,(vertical?width:height)*.15)
    readonly property var cfg:Store.config.island
    readonly property bool vertical:cfg.edge==="left" || cfg.edge==="right"
    readonly property bool fullscreen:Store.state.fullscreenMonitors.indexOf(monitorName)>=0
    readonly property bool hideBar:!root.expanded && ((cfg.hideFullscreen && fullscreen) || (cfg.autoHide && !hoverReveal))
    readonly property real barLength:Store.config.bar.widthMode==="content"?bar.naturalLength+(root.vertical?12:16):cfg.width
    property alias surface:surface
    onExpandedChanged:if(expanded)surface.forceActiveFocus()
    function along(available,size) {
        return Math.max(0,Math.min(available-size,(cfg.align==="start"?cfg.margin:cfg.align==="end"?available-size-cfg.margin:(available-size)/2)+cfg.offset));
    }
    MouseArea {anchors.fill:parent;visible:root.expanded;onClicked:Store.close()}
    Rectangle {
        id:surface
        readonly property real closedWidth:root.vertical?cfg.thickness:Math.min(root.width-16,root.barLength)
        readonly property real closedHeight:root.vertical?Math.min(root.height-16,root.barLength):cfg.thickness
        readonly property real openWidth:Math.max(1,Math.min(root.width-2*(cfg.notch?0:cfg.margin)-8-(root.vertical?root.dropOffset:0),cfg.dashboardWidth))
        readonly property real openHeight:Math.max(1,Math.min(root.height-2*(cfg.notch?0:cfg.margin)-8-(root.vertical?0:root.dropOffset),cfg.dashboardHeight))
        width:(closedWidth+(root.dropSize-closedWidth)*root.pinch)*(1-root.bloom)+openWidth*root.bloom
        height:(closedHeight+(root.dropSize-closedHeight)*root.pinch)*(1-root.bloom)+openHeight*root.bloom
        readonly property real inward:(cfg.notch?0:cfg.margin)+root.dropOffset*root.travel
        x:root.vertical?(cfg.edge==="left"?inward:root.width-width-inward):root.along(root.width,width)
        y:!root.vertical?(cfg.edge==="top"?inward:root.height-height-inward):root.along(root.height,height)
        opacity:root.hideBar?0:1
        radius:Store.config.appearance.radius+(root.dropSize/2-Store.config.appearance.radius)*root.pinch*(1-root.bloom)
        color:Qt.alpha(Store.colors.background,Store.config.appearance.opacity)
        border.width:Store.config.appearance.border?1:0;border.color:Store.colors.border
        clip:true
        Behavior on opacity {NumberAnimation{duration:Store.motion}}
        MouseArea{anchors.fill:parent;hoverEnabled:true;onEntered:{root.hoverReveal=true;hideTimer.stop()}onExited:hideTimer.restart();onClicked:surface.forceActiveFocus()}
        focus:root.expanded
        Keys.priority:Keys.BeforeItem
        Keys.onPressed:event=>{
            if(event.key===Qt.Key_Escape){Store.back();event.accepted=true;return;}
            if(Store.panel==="search" && event.key===Qt.Key_Backspace){Store.search(Store.query.slice(0,-1));event.accepted=true;return;}
            if((Store.panel==="home" || Store.panel==="search") && !Store.editWidgets && event.text.length>0 && !(event.modifiers&(Qt.ControlModifier|Qt.AltModifier|Qt.MetaModifier))){Store.search((Store.panel==="search"?Store.query:"")+event.text);event.accepted=true;}
        }
        Connections{target:Store;function onExpandedChanged(){if(root.expanded)surface.forceActiveFocus()}function onPanelChanged(){if(root.expanded && Store.panel==="home")surface.forceActiveFocus()}}
        Bar {
            id:bar
            visible:root.morph<.24;opacity:1-root.pinch;enabled:!root.expanded
            anchors.fill:parent;anchors.margins:root.vertical?6:8
            vertical:root.vertical;monitorName:root.monitorName;trayComponent:root.trayComponent
        }
        ColumnLayout {
            width:Math.max(0,surface.openWidth-40);height:Math.max(0,surface.openHeight-40)
            anchors.centerIn:parent;spacing:12
            visible:root.morph>.4;opacity:root.smooth((root.morph-.4)/.6);scale:.96+.04*root.bloom;enabled:root.expanded
            RowLayout {
                Layout.fillWidth:true
                IsleText{text:Store.panel==="home"?"Home":Store.panel==="tasks"?"Task manager":Store.pretty(Store.panel);font.pixelSize:24;font.bold:true;Layout.fillWidth:true;Layout.minimumWidth:0;elide:Text.ElideRight}
                IsleButton{visible:Store.panel==="home";text:Store.editWidgets?"Done":"Edit widgets";selected:Store.editWidgets;onClicked:Store.editWidgets=!Store.editWidgets}
                IsleButton{iconName:"volume";iconSize:19;hint:"Audio mixer";subtle:true;onClicked:Store.open("sound")}
                IsleButton{iconName:"windows";iconSize:19;hint:"Special workspaces";subtle:true;onClicked:Store.open("specials")}
                IsleButton{iconName:"record";iconSize:19;hint:"Game bar · Super+G";selected:Store.recording.active;subtle:true;onClicked:Store.open("gamebar")}
                    IsleButton{iconName:"weather";hint:"Weather";onClicked:Store.open("weather")}
                IsleButton{iconName:"search";iconSize:19;hint:"Search";subtle:true;onClicked:Store.search("")}
                IsleButton{iconName:"settings";text:"Settings";showText:surface.openWidth>=760;iconSize:19;hint:"Settings";subtle:true;onClicked:Store.open("settings")}
                IsleButton{iconName:"close";iconSize:18;hint:"Collapse island";subtle:true;onClicked:Store.close()}
            }
            Tile {
                visible:Store.placementPending;Layout.fillWidth:true;implicitHeight:44
                RowLayout{anchors.fill:parent;anchors.margins:5;IsleText{text:"Keep this position? Reverts in 20s.";Layout.fillWidth:true}IsleButton{text:"Keep";onClicked:Store.send({op:"placement-keep"})}IsleButton{text:"Revert";onClicked:Store.send({op:"placement-revert"})}}
            }
            RowLayout {
                Layout.fillWidth:true;Layout.fillHeight:true;spacing:16
                Loader {
                    id:page;Layout.fillWidth:true;Layout.fillHeight:true;Layout.preferredWidth:680;Layout.minimumWidth:0;active:root.expanded || root.morph>.24
                    source:Store.panel==="usage"?"Usage.qml":Store.panel==="weather"?"Weather.qml":Store.panel==="gamebar"?"GameBar.qml":Store.panel==="specials"?"SpecialWorkspaces.qml":Store.panel==="home"?"Home.qml":Store.panel==="tasks"?"Tasks.qml":Store.panel==="search"?"Search.qml":Store.panel==="wallpaper"?"Wallpapers.qml":Store.panel==="notifications"?"Notifications.qml":Store.panel==="calendar"?"Calendar.qml":Store.panel==="session"?"Session.qml":Store.panel==="sound"?"Sound.qml":"Devices.qml"
                    opacity:status===Loader.Ready?1:0
                    scale:status===Loader.Ready?1:.985
                    Behavior on opacity {NumberAnimation{duration:Store.motion?Math.min(260,Store.motion):0;easing.type:Easing.OutCubic}}
                    Behavior on scale {NumberAnimation{duration:Store.motion?Math.min(260,Store.motion):0;easing.type:Easing.OutCubic}}
                }
                Rectangle{Layout.fillHeight:true;width:1;color:Store.colors.border}
                ColumnLayout {
                    Layout.preferredWidth:40;Layout.minimumWidth:40;Layout.maximumWidth:40;Layout.fillWidth:false;Layout.fillHeight:true;spacing:7
                    Repeater{
                        model:Store.config.dashboard.rail
                        delegate:IsleButton {
                            required property string modelData
                            Layout.fillWidth:true;implicitHeight:44;selected:Store.panel===modelData;subtle:true;iconSize:23
                            iconName:({home:"home",tasks:"tasks",wallpaper:"wallpaper",settings:"settings",notifications:"notifications",session:"session"})[modelData]
                            hint:Store.pretty(modelData);onClicked:Store.open(modelData)
                        }
                    }
                    Item{Layout.fillHeight:true}
                }
            }
            IsleText{visible:Store.message!=="";text:Store.message;color:Store.accent;Layout.fillWidth:true;wrapMode:Text.WordWrap;maximumLineCount:3}
            IsleText{visible:!Store.connected;text:"Connecting to desktop services…";color:Store.muted}
        }
    }
    Timer{id:hideTimer;interval:900;onTriggered:root.hoverReveal=false}
    MouseArea {
        id:reveal
        visible:cfg.autoHide && !root.expanded && !(cfg.hideFullscreen && root.fullscreen)
        x:cfg.edge==="right"?root.width-6:root.vertical?0:surface.x
        y:cfg.edge==="bottom"?root.height-6:root.vertical?surface.y:0
        width:root.vertical?6:surface.width;height:root.vertical?surface.height:6
        hoverEnabled:true;onEntered:root.hoverReveal=true;onExited:hideTimer.restart();onClicked:Store.open("home",root.monitorName)
    }
}
