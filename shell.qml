//@ pragma UseQApplication
import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Services.SystemTray
import Quickshell.Services.Notifications
import "ui"
ShellRoot {
    id:root
    property var captureData:null
    FrozenCapture{capture:root.captureData;onExpired:root.captureData=null}
    IpcHandler {
        target:"capture"
        function show(payload:string):void {root.captureData=JSON.parse(payload)}
        function hide():void {root.captureData=null}
    }
    Variants {model:Quickshell.screens; GameOverlay{}}
    property bool restarting:false
    property int backendRetries:0
    Timer{id:retryBackend;interval:1500;onTriggered:bridge.running=true}
    Binding{target:Store;property:"screenNames";value:Quickshell.screens.map(s=>s.name)}
    Component.onCompleted:Store.transport=function(msg){bridge.write(JSON.stringify(msg)+"\n")}
    Process {
        id:bridge
        command:["python3",decodeURIComponent(Qt.resolvedUrl("backend/service.py").toString().replace("file://",""))]
        running:true;stdinEnabled:true
        stdout:SplitParser{onRead:data=>{try{let msg=JSON.parse(data);if(msg.shellRestart){root.restarting=true;retryBackend.stop();}Store.receive(msg)}catch(e){console.warn("Backend response:",e)}}}
        stderr:SplitParser{onRead:data=>console.warn(data)}
        onExited:{if(root.restarting){Quickshell.reload(true);return;}Store.restarting=false;Store.connected=false;Store.message="Desktop service stopped. Restart gooba shell; inspect logs.";if(root.backendRetries++<3)retryBackend.restart()}
    }
    NotificationServer {
        actionsSupported:true;bodySupported:true;imageSupported:true;bodyMarkupSupported:false;persistenceSupported:true;keepOnReload:false
        onNotification:notification=>{
            notification.tracked=true;
            const id=notification.id;
            notification.closed.connect(function(){Store.notificationClosed(id)});
            const sup=notification.hints["suppress-sound"];
            const suppressSound=sup===true || sup===1 || sup==="true";
            const soundFile=typeof notification.hints["sound-file"]==="string"?notification.hints["sound-file"]:"";
            Store.notify({id:id,summary:notification.summary,body:notification.body,app:notification.appName,
                icon:notification.appIcon,image:notification.image,live:notification,screenshot:notification.hints["x-obsidian-screenshot"] || "",
                soundFile:soundFile,silent:notification.lastGeneration || suppressSound});
        }
    }
    Variants {
        model:Quickshell.screens
        PanelWindow {
            id:wallpaper
            required property var modelData
            screen:modelData
            readonly property bool fallbackVisible:!Store.state.players[wallpaper.modelData.name] || !Store.state.players[wallpaper.modelData.name].ready
            visible:fallbackVisible
            anchors {left:true;right:true;top:true;bottom:true}
            exclusionMode:ExclusionMode.Ignore
            color:"transparent"
            WlrLayershell.layer:WlrLayer.Background
            WlrLayershell.namespace:"obsidian-wallpaper"
            WlrLayershell.keyboardFocus:WlrKeyboardFocus.None
            mask:Region{}
            Image {
                anchors.fill:parent
                source:Store.state.posters[wallpaper.modelData.name]?"file://"+Store.state.posters[wallpaper.modelData.name]:""
                visible:wallpaper.fallbackVisible
                fillMode:Store.config.wallpaper.fit==="fit"?Image.PreserveAspectFit:Store.config.wallpaper.fit==="stretch"?Image.Stretch:Image.PreserveAspectCrop
                asynchronous:true
            }
        }
    }
    Variants {
        model:Quickshell.screens
        IsleWindow {}
    }
    Variants{model:Quickshell.screens;Dock{}}
    Variants {
        model:Quickshell.screens
        PanelWindow {
            id:notificationWindow
            required property var modelData
            screen:modelData
            readonly property bool targetScreen:(Store.bannerMonitor!=="" && modelData.name===Store.bannerMonitor) || (Store.screenNames.indexOf(Store.bannerMonitor)<0 && modelData===Quickshell.screens[0])
            visible:targetScreen && popup.active
            anchors{left:true;right:true;top:true;bottom:true}
            color:"transparent";exclusionMode:ExclusionMode.Ignore
            WlrLayershell.layer:WlrLayer.Overlay
            WlrLayershell.namespace:"obsidian-notifications"
            WlrLayershell.keyboardFocus:WlrKeyboardFocus.None
            mask:Region{x:popup.card.x;y:popup.card.y;width:popup.active?popup.card.width:0;height:popup.active?popup.card.height:0}
            NotificationPopup{id:popup;anchors.fill:parent;activeTarget:notificationWindow.targetScreen}
        }
    }
    FloatingWindow {
        visible:Store.noteOpen
        title:"gooba shell · Notepad"
        implicitWidth:900;implicitHeight:660;minimumSize:Qt.size(620,420)
        color:Store.slimeTheme?"transparent":Store.colors.background
        onVisibleChanged:if(!visible)Store.noteOpen=false
        Rectangle {
            anchors.fill:parent
            color:Qt.alpha(Store.colors.background,Store.slimeTheme?Store.surfaceAlpha:1)
            radius:Store.slimeTheme?24:20
            border.width:1
            border.color:(Store.slimeTheme && Store.glassEffect)?Qt.alpha(Store.accent,0.58):Store.colors.border
            Rectangle {
                visible:Store.slimeTheme && Store.glassEffect
                anchors.fill:parent;anchors.margins:1;radius:23
                gradient:Gradient {
                    GradientStop{position:0.0;color:Qt.alpha(Store.accent,0.09)}
                    GradientStop{position:0.25;color:"transparent"}
                }
            }
            Notepad{anchors.fill:parent;anchors.margins:20}
        }
    }
    FloatingWindow {
        visible:Store.wallpaperOpen || wallpaperSurface.progress>0
        title:"gooba shell · Wallpapers"
        implicitWidth:1080;implicitHeight:740;minimumSize:Qt.size(760,520)
        color:"transparent"
        onVisibleChanged:if(!visible)Store.wallpaperOpen=false
        LiquidPanel{id:wallpaperSurface;anchors.fill:parent;anchors.margins:12;opened:Store.wallpaperOpen;sourceY:30
            color:Qt.alpha(Store.colors.background,.98)
            Wallpapers{anchors.fill:parent;anchors.margins:22}
        }
    }
    FloatingWindow {
        visible:Store.annotation!==null
        title:"gooba shell · Annotate screenshot"
        implicitWidth:1100;implicitHeight:780;minimumSize:Qt.size(700,500)
        color:"transparent"
        onVisibleChanged:if(!visible)Store.annotation=null
        Rectangle{anchors.fill:parent;color:Store.colors.background;radius:20;border.width:1;border.color:Store.colors.border
            Loader{anchors.fill:parent;anchors.margins:18;active:Store.annotation!==null;source:"ui/AnnotationEditor.qml"}
        }
    }
    FloatingWindow {
        id:settingsWindow
        ShortcutInhibitor{window:settingsWindow;enabled:Store.recordingShortcut && settingsWindow.visible}
        visible:Store.settingsOpen
        title:"gooba shell · Settings"
        implicitWidth:1080;implicitHeight:760
        minimumSize:Qt.size(760,560)
        color:"transparent"
        onVisibleChanged:if(!visible)Store.closeSettings()
        Rectangle { anchors.fill:parent;color:Qt.alpha(Store.colors.background,Store.surfaceAlpha);radius:Store.slimeTheme?24:20;border.width:1;border.color:(Store.slimeTheme && Store.glassEffect)?Qt.alpha(Store.accent,0.55):Store.colors.border;clip:true
            Settings { anchors.fill:parent }
        }
    }
}
