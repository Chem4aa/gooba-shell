import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland

PanelWindow {
    id: root
    required property var modelData
    screen: modelData
    readonly property string target: Store.screenNames.indexOf(Store.config.dock.monitor) >= 0 ? Store.config.dock.monitor : Store.mainMonitor
    // Keep the layer surface mapped while panels change; only its content/input hides.
    visible: Store.config.dock.enabled && modelData.name === target
    readonly property bool suppressed: Store.expanded || Store.gameOpen || (Store.state.fullscreenMonitors || []).includes(modelData.name)
    onSuppressedChanged: if (suppressed) { revealed = false; hideTimer.stop(); }
    property bool revealed: false
    readonly property bool shown: !suppressed && (!Store.config.dock.autoHide || revealed)
    Timer { id: hideTimer; interval: Store.config.dock.hideDelay; onTriggered: root.revealed = false }
    mask: Region { x: 0; y: root.shown ? 0 : root.height - 3; width: root.suppressed ? 0 : root.width; height: root.suppressed ? 0 : root.shown ? root.height : 3 }
    HoverHandler { enabled: !root.suppressed; onHoveredChanged: if (hovered && !root.suppressed) { root.revealed = true; hideTimer.stop(); } else hideTimer.restart() }
    anchors.bottom: true
    readonly property bool islandHere: Store.config.island.monitorMode === "all" || modelData.name === (Store.screenNames.indexOf(Store.config.island.monitor) >= 0 ? Store.config.island.monitor : Store.mainMonitor)
    readonly property real bottomGap: Store.config.dock.margin + (islandHere && Store.config.island.edge === "bottom" ? Store.config.island.thickness + Store.config.island.margin : 0)
    readonly property real topHeadroom: Store.slimeTheme ? 12 : 0
    implicitWidth: Math.min(modelData.width - 32, buttons.implicitWidth + Store.config.dock.padding * 2)
    implicitHeight: Store.config.dock.iconSize + 4 + Store.config.dock.padding * 2 + bottomGap + topHeadroom
    color: "transparent"
    exclusionMode: ExclusionMode.Ignore
    WlrLayershell.layer: WlrLayer.Top
    WlrLayershell.namespace: "gooba-dock"
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
    function app(id) { return Store.applications.find(a => a.id === id || a.id.endsWith("/" + id)); }
    function pin(id) { let role = ["browser", "fileExplorer", "terminal", "notepad"].includes(id); let a = app(role ? Store.config.applications[id] : id); return {kind: role ? "role" : "app", id: id, title: a ? a.title : Store.pretty(id), icon: a ? a.icon : "application-x-executable"}; }
    function icon(value) { return value.startsWith("/") ? "file://" + value : Store.themedIcon(value); }
    Component.onCompleted: if (modelData.name === target && Store.applications.length === 0) Store.send({op: "applications"})

    property real hoverCenterX: width * 0.5
    property bool anyIconHovered: false
    property real domeLift: (Store.slimeTheme && anyIconHovered) ? 1 : 0
    property real smoothHoverX: hoverCenterX
    Behavior on domeLift { NumberAnimation { duration: Store.motion ? Math.round(Store.motion * 0.9) : 0; easing.type: Easing.OutBack; easing.overshoot: 0.9 } }
    Behavior on smoothHoverX { NumberAnimation { duration: Store.motion ? Math.round(Store.motion * 0.85) : 0; easing.type: Easing.OutCubic } }

    Item {
        visible: !root.suppressed
        width: parent.width
        height: parent.height - root.bottomGap
        y: root.shown ? 0 : root.height
        Behavior on y { NumberAnimation { duration: Store.motion; easing.type: Easing.OutCubic } }

        // Slime theme metaball dock background with smooth hover dome + gliding indicator droplet
        Canvas {
            id: slimeDockBg
            anchors.fill: parent
            visible: Store.slimeTheme && !root.suppressed && root.shown
            antialiasing: true
            property real lift: root.domeLift
            property real hx: root.smoothHoverX
            property color bg: Store.colors.background
            property color accent: Store.accent
            property color borderCol: Store.colors.border
            property real rad: Math.max(18, Store.config.appearance.radius)
            property real alpha: Store.surfaceAlpha
            property bool glass: Store.glassEffect
            property bool showBorder: Store.config.appearance.border
            function dirty() { if (visible && width > 0 && height > 0) requestPaint(); }
            onLiftChanged: dirty(); onHxChanged: dirty(); onBgChanged: dirty(); onAccentChanged: dirty(); onBorderColChanged: dirty(); onRadChanged: dirty(); onAlphaChanged: dirty(); onGlassChanged: dirty(); onShowBorderChanged: dirty(); onWidthChanged: dirty(); onHeightChanged: dirty(); onVisibleChanged: dirty()

            onPaint: {
                let ctx = getContext("2d");
                ctx.reset();
                ctx.clearRect(0, 0, width, height);
                let topY = root.topHeadroom;
                let h = height - topY;
                let r = Math.min(rad, h / 2, width / 2);
                let domeH = 9.0 * lift;
                let cx = Math.max(r + 22, Math.min(width - r - 22, hx));
                let spread = 30.0;

                ctx.beginPath();
                ctx.moveTo(r, topY);
                if (domeH > 0.4) {
                    let jl = Math.max(r, cx - spread);
                    let jr = Math.min(width - r, cx + spread);
                    ctx.lineTo(jl, topY);
                    ctx.bezierCurveTo(jl + 12, topY, cx - 14, topY - domeH, cx, topY - domeH);
                    ctx.bezierCurveTo(cx + 14, topY - domeH, jr - 12, topY, jr, topY);
                }
                ctx.lineTo(width - r, topY);
                ctx.arcTo(width, topY, width, topY + r, r);
                ctx.lineTo(width, height - r);
                ctx.arcTo(width, height, width - r, height, r);
                ctx.lineTo(r, height);
                ctx.arcTo(0, height, 0, height - r, r);
                ctx.lineTo(0, topY + r);
                ctx.arcTo(0, topY, r, topY, r);
                ctx.closePath();

                ctx.fillStyle = Qt.alpha(bg, alpha);
                ctx.fill();
                if (showBorder) {
                    ctx.strokeStyle = glass ? Qt.alpha(accent, 0.46) : borderCol;
                    ctx.lineWidth = glass ? 1.2 : 1.0;
                    ctx.stroke();
                }

                // Sliding glowing liquid droplet under hovered dock icon
                if (lift > 0.05) {
                    ctx.fillStyle = Qt.alpha(accent, 0.9 * lift);
                    ctx.beginPath();
                    ctx.roundedRect(cx - 8 * lift, height - 5.5, 16 * lift, 3.2, 1.6, 1.6);
                    ctx.fill();
                }
            }
        }

        // Legacy dock background
        Rectangle {
            visible: !Store.slimeTheme
            anchors.fill: parent
            anchors.topMargin: root.topHeadroom
            radius: Store.config.appearance.radius
            color: Qt.alpha(Store.colors.background, .95)
            border.width: 1
            border.color: Store.colors.border
        }

        Flickable {
            anchors.fill: parent
            anchors.topMargin: root.topHeadroom + Store.config.dock.padding
            anchors.leftMargin: Store.config.dock.padding
            anchors.rightMargin: Store.config.dock.padding
            anchors.bottomMargin: Store.config.dock.padding
            contentWidth: buttons.implicitWidth
            contentHeight: height
            clip: false
            flickableDirection: Flickable.HorizontalFlick
            Row {
                id: buttons
                spacing: Store.config.dock.spacing
                Repeater {
                    model: Store.config.dock.pins.map(id => root.pin(id))
                    delegate: IsleButton {
                        id: pinBtn
                        required property var modelData
                        implicitWidth: Store.config.dock.iconSize + 6
                        implicitHeight: Store.config.dock.iconSize + 4
                        iconSize: Store.config.dock.iconSize - 6
                        iconName: "modules"
                        iconSource: root.icon(modelData.icon)
                        hint: modelData.title
                        subtle: true
                        y: (Store.slimeTheme && hovered) ? -5 : 0
                        Behavior on y { NumberAnimation { duration: Store.motion ? 130 : 0; easing.type: Easing.OutBack } }
                        onHoveredChanged: {
                            if (hovered) {
                                root.hoverCenterX = Store.config.dock.padding + x + width * 0.5;
                                root.anyIconHovered = true;
                            } else if (root.hoverCenterX === Store.config.dock.padding + x + width * 0.5) {
                                root.anyIconHovered = false;
                            }
                        }
                        onClicked: if (modelData.kind === "role") Store.send({op: "launch-role", value: modelData.id}); else Store.activate(modelData)
                    }
                }
                Rectangle { width: 1; height: Store.config.dock.iconSize - 8; anchors.verticalCenter: parent.verticalCenter; color: Store.colors.border; visible: Store.config.dock.showRunning && Store.runningWindows.length > 0 }
                Repeater {
                    model: Store.config.dock.showRunning ? Store.runningWindows : []
                    delegate: IsleButton {
                        required property var modelData
                        readonly property var application: Store.applications.find(a => a.id.toLowerCase().endsWith("/" + modelData.class.toLowerCase() + ".desktop") || a.title.toLowerCase() === modelData.class.toLowerCase())
                        implicitWidth: Store.config.dock.iconSize + 6
                        implicitHeight: Store.config.dock.iconSize + 4
                        iconSize: Store.config.dock.iconSize - 6
                        iconName: "windows"
                        iconSource: root.icon(application ? application.icon : modelData.class)
                        hint: modelData.title
                        subtle: true
                        y: (Store.slimeTheme && hovered) ? -5 : 0
                        Behavior on y { NumberAnimation { duration: Store.motion ? 130 : 0; easing.type: Easing.OutBack } }
                        onHoveredChanged: {
                            if (hovered) {
                                root.hoverCenterX = Store.config.dock.padding + x + width * 0.5;
                                root.anyIconHovered = true;
                            } else if (root.hoverCenterX === Store.config.dock.padding + x + width * 0.5) {
                                root.anyIconHovered = false;
                            }
                        }
                        onClicked: Store.activate({kind: "window", id: modelData.address})
                        Rectangle { width: 6; height: 3; radius: 1.5; color: Store.accent; anchors.bottom: parent.bottom; anchors.horizontalCenter: parent.horizontalCenter }
                    }
                }
            }
        }
    }
}
