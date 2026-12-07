import QtQuick
import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland
import Quickshell.Services.SystemTray
PanelWindow {
        id:window
        required property var modelData
        screen:modelData
        readonly property bool localExpanded:Store.expanded && Store.dashboardMonitor===modelData.name
        readonly property bool barEnabled:Store.config.island.monitorMode==="all" || modelData.name===(Store.screenNames.indexOf(Store.config.island.monitor)>=0?Store.config.island.monitor:Store.screenNames[0])
        visible:barEnabled || localExpanded
        anchors{left:true;right:true;top:true;bottom:true}
        color:"transparent"
        exclusionMode:ExclusionMode.Ignore
        WlrLayershell.layer:WlrLayer.Overlay
        WlrLayershell.namespace:"obsidian-isle"
        // The focus grab requests keyboard focus and handles outside-click dismissal.
        // A second exclusive layer focus request can cancel that grab on opening.
        WlrLayershell.keyboardFocus:WlrKeyboardFocus.OnDemand
        mask:Region {
            x:island.hideBar?0:island.surface.x
            y:island.hideBar?0:island.surface.y
            width:island.hideBar?0:island.surface.width
            height:island.hideBar?0:island.surface.height
            Region {
                x:island.anchorBar.visible?island.anchorBar.x:0
                y:island.anchorBar.visible?island.anchorBar.y:0
                width:island.anchorBar.visible?island.anchorBar.width:0
                height:island.anchorBar.visible?island.anchorBar.height:0
            }
            Region {
                x:island.mediaBubble.visible?island.mediaBubble.x:0
                y:island.mediaBubble.visible?island.mediaBubble.y:0
                width:island.mediaBubble.visible?island.mediaBubble.width:0
                height:island.mediaBubble.visible?island.mediaBubble.height:0
            }
            Region {
                x:Store.config.island.edge==="right"?window.width-6:island.vertical?0:island.surface.x
                y:Store.config.island.edge==="bottom"?window.height-6:island.vertical?island.surface.y:0
                width:Store.config.island.autoHide && !(Store.config.island.hideFullscreen && island.fullscreen)?(island.vertical?6:island.surface.width):0
                height:Store.config.island.autoHide && !(Store.config.island.hideFullscreen && island.fullscreen)?(island.vertical?island.surface.height:6):0
            }
        }
        Island {id:island;anchors.fill:parent;expanded:window.localExpanded;monitorName:window.screen?window.screen.name:"";trayComponent:tray}
        HyprlandFocusGrab {
            active:window.localExpanded
            windows:[window]
            onCleared:if(window.localExpanded)Store.close()
        }
        PanelWindow {
            screen:window.screen
            visible:window.barEnabled && Store.config.island.spaceMode==="reserve" && !Store.config.island.autoHide && !(Store.config.island.hideFullscreen && island.fullscreen)
            anchors {
                top:Store.config.island.edge!=="bottom"
                bottom:Store.config.island.edge!=="top"
                left:Store.config.island.edge!=="right"
                right:Store.config.island.edge!=="left"
            }
            implicitWidth:1;implicitHeight:1
            exclusiveZone:Store.config.island.thickness+(Store.config.island.notch?0:Store.config.island.margin)
            color:"transparent";mask:Region{}
            WlrLayershell.layer:WlrLayer.Top
            WlrLayershell.namespace:"obsidian-bar-space"
            WlrLayershell.keyboardFocus:WlrKeyboardFocus.None
        }
        Component {
            id:tray
            Row {
                spacing:3
                Repeater {
                    model:SystemTray.items
                    delegate:Item {
                        required property var modelData
                        width:28;height:30
                        Image{anchors.centerIn:parent;width:22;height:22;source:modelData.icon}
                        IsleToolTip{visible:trayMouse.containsMouse;text:modelData.tooltipTitle || modelData.title || modelData.id}
                        MouseArea {
                            id:trayMouse;hoverEnabled:true
                            anchors.fill:parent;acceptedButtons:Qt.LeftButton|Qt.RightButton|Qt.MiddleButton
                            onClicked:mouse=>{
                                if(mouse.button!==Qt.MiddleButton && modelData.hasMenu){let p=mapToItem(window.contentItem,0,height);modelData.display(window,p.x,p.y)}
                                else if(mouse.button===Qt.MiddleButton)modelData.secondaryActivate();else modelData.activate();
                            }
                            onWheel:event=>modelData.scroll(event.angleDelta.y,false)
                        }
                    }
                }
            }
        }
    }
