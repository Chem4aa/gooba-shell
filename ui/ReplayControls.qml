import QtQuick
import QtQuick.Layouts

ColumnLayout {
    id: root
    spacing: 6
    property string monitor: ""
    property bool compactSlime: false
    readonly property bool busy: Store.replay.active || Store.replay.starting || Store.replay.stopping
    Component.onCompleted: Store.send({op: "replay-status"})

    // Compact Slime configuration strip (used under CaptureBar's 5 action tiles)
    Tile {
        visible: Store.slimeTheme && root.compactSlime
        Layout.fillWidth: true
        implicitHeight: 46
        radius: 16
        RowLayout {
            anchors.fill: parent
            anchors.leftMargin: 12
            anchors.rightMargin: 10
            spacing: 8
            IsleIcon { name: "reboot"; color: Store.accent; Layout.preferredWidth: 16; Layout.preferredHeight: 16 }
            IsleText { text: "Replay"; font.pixelSize: 12; font.bold: true; color: Store.muted }
            IsleCombo {
                Layout.preferredWidth: 84; implicitHeight: 30
                model: ["15", "30", "60", "120", "300"]
                currentIndex: model.indexOf(Store.config.replay.seconds)
                displayText: currentText + "s"
                enabled: !root.busy
                onActivated: Store.set("replay.seconds", model[currentIndex])
                palette.button: Store.colors.card; palette.buttonText: Store.ink; palette.text: Store.ink; palette.base: Store.colors.card
            }
            IsleCombo {
                Layout.fillWidth: true; implicitHeight: 30
                model: ["Efficient · 720p30", "Balanced · 1080p30", "Smooth · 1080p60"]
                currentIndex: ["efficient", "balanced", "smooth"].indexOf(Store.config.replay.profile)
                enabled: !root.busy
                onActivated: Store.set("replay.profile", ["efficient", "balanced", "smooth"][currentIndex])
                palette.button: Store.colors.card; palette.buttonText: Store.ink; palette.text: Store.ink; palette.base: Store.colors.card
            }
            IsleButton {
                iconName: "volume"
                iconSize: 15
                implicitWidth: 32; implicitHeight: 30
                hint: "Replay system audio (no microphone)"
                selected: Store.config.replay.audio
                subtle: !Store.config.replay.audio
                enabled: !root.busy
                onClicked: Store.set("replay.audio", !Store.config.replay.audio)
            }
        }
    }

    // Full row (Legacy mode or standalone GameBar)
    RowLayout {
        visible: !(Store.slimeTheme && root.compactSlime)
        Layout.fillWidth: true
        IsleIcon { name: "record"; color: Store.replay.active ? Store.accent : Store.muted; Layout.preferredWidth: 22; Layout.preferredHeight: 22 }
        IsleText { text: Store.replay.starting ? "Starting replay…" : Store.replay.stopping ? "Stopping replay…" : Store.replay.active ? "Replay on · " + Store.replay.monitor : "Instant Replay off"; color: Store.replay.active ? Store.accent : Store.ink }
        IsleCombo { Layout.preferredWidth: 90; model: ["15", "30", "60", "120", "300"]; currentIndex: model.indexOf(Store.config.replay.seconds); enabled: !root.busy; onActivated: Store.set("replay.seconds", currentText) }
        IsleText { text: "seconds"; color: Store.muted; font.pixelSize: 11 }
        IsleCombo { Layout.fillWidth: true; model: ["Efficient · 720p30", "Balanced · 1080p30", "Smooth · 1080p60"]; currentIndex: ["efficient", "balanced", "smooth"].indexOf(Store.config.replay.profile); enabled: !root.busy; onActivated: Store.set("replay.profile", ["efficient", "balanced", "smooth"][currentIndex]) }
        IsleButton { iconName: "volume"; hint: "Capture system audio (no microphone)"; selected: Store.config.replay.audio; enabled: !root.busy; onClicked: Store.set("replay.audio", !Store.config.replay.audio) }
        IsleButton { text: root.busy ? "Turn off" : "Enable replay"; showText: true; selected: root.busy; enabled: !Store.replay.starting && !Store.replay.stopping && !Store.recording.active && Store.replay.available && !!root.monitor; onClicked: Store.send(root.busy ? {op: "replay-stop"} : {op: "replay-start", monitor: root.monitor}) }
        IsleButton { iconName: "save"; text: Store.replay.saving ? "Saving…" : "Save clip"; showText: true; selected: true; enabled: Store.replay.active && !Store.replay.saving && !Store.replay.stopping; hint: "Save recent gameplay · default Super+Alt+R (editable in Shortcuts)"; onClicked: Store.send({op: "replay-save"}) }
    }

    IsleText {
        Layout.fillWidth: true
        visible: !!Store.replay.error || !Store.replay.available || (Store.replay.active && !(Store.slimeTheme && root.compactSlime))
        text: Store.replay.error || (!Store.replay.available ? "GPU Screen Recorder with IPC required." : Store.replay.seconds + "s · ~" + Store.replay.estimatedBufferMiB + " MiB · ~/Videos/Clips")
        color: Store.replay.error ? Store.accent : Store.muted
        font.pixelSize: 11
        elide: Text.ElideRight
    }
}
