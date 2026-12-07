import QtQuick
import QtQuick.Layouts
import QtQuick.Controls.Basic

ColumnLayout {
    id: root
    spacing: Store.slimeTheme ? 10 : 8
    property bool captureAudio: true
    property bool replayOptionsOpen: false
    property int recSeconds: 0

    Component.onCompleted: Store.send({op: "record-status"})
    Connections {
        target: Store
        function onRecordingChanged() {
            if (!Store.recording.active) root.recSeconds = 0;
        }
    }
    Timer {
        interval: 1000
        repeat: true
        running: Store.recording.active
        onTriggered: root.recSeconds++
    }
    function formatClock(sec) {
        let m = Math.floor(sec / 60);
        let s = sec % 60;
        return (m < 10 ? "0" : "") + m + ":" + (s < 10 ? "0" : "") + s;
    }

    readonly property bool replayBusy: Store.replay.active || Store.replay.starting || Store.replay.stopping
    readonly property string activeMonitorName: Store.slimeTheme ? slimeMonitor.currentText : monitor.currentText

    IsleText { text: Store.message; visible: text !== ""; color: Store.accent; Layout.fillWidth: true; elide: Text.ElideRight; font.pixelSize: 12 }

    // ================= SLIME THEME (Image 07 Game Bar & Capture aesthetic) =================
    ColumnLayout {
        visible: Store.slimeTheme
        Layout.fillWidth: true
        spacing: 10

        // Row of 5 large glowing squircle action tiles (matches 07-slime-panels-utility.jpg)
        RowLayout {
            Layout.fillWidth: true
            spacing: 10

            // 1. Screenshot (Region / Area)
            Tile {
                id: shotTile
                Layout.fillWidth: true
                Layout.minimumWidth: 0
                implicitHeight: 92
                radius: 20
                glowing: shotMouse.containsMouse
                color: shotMouse.containsMouse ? Qt.alpha(Store.accent, 0.22) : Qt.alpha(Store.colors.card, 0.78)
                MouseArea { id: shotMouse; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: Store.send({op: "screenshot"}) }
                ColumnLayout {
                    anchors.centerIn: parent; spacing: 8
                    IsleIcon { name: "camera"; color: shotMouse.containsMouse ? Store.accent : Store.ink; Layout.preferredWidth: 26; Layout.preferredHeight: 26; Layout.alignment: Qt.AlignHCenter }
                    IsleText { text: "Screenshot"; font.pixelSize: 12; color: Store.ink; Layout.alignment: Qt.AlignHCenter }
                }
                IsleToolTip { visible: shotMouse.containsMouse; text: "Capture screenshot region" }
            }

            // 2. Record / Stop (glowing active dot tile)
            Tile {
                id: recTile
                readonly property bool canRecord: !Store.replay.active && !Store.replay.starting && !Store.recording.stopping && (Store.recording.active || Store.recording.available)
                readonly property bool activeRec: Store.recording.active
                Layout.fillWidth: true
                Layout.minimumWidth: 0
                implicitHeight: 92
                radius: 20
                opacity: canRecord ? 1 : 0.42
                glowing: activeRec || recMouse.containsMouse
                color: activeRec ? Qt.alpha(Store.accent, 0.30) : (recMouse.containsMouse ? Qt.alpha(Store.accent, 0.20) : Qt.alpha(Store.colors.card, 0.78))
                border.color: activeRec ? Store.accent : (recMouse.containsMouse ? Qt.alpha(Store.accent, 0.65) : Qt.alpha(Store.accent, 0.28))
                MouseArea {
                    id: recMouse; anchors.fill: parent; hoverEnabled: true; enabled: recTile.canRecord
                    cursorShape: Qt.PointingHandCursor
                    onClicked: Store.send(Store.recording.active ? {op: "record-stop"} : {op: "record-start", monitor: root.activeMonitorName, audio: root.captureAudio})
                }
                ColumnLayout {
                    anchors.centerIn: parent; spacing: 8
                    Item {
                        Layout.preferredWidth: 28; Layout.preferredHeight: 28; Layout.alignment: Qt.AlignHCenter
                        Rectangle {
                            visible: recTile.activeRec
                            anchors.centerIn: parent; width: 28; height: 28; radius: 14
                            color: Qt.alpha(Store.accent, 0.34)
                        }
                        Rectangle {
                            anchors.centerIn: parent
                            width: recTile.activeRec ? 14 : 18
                            height: width
                            radius: recTile.activeRec ? 4 : width / 2
                            color: Store.accent
                            Behavior on radius { NumberAnimation { duration: Store.motion ? 140 : 0 } }
                        }
                    }
                    IsleText { text: Store.recording.stopping ? "Saving…" : (recTile.activeRec ? "Stop" : "Record"); font.pixelSize: 12; font.bold: recTile.activeRec; color: recTile.activeRec ? Store.accent : Store.ink; Layout.alignment: Qt.AlignHCenter }
                }
                IsleToolTip { visible: recMouse.containsMouse; text: recTile.activeRec ? "Stop recording & save" : "Start screen recording" }
            }

            // 3. Instant Replay Toggle
            Tile {
                id: repTile
                readonly property bool canReplay: !Store.replay.starting && !Store.replay.stopping && !Store.recording.active && Store.replay.available && !!root.activeMonitorName
                Layout.fillWidth: true
                Layout.minimumWidth: 0
                implicitHeight: 92
                radius: 20
                opacity: canReplay ? 1 : 0.42
                glowing: root.replayBusy || repMouse.containsMouse
                color: root.replayBusy ? Qt.alpha(Store.accent, 0.28) : (repMouse.containsMouse ? Qt.alpha(Store.accent, 0.18) : Qt.alpha(Store.colors.card, 0.78))
                MouseArea {
                    id: repMouse; anchors.fill: parent; hoverEnabled: true; enabled: repTile.canReplay
                    cursorShape: Qt.PointingHandCursor
                    onClicked: Store.send(root.replayBusy ? {op: "replay-stop"} : {op: "replay-start", monitor: root.activeMonitorName})
                }
                ColumnLayout {
                    anchors.centerIn: parent; spacing: 8
                    IsleIcon { name: "reboot"; color: root.replayBusy ? Store.accent : (repMouse.containsMouse ? Store.accent : Store.ink); Layout.preferredWidth: 26; Layout.preferredHeight: 26; Layout.alignment: Qt.AlignHCenter }
                    IsleText { text: Store.replay.starting ? "Starting…" : (root.replayBusy ? "Replay On" : "Replay"); font.pixelSize: 12; font.bold: root.replayBusy; color: root.replayBusy ? Store.accent : Store.ink; Layout.alignment: Qt.AlignHCenter }
                }
                IsleToolTip { visible: repMouse.containsMouse; text: root.replayBusy ? "Turn off Instant Replay" : "Enable Instant Replay (" + Store.config.replay.seconds + "s)" }
            }

            // 4. Save Replay Clip
            Tile {
                id: clipTile
                readonly property bool canSave: Store.replay.active && !Store.replay.saving && !Store.replay.stopping
                Layout.fillWidth: true
                Layout.minimumWidth: 0
                implicitHeight: 92
                radius: 20
                opacity: canSave ? 1 : 0.42
                glowing: canSave && clipMouse.containsMouse
                color: (canSave && clipMouse.containsMouse) ? Qt.alpha(Store.accent, 0.24) : Qt.alpha(Store.colors.card, 0.78)
                MouseArea {
                    id: clipMouse; anchors.fill: parent; hoverEnabled: true; enabled: clipTile.canSave
                    cursorShape: Qt.PointingHandCursor
                    onClicked: Store.send({op: "replay-save"})
                }
                ColumnLayout {
                    anchors.centerIn: parent; spacing: 8
                    IsleIcon { name: "save"; color: clipTile.canSave ? Store.accent : Store.muted; Layout.preferredWidth: 26; Layout.preferredHeight: 26; Layout.alignment: Qt.AlignHCenter }
                    IsleText { text: Store.replay.saving ? "Saving…" : "Save Clip"; font.pixelSize: 12; color: clipTile.canSave ? Store.ink : Store.muted; Layout.alignment: Qt.AlignHCenter }
                }
                IsleToolTip { visible: clipMouse.containsMouse; text: "Save recent gameplay · Super+Alt+R" }
            }

            // 5. Game Mode
            Tile {
                id: gameTile
                readonly property bool gmOn: !!Store.config.gaming.enabled
                Layout.fillWidth: true
                Layout.minimumWidth: 0
                implicitHeight: 92
                radius: 20
                glowing: gmOn || gmMouse.containsMouse
                color: gmOn ? Qt.alpha(Store.accent, 0.28) : (gmMouse.containsMouse ? Qt.alpha(Store.accent, 0.18) : Qt.alpha(Store.colors.card, 0.78))
                MouseArea { id: gmMouse; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: Store.send({op: "game-mode"}) }
                ColumnLayout {
                    anchors.centerIn: parent; spacing: 8
                    IsleIcon { name: "cpu"; color: gameTile.gmOn ? Store.accent : (gmMouse.containsMouse ? Store.accent : Store.ink); Layout.preferredWidth: 26; Layout.preferredHeight: 26; Layout.alignment: Qt.AlignHCenter }
                    IsleText { text: gameTile.gmOn ? "Game On" : "Game Mode"; font.pixelSize: 12; font.bold: gameTile.gmOn; color: gameTile.gmOn ? Store.accent : Store.ink; Layout.alignment: Qt.AlignHCenter }
                }
                IsleToolTip { visible: gmMouse.containsMouse; text: "Toggle Game Mode (pauses live wallpapers & effects)" }
            }
        }

        // Sleek compact status + controls pill strip (matches bottom status pill in Image 07)
        Tile {
            Layout.fillWidth: true
            implicitHeight: 46
            radius: 16
            glowing: Store.recording.active || Store.replay.active
            RowLayout {
                anchors.fill: parent
                anchors.leftMargin: 14
                anchors.rightMargin: 10
                spacing: 8

                // Live REC / Replay indicator dot + timer
                Rectangle {
                    width: 8; height: 8; radius: 4
                    color: (Store.recording.active || Store.replay.active) ? Store.accent : Store.muted
                }
                IsleText {
                    text: Store.recording.active
                        ? "REC " + root.formatClock(root.recSeconds)
                        : Store.replay.active
                            ? "REPLAY · " + Store.replay.seconds + "s (~" + Store.replay.estimatedBufferMiB + " MiB)"
                            : "Ready"
                    font.pixelSize: 12
                    font.bold: Store.recording.active || Store.replay.active
                    color: (Store.recording.active || Store.replay.active) ? Store.accent : Store.muted
                }

                Item { Layout.fillWidth: true }

                // Monitor picker
                IsleCombo {
                    id: slimeMonitor
                    Layout.preferredWidth: 120
                    implicitHeight: 30
                    model: Store.screenNames
                    currentIndex: Math.max(0, Store.screenNames.indexOf(Store.dashboardMonitor))
                    enabled: !Store.recording.active && !Store.replay.active && !Store.replay.starting
                    palette.button: Store.colors.card; palette.buttonText: Store.ink; palette.text: Store.ink; palette.base: Store.colors.card
                }

                // System audio toggle icon button
                IsleButton {
                    iconName: "volume"
                    iconSize: 16
                    implicitWidth: 32; implicitHeight: 30
                    selected: root.captureAudio
                    subtle: !root.captureAudio
                    enabled: !Store.recording.active
                    hint: root.captureAudio ? "System audio: On (click to mute)" : "System audio: Off"
                    onClicked: root.captureAudio = !root.captureAudio
                }

                // Expand/collapse Replay quality & buffer options
                IsleButton {
                    iconName: "settings"
                    iconSize: 16
                    implicitWidth: 32; implicitHeight: 30
                    selected: root.replayOptionsOpen
                    subtle: !root.replayOptionsOpen
                    hint: "Replay buffer & quality options"
                    onClicked: root.replayOptionsOpen = !root.replayOptionsOpen
                }

                // Close Game Overlay
                IsleButton {
                    iconName: "close"
                    iconSize: 15
                    implicitWidth: 32; implicitHeight: 30
                    subtle: true
                    hint: "Close · Super+G"
                    onClicked: Store.close()
                }
            }
        }

        // Clean expandable Replay configuration strip (buffer seconds, profile, replay audio)
        ReplayControls {
            visible: root.replayOptionsOpen || !!Store.replay.error || !Store.replay.available
            Layout.fillWidth: true
            monitor: slimeMonitor.currentText
            compactSlime: true
        }
    }

    // ================= LEGACY THEME =================
    ColumnLayout {
        visible: !Store.slimeTheme
        Layout.fillWidth: true
        spacing: 8
        RowLayout {
            Layout.fillWidth: true
            IsleText { text: "Game bar"; font.pixelSize: 20; Layout.fillWidth: true }
            IsleText { text: Store.recording.active ? "● Recording" : "Capture & controls"; color: Store.accent }
            IsleButton { iconName: "close"; hint: "Close · Super+G"; onClicked: Store.close() }
        }
        RowLayout {
            IsleCombo { id: monitor; Layout.fillWidth: true; model: Store.screenNames; currentIndex: Math.max(0, Store.screenNames.indexOf(Store.dashboardMonitor)); enabled: !Store.recording.active && !Store.replay.active && !Store.replay.starting }
            CheckBox { id: audio; text: "System audio"; checked: true; palette.windowText: Store.ink; palette.highlight: Store.accent }
            IsleButton { iconName: Store.recording.active ? "stop" : "record"; text: Store.recording.active ? "Stop recording" : "Record"; showText: true; enabled: !Store.replay.active && !Store.replay.starting && !Store.recording.stopping && Store.recording.available; onClicked: Store.send(Store.recording.active ? {op: "record-stop"} : {op: "record-start", monitor: monitor.currentText, audio: audio.checked}) }
            IsleButton { iconName: "camera"; text: "Screenshot"; showText: true; onClicked: Store.send({op: "screenshot"}) }
            IsleButton { iconName: "cpu"; text: "Game mode"; showText: true; selected: Store.config.gaming.enabled; onClicked: Store.send({op: "game-mode"}) }
        }
        ReplayControls { Layout.fillWidth: true; monitor: monitor.currentText }
    }
}
