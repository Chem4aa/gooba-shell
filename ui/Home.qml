import QtQuick
import QtQuick.Layouts
import QtQuick.Controls.Basic

Item {
    id: root
    readonly property bool slimeWide: Store.slimeTheme && width >= 620
    property int columns: slimeWide ? 6 : (width < 620 ? 2 : 4)

    function isDefaultSizes() {
        let s = Store.config.dashboard.sizes || {};
        return (s.user || 1) === 2 && (s.date || 1) === 1 && (s.system || 1) === 1
            && (s.media || 1) === 3 && (s.controls || 1) === 1;
    }

    function cardSpan(mod) {
        let raw = Store.config.dashboard.sizes[mod] || 1;
        if (!root.slimeWide) return Math.min(root.columns, raw);
        // Option A default proportions on 6-col grid:
        // Top row: 3 equal cards (2 + 2 + 2 = 6), Bottom row: Media Hero (4) + Controls (2) = 6
        if (root.isDefaultSizes()) return mod === "media" ? 4 : 2;
        if (raw <= 1) return 2;
        if (raw === 2) return 3;
        if (raw === 3) return 4;
        return 6;
    }

    Component.onCompleted: if (Store.slimeTheme && !(Store.weather && Store.weather.current) && !Store.weatherLoading) Store.send({op: "weather"})

    function weatherCondition(code) {
        if (code === undefined || code === null) return "Weather";
        if (code === 0) return "Clear";
        if (code <= 3) return "Cloudy";
        if (code <= 48) return "Fog";
        if (code <= 67) return "Rain";
        if (code <= 77) return "Snow";
        if (code <= 82) return "Showers";
        if (code <= 86) return "Snow";
        return "Storm";
    }

    ScrollView {
        id: scroll
        anchors.fill: parent
        clip: true
        contentWidth: availableWidth
        GridLayout {
            width: scroll.availableWidth
            columns: root.columns
            columnSpacing: 12
            rowSpacing: 12
            Repeater {
                model: Store.config.dashboard.modules
                delegate: Tile {
                    id: tile
                    required property string modelData
                    required property int index
                    readonly property bool heroRow: Store.slimeTheme && (tile.modelData === "media" || tile.modelData === "controls")
                    Layout.columnSpan: root.cardSpan(tile.modelData)
                    Layout.fillWidth: true
                    Layout.preferredHeight: (Store.editWidgets
                        ? (heroRow ? 228 : 216)
                        : (Store.slimeTheme ? (heroRow ? 196 : 170) : 174))
                        + (tile.modelData === "system" ? Math.max(0, (Store.state.gpus || []).length - 1) * 28 : 0)
                    glowing: Store.slimeTheme && tile.modelData === "media" && Store.state.media && Store.state.media.status === "Playing"
                    clip: true

                    SlimeMediaWave {
                        anchors.fill: parent
                        visible: Store.slimeTheme && tile.modelData === "media"
                        active: Store.expanded && Store.panel === "home"
                        cornerRadius: tile.radius
                    }

                    ColumnLayout {
                        anchors.fill: parent
                        anchors.margins: Store.slimeTheme ? 16 : 16
                        spacing: 9
                        RowLayout {
                            visible: Store.editWidgets
                            IsleText { text: Store.pretty(tile.modelData); Layout.fillWidth: true; color: Store.muted }
                            IsleButton { text: "‹"; hint: "Move earlier"; onClicked: Store.reorder("dashboard.modules", tile.index, -1) }
                            IsleButton { text: "›"; hint: "Move later"; onClicked: Store.reorder("dashboard.modules", tile.index, 1) }
                            IsleButton {
                                text: "↔"; hint: "Change card span"
                                onClicked: {
                                    let sizes = Object.assign({}, Store.config.dashboard.sizes);
                                    sizes[tile.modelData] = sizes[tile.modelData] % 4 + 1;
                                    Store.set("dashboard.sizes", sizes);
                                }
                            }
                        }
                        Loader {
                            Layout.fillWidth: true
                            Layout.fillHeight: true
                            sourceComponent: tile.modelData === "user" ? userCard
                                : tile.modelData === "date" ? dateCard
                                : tile.modelData === "system" ? systemCard
                                : tile.modelData === "media" ? mediaCard
                                : controlsCard
                        }
                    }
                }
            }
            IsleText {
                visible: Store.config.dashboard.modules.length === 0
                text: "No widgets enabled. Open Modules to add some."
                Layout.columnSpan: root.columns
                Layout.fillWidth: true
                wrapMode: Text.WordWrap
            }
        }
    }

    // ---- PROFILE CARD ----
    Component {
        id: userCard
        Item {
            // Slime centered glowing avatar card (Option A)
            ColumnLayout {
                visible: Store.slimeTheme
                anchors.centerIn: parent
                spacing: 6
                Item {
                    Layout.alignment: Qt.AlignHCenter
                    Layout.preferredWidth: 76
                    Layout.preferredHeight: 76
                    Rectangle {
                        visible: Store.glassEffect
                        anchors.centerIn: parent
                        width: 78; height: 78; radius: 39
                        color: "transparent"
                        border.width: 4
                        border.color: Qt.alpha(Store.accent, 0.16)
                    }
                    Rectangle {
                        anchors.centerIn: parent
                        width: 70; height: 70; radius: 35
                        color: Qt.alpha(Store.accent, 0.15)
                        border.width: 2
                        border.color: Qt.alpha(Store.accent, 0.78)
                    }
                    ProfileAvatar {
                        anchors.centerIn: parent
                        width: 60; height: 60
                        imageSource: Store.state.avatar || ""
                        initials: Store.state.user ? Store.state.user[0].toUpperCase() : "◈"
                        onClicked: Store.send({op: "profile-select"})
                    }
                }
                IsleText { text: Store.state.user || "gooba"; font.pixelSize: 19; font.bold: true; Layout.alignment: Qt.AlignHCenter }
                IsleText { text: "Hyprland"; font.pixelSize: 11; color: Store.accent; Layout.alignment: Qt.AlignHCenter }
            }

            // Legacy horizontal profile card
            RowLayout {
                visible: !Store.slimeTheme
                anchors.fill: parent
                spacing: 16
                ProfileAvatar {
                    Layout.preferredWidth: 64; Layout.preferredHeight: 64
                    imageSource: Store.state.avatar || ""
                    initials: Store.state.user ? Store.state.user[0].toUpperCase() : "◈"
                    onClicked: Store.send({op: "profile-select"})
                }
                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 5
                    IsleText { text: Store.now.getHours() < 12 ? "Good morning," : "Welcome back,"; color: Store.muted; Layout.fillWidth: true }
                    IsleText { text: Store.state.user || "Your desktop"; font.pixelSize: 24; font.bold: true; Layout.fillWidth: true }
                    IsleText { text: "Arch · Hyprland"; color: Store.accent; Layout.fillWidth: true }
                }
            }
        }
    }

    // ---- FUSED CALENDAR + WEATHER CARD (Option A Borderless Editorial) ----
    Component {
        id: dateCard
        Item {
            id: dc
            readonly property var wCur: (Store.weather && Store.weather.current) ? Store.weather.current : null
            readonly property var wDaily: (Store.weather && Store.weather.daily) ? Store.weather.daily : null
            readonly property string wUnit: (Store.weather && Store.weather.unit) ? Store.weather.unit : "°"
            readonly property string tempText: wCur && wCur.temperature_2m !== undefined ? (Math.round(wCur.temperature_2m) + wUnit) : "—"
            readonly property string condText: wCur ? root.weatherCondition(wCur.weather_code) : (Store.weatherLoading ? "Updating…" : "Weather")
            readonly property string hiLoText: (wDaily && wDaily.temperature_2m_max && wDaily.temperature_2m_max.length)
                ? (Math.round(wDaily.temperature_2m_min[0]) + "° / " + Math.round(wDaily.temperature_2m_max[0]) + "°") : ""
            readonly property bool splitWide: dc.width >= 320

            // Option A: Clean borderless stacked editorial layout (default 1/3 width)
            ColumnLayout {
                visible: Store.slimeTheme && !dc.splitWide
                anchors.fill: parent
                spacing: 2

                // Top clickable weather strip (no harsh box, gentle hover pill only)
                Item {
                    Layout.fillWidth: true
                    Layout.preferredHeight: 34
                    Rectangle {
                        anchors.centerIn: parent
                        width: Math.min(parent.width, weatherRow.implicitWidth + 20)
                        height: 30
                        radius: 15
                        color: wHitA.containsMouse ? Qt.alpha(Store.accent, 0.16) : "transparent"
                        Behavior on color { ColorAnimation { duration: Store.motion ? 110 : 0 } }
                    }
                    MouseArea { id: wHitA; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: Store.open("weather") }
                    IsleToolTip { visible: wHitA.containsMouse; text: "Open Weather" }
                    RowLayout {
                        id: weatherRow
                        anchors.centerIn: parent
                        spacing: 6
                        Item {
                            Layout.preferredWidth: 22; Layout.preferredHeight: 22
                            Rectangle {
                                visible: Store.glassEffect
                                anchors.centerIn: parent
                                width: 22; height: 22; radius: 11
                                color: Qt.alpha(Store.accent, 0.16)
                            }
                            IsleIcon { anchors.centerIn: parent; name: "weather"; color: Store.accent; width: 17; height: 17 }
                        }
                        IsleText { text: dc.tempText; font.pixelSize: 15; font.bold: true; color: Store.ink }
                        IsleText { text: "· " + dc.condText; font.pixelSize: 13; color: Store.muted; elide: Text.ElideRight; Layout.maximumWidth: Math.max(40, dc.width - 96) }
                    }
                }

                // Main clickable Calendar date centerpiece (clean, airy, borderless)
                Item {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    Rectangle {
                        anchors.centerIn: parent
                        width: Math.min(parent.width, 134)
                        height: Math.min(parent.height, 92)
                        radius: 18
                        color: cHitA.containsMouse ? Qt.alpha(Store.accent, 0.11) : "transparent"
                        Behavior on color { ColorAnimation { duration: Store.motion ? 110 : 0 } }
                    }
                    MouseArea { id: cHitA; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: Store.open("calendar") }
                    IsleToolTip { visible: cHitA.containsMouse; text: "Open Calendar" }
                    ColumnLayout {
                        anchors.centerIn: parent
                        spacing: 0
                        IsleText {
                            text: Qt.formatDate(Store.now, "dd")
                            font.pixelSize: 52
                            font.bold: true
                            color: cHitA.containsMouse ? Qt.lighter(Store.accent, 1.12) : Store.accent
                            Layout.alignment: Qt.AlignHCenter
                            Behavior on color { ColorAnimation { duration: Store.motion ? 110 : 0 } }
                        }
                        IsleText {
                            text: Qt.formatDate(Store.now, "MMM · ddd")
                            font.pixelSize: 13
                            color: Store.muted
                            Layout.alignment: Qt.AlignHCenter
                        }
                    }
                }
            }

            // Responsive wide mode if user widens Date card in widget edit mode (clean hairline split)
            RowLayout {
                visible: Store.slimeTheme && dc.splitWide
                anchors.fill: parent
                spacing: 0

                Item {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    Rectangle {
                        anchors.fill: parent; anchors.margins: 4; radius: 14
                        color: cHitW.containsMouse ? Qt.alpha(Store.accent, 0.12) : "transparent"
                        Behavior on color { ColorAnimation { duration: Store.motion ? 110 : 0 } }
                    }
                    MouseArea { id: cHitW; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: Store.open("calendar") }
                    IsleToolTip { visible: cHitW.containsMouse; text: "Open Calendar" }
                    ColumnLayout {
                        anchors.centerIn: parent; spacing: 0
                        IsleText { text: Qt.formatDate(Store.now, "dd"); font.pixelSize: 54; font.bold: true; color: Store.accent; Layout.alignment: Qt.AlignHCenter }
                        IsleText { text: Qt.formatDate(Store.now, "MMM · ddd"); font.pixelSize: 13; color: Store.muted; Layout.alignment: Qt.AlignHCenter }
                    }
                }

                Rectangle {
                    Layout.preferredWidth: 1
                    Layout.fillHeight: true
                    Layout.topMargin: 16
                    Layout.bottomMargin: 16
                    color: Qt.alpha(Store.accent, 0.22)
                }

                Item {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    Rectangle {
                        anchors.fill: parent; anchors.margins: 4; radius: 14
                        color: wHitW.containsMouse ? Qt.alpha(Store.accent, 0.12) : "transparent"
                        Behavior on color { ColorAnimation { duration: Store.motion ? 110 : 0 } }
                    }
                    MouseArea { id: wHitW; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: Store.open("weather") }
                    IsleToolTip { visible: wHitW.containsMouse; text: "Open Weather" }
                    ColumnLayout {
                        anchors.centerIn: parent; spacing: 4
                        RowLayout {
                            Layout.alignment: Qt.AlignHCenter; spacing: 10
                            Item {
                                Layout.preferredWidth: 38; Layout.preferredHeight: 38
                                Rectangle { visible: Store.glassEffect; anchors.centerIn: parent; width: 38; height: 38; radius: 19; color: Qt.alpha(Store.accent, 0.16) }
                                IsleIcon { anchors.centerIn: parent; name: "weather"; color: Store.accent; width: 24; height: 24 }
                            }
                            IsleText { text: dc.tempText; font.pixelSize: 32; font.bold: true; color: Store.ink }
                        }
                        IsleText {
                            text: dc.hiLoText ? (dc.condText + " · " + dc.hiLoText) : dc.condText
                            font.pixelSize: 12; color: Store.muted; Layout.alignment: Qt.AlignHCenter
                            elide: Text.ElideRight; Layout.maximumWidth: Math.max(80, dc.width / 2 - 20)
                        }
                    }
                }
            }

            // Legacy Date Card
            Item {
                visible: !Store.slimeTheme
                anchors.fill: parent
                HoverHandler { id: dateHover }
                MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: Store.open("calendar") }
                IsleToolTip { visible: dateHover.hovered; text: "Open calendar" }
                ColumnLayout {
                    anchors.centerIn: parent; spacing: 0
                    IsleText { text: Qt.formatDate(Store.now, "dddd"); color: Store.muted; Layout.alignment: Qt.AlignHCenter }
                    IsleText { text: Qt.formatDate(Store.now, "dd"); font.pixelSize: 54; font.bold: true; color: Store.accent; Layout.alignment: Qt.AlignHCenter }
                    IsleText { text: Qt.formatDate(Store.now, "MMMM"); Layout.alignment: Qt.AlignHCenter }
                }
            }
        }
    }

    // ---- SYSTEM TELEMETRY CARD ----
    Component {
        id: systemCard
        Item {
            HoverHandler { id: sysHover }
            MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: Store.open("usage") }
            IsleToolTip { visible: sysHover.hovered; text: "Usage graphs" }
            ColumnLayout {
                anchors.verticalCenter: parent.verticalCenter
                anchors.left: parent.left
                anchors.right: parent.right
                spacing: Store.slimeTheme ? 14 : 8
                Repeater {
                    model: [{icon: "cpu", name: "CPU", value: Store.state.cpu}, {icon: "memory", name: "RAM", value: Store.state.memory}].concat(
                        (Store.state.gpus || []).length
                            ? Store.state.gpus.map(g => ({icon: "gpu", name: g.name, label: "GPU" + (Store.state.gpus.length > 1 ? " " + g.id.replace("card", "") : ""), value: g.usage}))
                            : [{icon: "gpu", name: "GPU telemetry unavailable", label: "GPU", value: null}])
                    delegate: RowLayout {
                        required property var modelData
                        Layout.fillWidth: true
                        spacing: 8
                        Item {
                            Layout.preferredWidth: 22; Layout.preferredHeight: 24
                            IsleIcon { anchors.centerIn: parent; width: 20; height: 20; name: modelData.icon; color: Store.muted }
                            Accessible.name: modelData.name
                        }
                        IsleText { text: modelData.label || modelData.name; font.pixelSize: 11; Layout.preferredWidth: 34; color: Store.muted }
                        Rectangle {
                            Layout.fillWidth: true
                            height: Store.slimeTheme ? 6 : 5
                            radius: 3
                            color: Qt.alpha(Store.colors.border, Store.slimeTheme ? 0.55 : 1)
                            Rectangle {
                                visible: Store.slimeTheme && Store.glassEffect
                                x: -1; y: -1.5
                                width: Math.max(0, parent.width * Math.max(0, Math.min(100, modelData.value || 0)) / 100 + 2)
                                height: parent.height + 3
                                radius: 4
                                color: Qt.alpha(Store.accent, 0.28)
                            }
                            Rectangle {
                                width: parent.width * Math.max(0, Math.min(100, modelData.value || 0)) / 100
                                height: parent.height
                                radius: 3
                                color: Store.accent
                            }
                        }
                        IsleText {
                            text: modelData.value === null || modelData.value === undefined ? "—" : modelData.value + "%"
                            font.pixelSize: 12
                            Layout.preferredWidth: 36
                            horizontalAlignment: Text.AlignRight
                            Accessible.name: modelData.name + " " + text
                        }
                    }
                }
            }
        }
    }

    // ---- HERO MEDIA CARD (Option A Wide Showcase) ----
    Component {
        id: mediaCard
        RowLayout {
            spacing: Store.slimeTheme ? 18 : 16
            Rectangle {
                Layout.alignment: Qt.AlignVCenter
                Layout.preferredWidth: Store.slimeTheme ? 126 : 100
                Layout.preferredHeight: Store.slimeTheme ? 126 : 110
                radius: Store.slimeTheme ? 18 : 12
                color: Qt.alpha(Store.accent, 0.14)
                clip: true
                border.width: Store.slimeTheme ? 1 : 0
                border.color: Qt.alpha(Store.accent, 0.42)
                IsleIcon { anchors.centerIn: parent; name: "media"; color: Store.accent; width: 44; height: 44 }
                Image { anchors.fill: parent; source: Store.state.media.art || ""; fillMode: Image.PreserveAspectCrop; asynchronous: true; visible: status === Image.Ready }
            }
            ColumnLayout {
                Layout.fillWidth: true
                Layout.alignment: Qt.AlignVCenter
                spacing: Store.slimeTheme ? 5 : 4
                IsleText {
                    text: "NOW PLAYING"
                    font.pixelSize: 10
                    font.bold: Store.slimeTheme
                    font.letterSpacing: Store.slimeTheme ? 0.9 : 0
                    color: Store.muted
                    Layout.fillWidth: true
                }
                IsleText {
                    text: Store.state.media.title
                    font.pixelSize: Store.slimeTheme ? 21 : 20
                    font.bold: true
                    Layout.fillWidth: true
                }
                IsleText {
                    text: Store.state.media.artist || "Start a media player"
                    font.pixelSize: 13
                    color: Store.muted
                    Layout.fillWidth: true
                }
                Range {
                    Layout.fillWidth: true
                    Layout.topMargin: Store.slimeTheme ? 2 : 0
                    visible: (Store.state.media.length || 0) > 0
                    from: 0
                    to: Math.max(1, Store.state.media.length || 1)
                    value: Store.state.media.position || 0
                    onPressedChanged: if (!pressed) Store.send({op: "seek", value: value})
                }
                RowLayout {
                    spacing: Store.slimeTheme ? 8 : 6
                    Layout.topMargin: Store.slimeTheme ? 2 : 0
                    IsleButton {
                        iconName: "previous"
                        hint: "Previous track"
                        pill: Store.slimeTheme
                        subtle: Store.slimeTheme
                        implicitWidth: Store.slimeTheme ? 36 : 36
                        implicitHeight: Store.slimeTheme ? 36 : 36
                        onClicked: Store.send({op: "media", value: "previous"})
                    }
                    IsleButton {
                        iconName: Store.state.media.status === "Playing" ? "pause" : "play"
                        hint: "Play / pause"
                        selected: true
                        pill: Store.slimeTheme
                        implicitWidth: Store.slimeTheme ? 44 : 36
                        implicitHeight: Store.slimeTheme ? 38 : 36
                        onClicked: Store.send({op: "media", value: "play-pause"})
                    }
                    IsleButton {
                        iconName: "next"
                        hint: "Next track"
                        pill: Store.slimeTheme
                        subtle: Store.slimeTheme
                        implicitWidth: Store.slimeTheme ? 36 : 36
                        implicitHeight: Store.slimeTheme ? 36 : 36
                        onClicked: Store.send({op: "media", value: "next"})
                    }
                }
            }
        }
    }

    // ---- CONTROLS CARD (Option A Pill Toggles + Volume Slider & Audio Mixer) ----
    Component {
        id: controlsCard
        Item {
            // Slime Option A layout: 3 glowing pill toggles (Wi-Fi, Bluetooth, Game Mode) + Volume bar & mixer
            ColumnLayout {
                visible: Store.slimeTheme
                anchors.fill: parent
                spacing: 12

                Item { Layout.fillHeight: true }

                RowLayout {
                    Layout.fillWidth: true
                    spacing: 8
                    IsleButton {
                        iconName: "network"
                        iconSize: 20
                        pill: true
                        hint: Store.state.wifi ? "Wi-Fi on · Click to toggle" : "Wi-Fi off · Click to toggle"
                        Layout.fillWidth: true
                        implicitHeight: 44
                        selected: !!Store.state.wifi
                        enabled: !!Store.state.networkAvailable
                        onClicked: Store.send({op: "wifi", value: !Store.state.wifi})
                    }
                    IsleButton {
                        iconName: "bluetooth"
                        iconSize: 20
                        pill: true
                        hint: Store.state.bluetooth ? "Bluetooth on · Click to toggle" : "Bluetooth off · Click to toggle"
                        Layout.fillWidth: true
                        implicitHeight: 44
                        selected: !!Store.state.bluetooth
                        enabled: !!Store.state.bluetoothAvailable
                        onClicked: Store.send({op: "bluetooth", value: !Store.state.bluetooth})
                    }
                    IsleButton {
                        iconName: "gamepad"
                        iconSize: 20
                        pill: true
                        hint: Store.config.gaming.enabled ? "Game mode on · Click to toggle" : "Game mode off · Click to toggle"
                        Layout.fillWidth: true
                        implicitHeight: 44
                        selected: Store.config.gaming.enabled
                        onClicked: Store.send({op: "game-mode"})
                    }
                    IsleButton {
                        iconName: "modules"
                        iconSize: 20
                        pill: true
                        hint: Store.config.dock.enabled ? "Dock on · Click to toggle" : "Dock off · Click to toggle"
                        Layout.fillWidth: true
                        implicitHeight: 44
                        selected: !!Store.config.dock.enabled
                        onClicked: Store.set("dock.enabled", !Store.config.dock.enabled)
                    }
                }

                Item { Layout.fillHeight: true }

                RowLayout {
                    Layout.fillWidth: true
                    spacing: 8
                    IsleButton {
                        iconName: "volume"
                        iconSize: 20
                        pill: true
                        subtle: true
                        implicitWidth: 34
                        implicitHeight: 34
                        hint: "Audio mixer"
                        onClicked: Store.open("sound")
                    }
                    Range {
                        Layout.fillWidth: true
                        from: 0; to: 1
                        value: Store.state.volume
                        enabled: !!Store.state.audioAvailable
                        onMoved: Store.send({op: "volume", value: value})
                        Accessible.name: "Volume"
                    }
                }

                Item { Layout.preferredHeight: 4 }
            }

            // Legacy controls card preserved verbatim
            ColumnLayout {
                visible: !Store.slimeTheme
                anchors.fill: parent
                RowLayout {
                    IsleButton { iconName: "network"; hint: "Toggle Wi-Fi"; Layout.fillWidth: true; selected: !!Store.state.wifi; enabled: !!Store.state.networkAvailable; onClicked: Store.send({op: "wifi", value: !Store.state.wifi}) }
                    IsleButton { iconName: "bluetooth"; hint: "Toggle Bluetooth"; selected: !!Store.state.bluetooth; enabled: !!Store.state.bluetoothAvailable; onClicked: Store.send({op: "bluetooth", value: !Store.state.bluetooth}) }
                }
                RowLayout {
                    Layout.fillWidth: true
                    IsleButton { iconName: "cpu"; text: "Game mode"; showText: true; selected: Store.config.gaming.enabled; Layout.fillWidth: true; onClicked: Store.send({op: "game-mode"}) }
                    IsleButton { iconName: "modules"; text: "Dock"; showText: true; selected: !!Store.config.dock.enabled; onClicked: Store.set("dock.enabled", !Store.config.dock.enabled) }
                }
                Range { Layout.fillWidth: true; from: 0; to: 1; value: Store.state.volume; enabled: !!Store.state.audioAvailable; onMoved: Store.send({op: "volume", value: value}); Accessible.name: "Volume" }
                IsleButton { iconName: "volume"; hint: "Audio mixer"; Layout.fillWidth: true; subtle: true; onClicked: Store.open("sound") }
            }
        }
    }
}
