import QtQuick
import QtQuick.Layouts
import QtQuick.Controls.Basic

Item {
    id: root
    property string monitorName: ""
    property bool expanded: Store.expanded
    property Component trayComponent: null
    property Component trayOverflowComponent: null
    property int trayOverflowCount: 0
    property bool trayOverflowOpen: false
    property real trayAnchorX: -1
    property real trayAnchorY: -1
    property bool hoverReveal: false
    property real morph: expanded ? 1 : 0
    Behavior on morph {
        NumberAnimation {
            duration: Store.motion ? Math.round(Store.motion * 1.6) : 0
            easing.type: Easing.InOutCubic
        }
    }
    function smooth(value) { let t = Math.max(0, Math.min(1, value)); return t * t * (3 - 2 * t); }

    readonly property bool slime: Store.slimeTheme
    readonly property real pinch: smooth(morph / 0.24)
    readonly property real bloom: smooth((morph - 0.24) / 0.76)
    readonly property real travel: smooth(morph)
    readonly property real dropSize: cfg.thickness * 1.2
    readonly property real dropOffset: Math.min(cfg.thickness + (slime ? 22 : 18), (vertical ? width : height) * 0.15)
    readonly property var cfg: Store.config.island
    readonly property bool vertical: cfg.edge === "left" || cfg.edge === "right"
    readonly property bool fullscreen: Store.state.fullscreenMonitors.indexOf(monitorName) >= 0
    readonly property bool hideBar: !root.expanded && ((cfg.hideFullscreen && fullscreen) || (cfg.autoHide && !hoverReveal))
    readonly property real barLength: Store.config.bar.widthMode === "content" ? (root.slime ? slimeBar.naturalLength : bar.naturalLength) + (root.vertical ? 12 : 16) : cfg.width
    property alias surface: surface
    property alias anchorBar: anchorBar
    property alias mediaBubble: mediaBubble
    property alias mediaHoverBridge: mediaHoverBridge
    property alias trayBubble: trayBubble

    // Subtle meniscus neck pulse whenever switching between panels in Slime mode
    property real switchPulse: 0
    SequentialAnimation {
        id: switchPulseAnim
        NumberAnimation { target: root; property: "switchPulse"; to: 1; duration: Store.motion ? Math.round(Store.motion * 0.55) : 0; easing.type: Easing.OutCubic }
        NumberAnimation { target: root; property: "switchPulse"; to: 0; duration: Store.motion ? Math.round(Store.motion * 0.85) : 0; easing.type: Easing.OutCubic }
    }

    // Per-panel sculpted dimensions in Slime theme (smoothly morphed with elastic overshoot)
    readonly property real desiredOpenWidth: {
        if (!slime) return cfg.dashboardWidth;
        if (Store.panel === "wallpaper") return Math.max(cfg.dashboardWidth, 940);
        if (Store.panel === "search") return Math.max(660, Math.min(cfg.dashboardWidth, 680));
        if (Store.panel === "sound") return Math.max(680, Math.min(cfg.dashboardWidth, 720));
        if (Store.panel === "weather") return Math.max(cfg.dashboardWidth, 760);
        if (Store.panel === "calendar") return Math.max(cfg.dashboardWidth, 720);
        if (Store.panel === "session") return Math.max(680, Math.min(cfg.dashboardWidth, 720));
        if (Store.panel === "notifications") return Math.max(680, Math.min(cfg.dashboardWidth, 700));
        return Math.max(720, cfg.dashboardWidth);
    }
    readonly property real desiredOpenHeight: {
        if (!slime) return cfg.dashboardHeight;
        if (Store.panel === "wallpaper") return Math.max(cfg.dashboardHeight, 540);
        if (Store.panel === "search") return Math.min(cfg.dashboardHeight, 450);
        if (Store.panel === "sound") return Math.min(cfg.dashboardHeight, 430);
        if (Store.panel === "session") return Math.min(cfg.dashboardHeight, 370);
        if (Store.panel === "notifications") return Math.min(cfg.dashboardHeight, 460);
        return cfg.dashboardHeight;
    }
    property real animatedOpenWidth: desiredOpenWidth
    property real animatedOpenHeight: desiredOpenHeight
    Behavior on animatedOpenWidth {
        NumberAnimation {
            duration: Store.motion ? Math.round(Store.motion * 1.35) : 0
            easing.type: Easing.OutBack
            easing.overshoot: 0.72
        }
    }
    Behavior on animatedOpenHeight {
        NumberAnimation {
            duration: Store.motion ? Math.round(Store.motion * 1.35) : 0
            easing.type: Easing.OutBack
            easing.overshoot: 0.72
        }
    }

    // Mini media hover bubble state (Slime theme only, collapsed horizontal bar)
    property bool mediaBarHovered: false
    readonly property bool mediaPointerInside: mediaBarHovered || mediaBubbleHover.hovered || mediaBridgeHover.hovered
    property bool mediaBubbleHovered: false
    onMediaPointerInsideChanged: {
        if (mediaPointerInside) {
            mediaHideTimer.stop();
            if (trayOverflowOpen) trayOverflowOpen = false;
            mediaBubbleHovered = true;
        } else {
            mediaHideTimer.restart();
        }
    }
    readonly property bool mediaBubbleOpen: slime && !expanded && !vertical && !hideBar && mediaBubbleHovered && Store.state.media && Store.state.media.title && Store.state.media.title !== "Nothing playing"
    property real mediaBubbleMorph: mediaBubbleOpen ? 1 : 0
    Behavior on mediaBubbleMorph {
        NumberAnimation {
            duration: Store.motion ? Math.round(Store.motion * 1.15) : 0
            easing.type: Easing.OutBack
            easing.overshoot: 0.8
        }
    }
    Timer { id: mediaHideTimer; interval: 320; onTriggered: if (!root.mediaPointerInside) root.mediaBubbleHovered = false }

    // Overflow system tray minipanel state (Windows-style chevron flyout)
    readonly property bool trayBubbleActive: !expanded && !hideBar && trayOverflowOpen && trayOverflowCount > 0
    property real trayBubbleMorph: trayBubbleActive ? 1 : 0
    Behavior on trayBubbleMorph {
        NumberAnimation {
            duration: Store.motion ? Math.round(Store.motion * 1.1) : 0
            easing.type: Easing.OutBack
            easing.overshoot: 0.72
        }
    }
    onTrayOverflowCountChanged: if (trayOverflowCount <= 0) trayOverflowOpen = false
    onTrayOverflowOpenChanged: {
        if (trayOverflowOpen) {
            mediaHideTimer.stop();
            mediaBubbleHovered = false;
            trayBubble.forceActiveFocus();
        }
    }

    onExpandedChanged: {
        if (expanded) {
            trayOverflowOpen = false;
            mediaBubbleHovered = false;
            mediaBarHovered = false;
            surface.forceActiveFocus();
        }
    }
    function along(available, size) {
        return Math.max(0, Math.min(available - size, (cfg.align === "start" ? cfg.margin : cfg.align === "end" ? available - size - cfg.margin : (available - size) / 2) + cfg.offset));
    }

    MouseArea {
        anchors.fill: parent
        z: 1
        visible: root.expanded || root.trayOverflowOpen
        onClicked: {
            if (root.expanded) Store.close();
            else root.trayOverflowOpen = false;
        }
    }

    // Persistent Slime Island bar geometry (always visible in Slime mode — never disappears!)
    readonly property real baseClosedWidth: root.vertical ? cfg.thickness : Math.min(root.width - 16, root.barLength)
    readonly property real baseClosedHeight: root.vertical ? Math.min(root.height - 16, root.barLength) : cfg.thickness
    readonly property real baseAnchorInward: cfg.notch ? 0 : cfg.margin
    readonly property real anchorX: root.vertical ? (cfg.edge === "left" ? root.baseAnchorInward : root.width - root.baseClosedWidth - root.baseAnchorInward) : root.along(root.width, root.baseClosedWidth)
    readonly property real anchorY: !root.vertical ? (cfg.edge === "top" ? root.baseAnchorInward : root.height - root.baseClosedHeight - root.baseAnchorInward) : root.along(root.height, root.baseClosedHeight)

    // In Slime theme, EVERY panel (Home, Tasks, Usage, Wallpapers, Notifications, Session, Search, Audio, etc.)
    // melts seamlessly out of the persistent Slime Island bar via the concave metaball meniscus!
    readonly property real slimeMeniscusStrength: root.slime ? root.smooth(root.morph / 0.30) : 0

    // Unified glowing glass & metaball meniscus canvas (renders BOTH collapsed Slime bar with glow AND every attached panel!)
    SlimeMeniscus {
        id: meniscusLayer
        anchors.fill: parent
        visible: root.slime && !root.hideBar
        edge: root.cfg.edge
        readonly property bool isMediaMode: !root.expanded && root.morph < 0.05 && root.mediaBubbleMorph > 0.02
        readonly property bool isTrayMode: !root.expanded && root.morph < 0.05 && !isMediaMode && root.trayBubbleMorph > 0.02
        readonly property bool hasPanelBody: root.morph > 0.02

        ax: root.anchorX
        ay: root.anchorY
        aw: root.baseClosedWidth
        ah: root.baseClosedHeight
        ar: Math.min(aw, ah) / 2
        anchorVisible: true

        bx: isMediaMode ? mediaBubble.x : isTrayMode ? trayBubble.x : surface.x
        by: isMediaMode ? mediaBubble.y : isTrayMode ? trayBubble.y : surface.y
        bw: isMediaMode ? mediaBubble.width : isTrayMode ? trayBubble.width : surface.width
        bh: isMediaMode ? mediaBubble.height : isTrayMode ? trayBubble.height : surface.height
        br: isMediaMode ? 18 : isTrayMode ? 18 : surface.radius
        bodyVisible: isMediaMode || isTrayMode || hasPanelBody

        neckStrength: isMediaMode ? Math.min(1, root.mediaBubbleMorph) : isTrayMode ? Math.min(1, root.trayBubbleMorph) : root.slimeMeniscusStrength
        neckHalfWidth: isMediaMode
            ? 32
            : isTrayMode
            ? Math.min(24, Math.max(12, trayBubble.width * 0.16))
            : Math.min(76, (root.vertical ? Math.min(ah, bh) : Math.min(aw, bw)) * 0.24) * (1 - 0.18 * root.switchPulse)
        glowIntensity: 1.0 + 0.25 * root.switchPulse
    }

    // Persistent interactive Slime Island Bar (always stays visible in Slime mode even when Home or any panel is open!)
    Item {
        id: anchorBar
        visible: root.slime && !root.hideBar
        x: root.anchorX
        y: root.anchorY
        width: root.baseClosedWidth
        height: root.baseClosedHeight
        z: 3
        MouseArea {
            anchors.fill: parent
            hoverEnabled: true
            onEntered: { root.hoverReveal = true; hideTimer.stop(); }
            onExited: hideTimer.restart()
        }
        Bar {
            id: slimeBar
            anchors.fill: parent
            anchors.margins: root.vertical ? 6 : 8
            active: root.slime && !root.hideBar
            vertical: root.vertical
            monitorName: root.monitorName
            trayComponent: root.trayComponent
            onMediaHoverChanged: h => root.mediaBarHovered = h
        }
    }

    // Main Island surface:
    // - In Legacy mode: holds BOTH collapsed bar and expanded dashboard (classic behavior)
    // - In Slime mode: tracks exact collapsed bar geometry when morph=0 (for tests & masks),
    //   then melts smoothly downward from anchorBar via the metaball meniscus into ANY panel!
    Rectangle {
        id: surface
        z: 2
        readonly property real closedWidth: root.baseClosedWidth
        readonly property real closedHeight: root.baseClosedHeight
        readonly property real slimeGap: root.baseAnchorInward + (root.vertical ? root.baseClosedWidth : root.baseClosedHeight) + 22
        readonly property real maxSlimeW: Math.max(1, root.width - 2 * root.baseAnchorInward - 8 - (root.vertical ? slimeGap : 0))
        readonly property real maxSlimeH: Math.max(1, root.height - 2 * root.baseAnchorInward - 8 - (root.vertical ? 0 : slimeGap))
        readonly property real openWidth: root.slime
            ? Math.max(1, Math.min(maxSlimeW, root.animatedOpenWidth))
            : Math.max(1, Math.min(root.width - 2 * (cfg.notch ? 0 : cfg.margin) - 8 - (root.vertical ? root.dropOffset : 0), cfg.dashboardWidth))
        readonly property real openHeight: root.slime
            ? Math.max(1, Math.min(maxSlimeH, root.animatedOpenHeight))
            : Math.max(1, Math.min(root.height - 2 * (cfg.notch ? 0 : cfg.margin) - 8 - (root.vertical ? 0 : root.dropOffset), cfg.dashboardHeight))

        readonly property real jellyWobble: (root.slime && root.morph > 0.24 && root.morph < 0.999)
            ? Math.sin(root.bloom * Math.PI * 2) * (1 - root.bloom) * 0.032
            : 0
        readonly property real slimeEase: root.smooth(root.morph)

        width: root.slime
            ? (root.morph <= 0.001
                ? closedWidth
                : Math.max(1, (Math.min(closedWidth, 96) + (openWidth - Math.min(closedWidth, 96)) * slimeEase) * (1 + jellyWobble)))
            : ((closedWidth + (root.dropSize - closedWidth) * root.pinch) * (1 - root.bloom) + openWidth * root.bloom)
        height: root.slime
            ? (root.morph <= 0.001
                ? closedHeight
                : Math.max(1, (Math.min(closedHeight, 44) + (openHeight - Math.min(closedHeight, 44)) * slimeEase) * (1 - jellyWobble * 0.65)))
            : ((closedHeight + (root.dropSize - closedHeight) * root.pinch) * (1 - root.bloom) + openHeight * root.bloom)

        readonly property real legacyInward: (cfg.notch ? 0 : cfg.margin) + root.dropOffset * root.travel
        readonly property real slimeInward: root.baseAnchorInward + (slimeGap - root.baseAnchorInward) * slimeEase
        readonly property real inward: root.slime ? slimeInward : legacyInward

        x: root.vertical ? (cfg.edge === "left" ? inward : root.width - width - inward) : root.along(root.width, width)
        y: !root.vertical ? (cfg.edge === "top" ? inward : root.height - height - inward) : root.along(root.height, height)
        opacity: root.hideBar ? 0 : 1
        radius: root.slime
            ? Math.max(24, Store.config.appearance.radius)
            : (Store.config.appearance.radius + (root.dropSize / 2 - Store.config.appearance.radius) * root.pinch * (1 - root.bloom))

        // In Slime mode, meniscusLayer paints the unified glowing glass surface (zero seam/double-border!)
        color: root.slime ? "transparent" : Qt.alpha(Store.colors.background, Store.config.appearance.opacity)
        border.width: root.slime ? 0 : (Store.config.appearance.border ? 1 : 0)
        border.color: Store.colors.border
        clip: true
        Behavior on opacity { NumberAnimation { duration: Store.motion } }

        MouseArea {
            anchors.fill: parent
            hoverEnabled: true
            onEntered: { root.hoverReveal = true; hideTimer.stop(); }
            onExited: hideTimer.restart()
            onClicked: surface.forceActiveFocus()
        }

        focus: root.expanded
        Keys.priority: Keys.BeforeItem
        Keys.onPressed: event => {
            if (event.key === Qt.Key_Escape) { Store.back(); event.accepted = true; return; }
            if (Store.panel === "search" && event.key === Qt.Key_Backspace) { Store.search(Store.query.slice(0, -1)); event.accepted = true; return; }
            if ((Store.panel === "home" || Store.panel === "search") && !Store.editWidgets && event.text.length > 0 && !(event.modifiers & (Qt.ControlModifier | Qt.AltModifier | Qt.MetaModifier))) {
                Store.search((Store.panel === "search" ? Store.query : "") + event.text);
                event.accepted = true;
            }
        }
        Connections {
            target: Store
            function onExpandedChanged() { if (root.expanded) surface.forceActiveFocus(); }
            function onPanelChanged() {
                if (root.expanded && root.slime && Store.motion > 0) switchPulseAnim.restart();
                if (root.expanded && Store.panel === "home") surface.forceActiveFocus();
            }
        }

        // Legacy Bar (hidden in Slime mode where persistent anchorBar renders the live bar)
        Bar {
            id: bar
            visible: !root.slime && root.morph < 0.24
            opacity: root.slime ? 0 : (1 - root.pinch)
            enabled: !root.slime && !root.expanded
            active: !root.slime && !root.hideBar && root.morph < 0.24
            anchors.fill: parent
            anchors.margins: root.vertical ? 6 : 8
            vertical: root.vertical
            monitorName: root.monitorName
            trayComponent: root.trayComponent
        }

        // Expanded Dashboard Content
        ColumnLayout {
            width: Math.max(0, surface.openWidth - 40)
            height: Math.max(0, surface.openHeight - 36)
            anchors.centerIn: parent
            spacing: root.slime ? 12 : 12
            visible: root.morph > 0.4
            opacity: root.smooth((root.morph - 0.4) / 0.6)
            scale: 0.96 + 0.04 * root.bloom
            enabled: root.expanded

            // ---- SLIME THEME HEADER: Centered Gooey Pill Nav + Compact Quick Icons ----
            RowLayout {
                visible: root.slime
                Layout.fillWidth: true
                spacing: 4

                IsleButton {
                    visible: Store.isSecondaryPanel && Store.panel !== "wallpaper"
                    iconName: "back"
                    iconSize: 16
                    implicitWidth: 32; implicitHeight: 32
                    subtle: true
                    hint: "Back to Home"
                    onClicked: Store.open("home")
                }
                IsleText {
                    visible: Store.isSecondaryPanel && Store.panel !== "wallpaper"
                    text: Store.pretty(Store.panel)
                    font.pixelSize: 15
                    font.bold: true
                    color: Store.ink
                    Layout.maximumWidth: 110
                    elide: Text.ElideRight
                }
                Item { Layout.fillWidth: true }
                SlimeNavRail {}
                Item { Layout.fillWidth: true }
                IsleButton { visible: Store.panel === "home"; iconName: "edit"; iconSize: 17; implicitWidth: 32; implicitHeight: 32; subtle: !Store.editWidgets; selected: Store.editWidgets; hint: Store.editWidgets ? "Done editing" : "Edit widgets"; onClicked: Store.editWidgets = !Store.editWidgets }
                IsleButton { iconName: "volume"; iconSize: 17; implicitWidth: 32; implicitHeight: 32; hint: "Audio mixer"; subtle: Store.panel !== "sound"; selected: Store.panel === "sound"; onClicked: Store.open("sound") }
                IsleButton { iconName: "windows"; iconSize: 17; implicitWidth: 32; implicitHeight: 32; hint: "Special workspaces"; subtle: Store.panel !== "specials"; selected: Store.panel === "specials"; onClicked: Store.open("specials") }
                IsleButton { iconName: "record"; iconSize: 17; implicitWidth: 32; implicitHeight: 32; hint: "Game bar · Super+G"; selected: Store.recording.active; subtle: !Store.recording.active; onClicked: Store.open("gamebar") }
                IsleButton { iconName: "weather"; iconSize: 17; implicitWidth: 32; implicitHeight: 32; hint: "Weather"; subtle: Store.panel !== "weather"; selected: Store.panel === "weather"; onClicked: Store.open("weather") }
                IsleButton { iconName: "search"; iconSize: 17; implicitWidth: 32; implicitHeight: 32; hint: "Search"; subtle: Store.panel !== "search"; selected: Store.panel === "search"; onClicked: Store.search("") }
                IsleButton { iconName: "close"; iconSize: 16; implicitWidth: 32; implicitHeight: 32; hint: "Collapse island"; subtle: true; onClicked: Store.close() }
            }

            // ---- LEGACY THEME HEADER: Classic Title + Action Row ----
            RowLayout {
                visible: !root.slime
                Layout.fillWidth: true
                IsleText { text: Store.panel === "home" ? "Home" : Store.panel === "tasks" ? "Task manager" : Store.pretty(Store.panel); font.pixelSize: 24; font.bold: true; Layout.fillWidth: true; Layout.minimumWidth: 0; elide: Text.ElideRight }
                IsleButton { visible: Store.panel === "home"; iconName: "edit"; iconSize: 19; subtle: !Store.editWidgets; selected: Store.editWidgets; hint: Store.editWidgets ? "Done editing" : "Edit widgets"; onClicked: Store.editWidgets = !Store.editWidgets }
                IsleButton { iconName: "volume"; iconSize: 19; hint: "Audio mixer"; subtle: true; onClicked: Store.open("sound") }
                IsleButton { iconName: "windows"; iconSize: 19; hint: "Special workspaces"; subtle: true; onClicked: Store.open("specials") }
                IsleButton { iconName: "record"; iconSize: 19; hint: "Game bar · Super+G"; selected: Store.recording.active; subtle: !Store.recording.active; onClicked: Store.open("gamebar") }
                IsleButton { iconName: "weather"; iconSize: 19; hint: "Weather"; subtle: true; onClicked: Store.open("weather") }
                IsleButton { iconName: "search"; iconSize: 19; hint: "Search"; subtle: true; onClicked: Store.search("") }
                IsleButton { iconName: "settings"; iconSize: 19; hint: "Settings"; subtle: true; onClicked: Store.open("settings") }
                IsleButton { iconName: "close"; iconSize: 18; hint: "Collapse island"; subtle: true; onClicked: Store.close() }
            }

            Tile {
                visible: Store.placementPending
                Layout.fillWidth: true
                implicitHeight: 44
                RowLayout {
                    anchors.fill: parent; anchors.margins: 5
                    IsleText { text: "Keep this position? Reverts in 20s."; Layout.fillWidth: true }
                    IsleButton { text: "Keep"; onClicked: Store.send({op: "placement-keep"}) }
                    IsleButton { text: "Revert"; onClicked: Store.send({op: "placement-revert"}) }
                }
            }

            RowLayout {
                Layout.fillWidth: true
                Layout.fillHeight: true
                spacing: 16
                Loader {
                    id: page
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    Layout.minimumWidth: 0
                    active: root.expanded || root.morph > 0.24
                    source: Store.panel === "usage" ? "Usage.qml"
                        : Store.panel === "weather" ? "Weather.qml"
                        : Store.panel === "gamebar" ? "GameBar.qml"
                        : Store.panel === "specials" ? "SpecialWorkspaces.qml"
                        : Store.panel === "home" ? "Home.qml"
                        : Store.panel === "tasks" ? "Tasks.qml"
                        : Store.panel === "search" ? "Search.qml"
                        : Store.panel === "wallpaper" ? "Wallpapers.qml"
                        : Store.panel === "notifications" ? "Notifications.qml"
                        : Store.panel === "calendar" ? "Calendar.qml"
                        : Store.panel === "session" ? "Session.qml"
                        : Store.panel === "sound" ? "Sound.qml"
                        : "Devices.qml"
                    opacity: status === Loader.Ready ? 1 : 0
                    scale: status === Loader.Ready ? 1 : 0.985
                    Behavior on opacity { NumberAnimation { duration: Store.motion ? Math.min(260, Store.motion) : 0; easing.type: Easing.OutCubic } }
                    Behavior on scale { NumberAnimation { duration: Store.motion ? Math.min(260, Store.motion) : 0; easing.type: Easing.OutCubic } }
                }

                // Legacy right rail (hidden in Slime theme where top SlimeNavRail replaces it)
                Rectangle { visible: !root.slime; Layout.fillHeight: true; width: 1; color: Store.colors.border }
                ColumnLayout {
                    visible: !root.slime
                    Layout.preferredWidth: 40; Layout.minimumWidth: 40; Layout.maximumWidth: 40; Layout.fillWidth: false; Layout.fillHeight: true; spacing: 7
                    Repeater {
                        model: Store.config.dashboard.rail
                        delegate: IsleButton {
                            required property string modelData
                            Layout.fillWidth: true; implicitHeight: 44; selected: Store.panel === modelData; subtle: true; iconSize: 23
                            iconName: ({home: "home", tasks: "tasks", wallpaper: "wallpaper", settings: "settings", notifications: "notifications", session: "session"})[modelData]
                            hint: Store.pretty(modelData)
                            onClicked: Store.open(modelData)
                        }
                    }
                    Item { Layout.fillHeight: true }
                }
            }

            IsleText { visible: Store.message !== ""; text: Store.message; color: Store.accent; Layout.fillWidth: true; wrapMode: Text.WordWrap; maximumLineCount: 3 }
            IsleText { visible: !Store.connected; text: "Connecting to desktop services…"; color: Store.muted }
        }
    }

    // Pointer hover bridge spanning the meniscus neck gap between anchorBar and mediaBubble
    Item {
        id: mediaHoverBridge
        z: 3
        visible: root.mediaBubbleMorph > 0.02
        x: mediaBubble.x
        y: root.cfg.edge === "bottom" ? (mediaBubble.y + mediaBubble.height - 2) : (root.anchorY + root.baseClosedHeight - 2)
        width: mediaBubble.width
        height: 18
        HoverHandler { id: mediaBridgeHover }
    }

    // Mini Media Hover Bubble (blooms below collapsed bar via SlimeMeniscus in Slime theme)
    Item {
        id: mediaBubble
        z: 4
        visible: root.mediaBubbleMorph > 0.02
        opacity: Math.max(0, Math.min(1, (root.mediaBubbleMorph - 0.2) / 0.6))
        width: 280 * Math.max(0.2, root.mediaBubbleMorph)
        height: 82 * Math.max(0.2, root.mediaBubbleMorph)
        x: Math.max(12, Math.min(root.width - width - 12, root.anchorX + root.baseClosedWidth * 0.5 - width * 0.5))
        y: root.cfg.edge === "bottom" ? root.anchorY - height - 14 : root.anchorY + root.baseClosedHeight + 14
        HoverHandler { id: mediaBubbleHover }
        MouseArea {
            anchors.fill: parent
            cursorShape: Qt.PointingHandCursor
            onClicked: Store.open("home", root.monitorName)
        }
        RowLayout {
            anchors.fill: parent; anchors.margins: 12; spacing: 10
            visible: root.mediaBubbleMorph > 0.55
            Rectangle {
                Layout.preferredWidth: 54; Layout.preferredHeight: 54; radius: 12
                color: Qt.alpha(Store.accent, 0.16); clip: true
                IsleIcon { anchors.centerIn: parent; name: "media"; color: Store.accent; width: 24; height: 24 }
                Image { anchors.fill: parent; source: Store.state.media.art || ""; fillMode: Image.PreserveAspectCrop; asynchronous: true; visible: status === Image.Ready }
            }
            ColumnLayout {
                Layout.fillWidth: true; spacing: 4
                IsleText { text: Store.state.media.title || ""; font.bold: true; font.pixelSize: 13; Layout.fillWidth: true; elide: Text.ElideRight }
                IsleText { text: Store.state.media.artist || ""; font.pixelSize: 11; color: Store.muted; Layout.fillWidth: true; elide: Text.ElideRight }
                RowLayout {
                    spacing: 4
                    IsleButton { iconName: "previous"; iconSize: 14; implicitWidth: 28; implicitHeight: 24; subtle: true; onClicked: Store.send({op: "media", value: "previous"}) }
                    IsleButton { iconName: Store.state.media.status === "Playing" ? "pause" : "play"; iconSize: 14; implicitWidth: 28; implicitHeight: 24; selected: true; onClicked: Store.send({op: "media", value: "play-pause"}) }
                    IsleButton { iconName: "next"; iconSize: 14; implicitWidth: 28; implicitHeight: 24; subtle: true; onClicked: Store.send({op: "media", value: "next"}) }
                }
            }
        }
    }

    // Overflow System Tray Minipanel (Windows-style flyout; melts via SlimeMeniscus in Slime theme)
    Item {
        id: trayBubble
        z: 4
        visible: root.trayBubbleMorph > 0.02
        opacity: Math.max(0, Math.min(1, (root.trayBubbleMorph - 0.18) / 0.62))
        readonly property int cols: Math.min(4, Math.max(1, root.trayOverflowCount))
        readonly property int rows: Math.ceil(Math.max(1, root.trayOverflowCount) / cols)
        readonly property real targetW: Math.max(88, cols * 38 + (cols - 1) * 6 + 22)
        readonly property real targetH: Math.max(58, rows * 38 + (rows - 1) * 6 + 22)
        width: targetW * Math.max(0.2, root.trayBubbleMorph)
        height: targetH * Math.max(0.2, root.trayBubbleMorph)
        readonly property real desiredX: (root.trayAnchorX > 0 ? root.trayAnchorX : (root.anchorX + root.baseClosedWidth - targetW * 0.5)) - width * 0.5
        readonly property real alignedX: (root.slime && width <= root.baseClosedWidth)
            ? Math.max(root.anchorX, Math.min(root.anchorX + root.baseClosedWidth - width, desiredX))
            : desiredX
        x: root.vertical
            ? (root.cfg.edge === "right" ? root.anchorX - width - 14 : root.anchorX + root.baseClosedWidth + 14)
            : Math.max(12, Math.min(root.width - width - 12, alignedX))
        y: root.vertical
            ? Math.max(12, Math.min(root.height - height - 12, (root.trayAnchorY > 0 ? root.trayAnchorY : (root.anchorY + root.baseClosedHeight - targetH * 0.5)) - height * 0.5))
            : (root.cfg.edge === "bottom" ? root.anchorY - height - 14 : root.anchorY + root.baseClosedHeight + 14)
        Keys.onEscapePressed: root.trayOverflowOpen = false

        // Legacy fallback card chrome (in Slime mode, SlimeMeniscus paints the unified glass + meniscus)
        Rectangle {
            visible: !root.slime
            anchors.fill: parent
            radius: 16
            color: Qt.alpha(Store.colors.background, Store.surfaceAlpha)
            border.width: Store.config.appearance.border ? 1 : 0
            border.color: Store.colors.border
        }

        // Prevent clicks on empty minipanel padding from falling through to the dismiss backdrop
        MouseArea { anchors.fill: parent }

        Loader {
            anchors.fill: parent
            anchors.margins: 11
            visible: root.trayBubbleMorph > 0.5
            active: root.trayBubbleMorph > 0.02
            sourceComponent: root.trayOverflowComponent
        }
    }

    Timer { id: hideTimer; interval: 900; onTriggered: root.hoverReveal = false }
    MouseArea {
        id: reveal
        visible: cfg.autoHide && !root.expanded && !(cfg.hideFullscreen && root.fullscreen)
        x: cfg.edge === "right" ? root.width - 6 : root.vertical ? 0 : surface.x
        y: cfg.edge === "bottom" ? root.height - 6 : root.vertical ? surface.y : 0
        width: root.vertical ? 6 : surface.width
        height: root.vertical ? surface.height : 6
        hoverEnabled: true
        onEntered: { root.hoverReveal = true; hideTimer.stop(); }
        onExited: hideTimer.restart()
        onClicked: Store.open("home", root.monitorName)
    }
}
