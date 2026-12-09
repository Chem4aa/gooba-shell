import QtQuick
import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland
import Quickshell.Services.SystemTray

PanelWindow {
    id: window
    required property var modelData
    screen: modelData
    readonly property bool localExpanded: Store.expanded && Store.dashboardMonitor === modelData.name
    readonly property bool barEnabled: Store.config.island.monitorMode === "all" || modelData.name === (Store.screenNames.indexOf(Store.config.island.monitor) >= 0 ? Store.config.island.monitor : Store.screenNames[0])
    visible: barEnabled || localExpanded
    anchors { left: true; right: true; top: true; bottom: true }
    color: "transparent"
    exclusionMode: ExclusionMode.Ignore
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "obsidian-isle"
    // The focus grab requests keyboard focus and handles outside-click dismissal.
    // A second exclusive layer focus request can cancel that grab on opening.
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.OnDemand

    // Reactive SystemTray slicing (default max 3 visible icons + Windows-style overflow arrow)
    readonly property var allTrayItems: (SystemTray.items && SystemTray.items.values) ? SystemTray.items.values : []
    readonly property int maxTrayIcons: (Store.config.bar && Store.config.bar.maxTrayIcons !== undefined) ? Store.config.bar.maxTrayIcons : 3
    readonly property bool hasTrayOverflow: maxTrayIcons > 0 && allTrayItems.length > maxTrayIcons
    readonly property var visibleTrayItems: hasTrayOverflow ? allTrayItems.slice(0, maxTrayIcons) : allTrayItems
    readonly property var overflowTrayItems: hasTrayOverflow ? allTrayItems.slice(maxTrayIcons) : []

    mask: Region {
        x: (island.trayOverflowOpen && !window.localExpanded) ? 0 : (island.hideBar ? 0 : island.surface.x)
        y: (island.trayOverflowOpen && !window.localExpanded) ? 0 : (island.hideBar ? 0 : island.surface.y)
        width: (island.trayOverflowOpen && !window.localExpanded) ? window.width : (island.hideBar ? 0 : island.surface.width)
        height: (island.trayOverflowOpen && !window.localExpanded) ? window.height : (island.hideBar ? 0 : island.surface.height)
        Region {
            x: island.anchorBar.visible ? island.anchorBar.x : 0
            y: island.anchorBar.visible ? island.anchorBar.y : 0
            width: island.anchorBar.visible ? island.anchorBar.width : 0
            height: island.anchorBar.visible ? island.anchorBar.height : 0
        }
        Region {
            x: island.mediaBubble.visible ? island.mediaBubble.x : 0
            y: island.mediaBubble.visible ? island.mediaBubble.y : 0
            width: island.mediaBubble.visible ? island.mediaBubble.width : 0
            height: island.mediaBubble.visible ? island.mediaBubble.height : 0
        }
        Region {
            x: island.mediaHoverBridge.visible ? island.mediaHoverBridge.x : 0
            y: island.mediaHoverBridge.visible ? island.mediaHoverBridge.y : 0
            width: island.mediaHoverBridge.visible ? island.mediaHoverBridge.width : 0
            height: island.mediaHoverBridge.visible ? island.mediaHoverBridge.height : 0
        }
        Region {
            x: island.trayBubble.visible ? island.trayBubble.x : 0
            y: island.trayBubble.visible ? island.trayBubble.y : 0
            width: island.trayBubble.visible ? island.trayBubble.width : 0
            height: island.trayBubble.visible ? island.trayBubble.height : 0
        }
        Region {
            x: Store.config.island.edge === "right" ? window.width - 6 : island.vertical ? 0 : island.surface.x
            y: Store.config.island.edge === "bottom" ? window.height - 6 : island.vertical ? island.surface.y : 0
            width: Store.config.island.autoHide && !(Store.config.island.hideFullscreen && island.fullscreen) ? (island.vertical ? 6 : island.surface.width) : 0
            height: Store.config.island.autoHide && !(Store.config.island.hideFullscreen && island.fullscreen) ? (island.vertical ? island.surface.height : 6) : 0
        }
    }

    Island {
        id: island
        anchors.fill: parent
        expanded: window.localExpanded
        monitorName: window.screen ? window.screen.name : ""
        trayComponent: tray
        trayOverflowComponent: trayOverflowPanel
        trayOverflowCount: window.overflowTrayItems.length
    }

    HyprlandFocusGrab {
        active: window.localExpanded
        windows: [window]
        onCleared: if (window.localExpanded) Store.close()
    }

    PanelWindow {
        screen: window.screen
        visible: window.barEnabled && Store.config.island.spaceMode === "reserve" && !Store.config.island.autoHide && !(Store.config.island.hideFullscreen && island.fullscreen)
        anchors {
            top: Store.config.island.edge !== "bottom"
            bottom: Store.config.island.edge !== "top"
            left: Store.config.island.edge !== "right"
            right: Store.config.island.edge !== "left"
        }
        implicitWidth: 1; implicitHeight: 1
        exclusiveZone: Store.config.island.thickness + (Store.config.island.notch ? 0 : Store.config.island.margin)
        color: "transparent"; mask: Region {}
        WlrLayershell.layer: WlrLayer.Top
        WlrLayershell.namespace: "obsidian-bar-space"
        WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
    }

    // Compact tray inside the bar (up to maxTrayIcons + chevron arrow when overflow exists)
    Component {
        id: tray
        Grid {
            columns: island.vertical ? 1 : Math.max(1, window.visibleTrayItems.length + (window.hasTrayOverflow ? 1 : 0))
            spacing: 3
            Repeater {
                model: window.visibleTrayItems
                delegate: Item {
                    required property var modelData
                    width: 28; height: 30
                    Rectangle {
                        anchors.centerIn: parent
                        width: 26; height: 26; radius: 8
                        color: trayMouse.containsMouse ? Qt.alpha(Store.accent, 0.16) : "transparent"
                        Behavior on color { ColorAnimation { duration: Store.motion ? 100 : 0 } }
                    }
                    Image { anchors.centerIn: parent; width: 20; height: 20; source: modelData.icon }
                    IsleToolTip { visible: trayMouse.containsMouse; text: modelData.tooltipTitle || modelData.title || modelData.id }
                    MouseArea {
                        id: trayMouse; hoverEnabled: true
                        anchors.fill: parent; acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
                        cursorShape: Qt.PointingHandCursor
                        onClicked: mouse => {
                            if (mouse.button !== Qt.MiddleButton && modelData.hasMenu) {
                                let p = mapToItem(window.contentItem, 0, height);
                                modelData.display(window, p.x, p.y);
                            } else if (mouse.button === Qt.MiddleButton) modelData.secondaryActivate();
                            else modelData.activate();
                        }
                        onWheel: event => modelData.scroll(event.angleDelta.y, false)
                    }
                }
            }
            // Overflow chevron arrow (Windows-style hidden icons toggle)
            Item {
                id: overflowBtn
                visible: window.hasTrayOverflow
                width: visible ? 26 : 0
                height: visible ? 30 : 0
                readonly property real baseAngle: Store.config.island.edge === "bottom" ? 0
                    : Store.config.island.edge === "left" ? 90
                    : Store.config.island.edge === "right" ? -90 : 180
                Rectangle {
                    anchors.centerIn: parent
                    width: 24; height: 24; radius: 12
                    color: island.trayOverflowOpen
                        ? Qt.alpha(Store.accent, 0.28)
                        : overflowMouse.containsMouse ? Qt.alpha(Store.accent, 0.16) : "transparent"
                    border.width: island.trayOverflowOpen ? 1 : 0
                    border.color: Qt.alpha(Store.accent, 0.6)
                    Behavior on color { ColorAnimation { duration: Store.motion ? 110 : 0 } }
                }
                IsleIcon {
                    anchors.centerIn: parent
                    width: 15; height: 15
                    name: "up"
                    color: island.trayOverflowOpen ? Store.accent : Store.ink
                    rotation: overflowBtn.baseAngle + (island.trayOverflowOpen ? 180 : 0)
                    Behavior on rotation { NumberAnimation { duration: Store.motion ? 160 : 0; easing.type: Easing.OutCubic } }
                }
                IsleToolTip { visible: overflowMouse.containsMouse; text: "Hidden icons (" + window.overflowTrayItems.length + ")" }
                MouseArea {
                    id: overflowMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: {
                        let p = mapToItem(island, width * 0.5, height * 0.5);
                        island.trayAnchorX = p.x;
                        island.trayAnchorY = p.y;
                        island.trayOverflowOpen = !island.trayOverflowOpen;
                    }
                }
            }
        }
    }

    // Overflow minipanel grid displaying hidden background process icons
    Component {
        id: trayOverflowPanel
        Item {
            Grid {
                anchors.centerIn: parent
                columns: Math.min(4, Math.max(1, window.overflowTrayItems.length))
                spacing: 6
                Repeater {
                    model: window.overflowTrayItems
                    delegate: Item {
                        required property var modelData
                        width: 38; height: 38
                        Rectangle {
                            anchors.fill: parent
                            radius: 12
                            color: ovMouse.containsMouse ? Qt.alpha(Store.accent, 0.20) : Qt.alpha(Store.colors.card, Store.slimeTheme ? 0.52 : 0.72)
                            border.width: 1
                            border.color: ovMouse.containsMouse ? Qt.alpha(Store.accent, 0.65) : Qt.alpha(Store.slimeTheme ? Store.accent : Store.colors.border, Store.slimeTheme ? 0.22 : 0.6)
                            Behavior on color { ColorAnimation { duration: Store.motion ? 100 : 0 } }
                        }
                        Image { anchors.centerIn: parent; width: 22; height: 22; source: modelData.icon }
                        IsleToolTip { visible: ovMouse.containsMouse; text: modelData.tooltipTitle || modelData.title || modelData.id }
                        MouseArea {
                            id: ovMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
                            cursorShape: Qt.PointingHandCursor
                            onClicked: mouse => {
                                if (mouse.button !== Qt.MiddleButton && modelData.hasMenu) {
                                    let p = mapToItem(window.contentItem, 0, height);
                                    modelData.display(window, p.x, p.y);
                                } else if (mouse.button === Qt.MiddleButton) {
                                    modelData.secondaryActivate();
                                    island.trayOverflowOpen = false;
                                } else {
                                    modelData.activate();
                                    island.trayOverflowOpen = false;
                                }
                            }
                            onWheel: event => modelData.scroll(event.angleDelta.y, false)
                        }
                    }
                }
            }
        }
    }
}
