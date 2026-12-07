import QtQuick
import QtQuick.Layouts
import QtQuick.Controls.Basic

ColumnLayout {
    id: root
    spacing: Store.slimeTheme ? 8 : 10
    property string query: ""
    property string order: "CPU"
    property var pending: null
    readonly property var rows: Store.tasks.filter(t => (t.name + " " + t.pid).toLowerCase().indexOf(query.toLowerCase()) >= 0).slice().sort((a, b) => order === "RAM" ? b.memory - a.memory : order === "Name" ? a.name.localeCompare(b.name) : (b.cpu || 0) - (a.cpu || 0))
    property alias processList: list
    function refreshRows(reset) {
        let y = reset ? 0 : list.contentY - list.originY;
        list.model = root.rows;
        list.forceLayout();
        list.contentY = list.originY + Math.max(0, Math.min(y, Math.max(0, list.contentHeight - list.height)));
    }
    Connections { target: Store; function onTasksChanged() { Qt.callLater(() => root.refreshRows(false)); } }
    onQueryChanged: refreshRows(true)
    onOrderChanged: refreshRows(true)
    Component.onCompleted: { refreshRows(true); Store.send({op: "tasks"}); }
    Timer { interval: 2500; running: Store.expanded && Store.panel === "tasks"; repeat: true; onTriggered: Store.send({op: "tasks"}) }

    RowLayout {
        Layout.fillWidth: true
        spacing: 8
        IsleButton { iconName: "cpu"; hint: "Usage graphs"; subtle: Store.slimeTheme; onClicked: Store.open("usage") }
        IsleIcon { visible: !Store.slimeTheme; name: "tasks"; color: Store.accent; Layout.preferredWidth: 25; Layout.preferredHeight: 25 }
        Field { Layout.fillWidth: true; placeholderText: Store.slimeTheme ? "Filter…" : "Find a process or PID…"; onTextChanged: root.query = text }
        // Compact live CPU & RAM pills in Slime theme (matches 06-slime-panels-tasks-usage.jpg)
        Rectangle {
            visible: Store.slimeTheme
            implicitWidth: cpuPillTxt.implicitWidth + 18; implicitHeight: 34; radius: 12
            color: Qt.alpha(Store.colors.card, 0.78); border.width: 1; border.color: Qt.alpha(Store.accent, 0.28)
            IsleText { id: cpuPillTxt; anchors.centerIn: parent; text: "CPU " + Math.round(Store.state.cpu || 0) + "%"; font.pixelSize: 11; color: Store.accent; font.bold: true }
        }
        Rectangle {
            visible: Store.slimeTheme
            implicitWidth: ramPillTxt.implicitWidth + 18; implicitHeight: 34; radius: 12
            color: Qt.alpha(Store.colors.card, 0.78); border.width: 1; border.color: Qt.alpha(Store.accent, 0.28)
            IsleText { id: ramPillTxt; anchors.centerIn: parent; text: "RAM " + Math.round(Store.state.memory || 0) + "%"; font.pixelSize: 11; color: Store.accent; font.bold: true }
        }
        IsleCombo { model: ["CPU", "RAM", "Name"]; onActivated: root.order = model[currentIndex]; palette.button: Store.colors.card; palette.buttonText: Store.ink; palette.text: Store.ink; palette.base: Store.colors.card }
        IsleButton { iconName: "reboot"; subtle: Store.slimeTheme; hint: "Refresh processes"; onClicked: Store.send({op: "tasks"}) }
    }

    RowLayout {
        visible: !Store.slimeTheme
        Layout.fillWidth: true
        IsleText { text: root.rows.length + " processes"; color: Store.muted; font.pixelSize: 11; Layout.fillWidth: true }
    }
    RowLayout {
        visible: !Store.slimeTheme
        Layout.fillWidth: true
        IsleText { text: "Process / PID"; Layout.fillWidth: true; color: Store.muted }
        IsleText { text: "CPU"; Layout.preferredWidth: 64; color: Store.muted }
        IsleText { text: "RAM"; Layout.preferredWidth: 70; color: Store.muted }
        Item { Layout.preferredWidth: 38 }
    }

    ListView {
        id: list
        Layout.fillWidth: true
        Layout.fillHeight: true
        clip: true
        spacing: Store.slimeTheme ? 6 : 5
        model: []
        delegate: Tile {
            id: rowTile
            required property var modelData
            width: list.width
            implicitHeight: Store.slimeTheme ? 48 : 56
            glowing: rowHover.hovered
            color: (Store.slimeTheme && rowHover.hovered)
                ? Qt.alpha(Store.accent, 0.18)
                : Qt.alpha(Store.colors.card, Store.slimeTheme ? 0.62 : 0.82)
            HoverHandler { id: rowHover }
            IsleToolTip { visible: Store.slimeTheme && rowHover.hovered; text: "PID " + modelData.pid + " · " + modelData.state }

            RowLayout {
                anchors.fill: parent
                anchors.leftMargin: 12; anchors.rightMargin: 10
                spacing: 10
                IsleIcon { name: "tasks"; color: rowHover.hovered ? Store.accent : Store.muted; Layout.preferredWidth: 18; Layout.preferredHeight: 18 }
                ColumnLayout {
                    Layout.fillWidth: true; spacing: 1
                    IsleText { text: modelData.name; Layout.fillWidth: true; font.bold: true; elide: Text.ElideRight }
                    IsleText { visible: !Store.slimeTheme; text: "PID " + modelData.pid + " · " + modelData.state; Layout.fillWidth: true; font.pixelSize: 10; color: Store.muted }
                }
                // Glowing slim usage bar in Slime mode
                Rectangle {
                    visible: Store.slimeTheme
                    Layout.preferredWidth: 78; height: 5; radius: 2.5
                    color: Qt.alpha(Store.colors.border, 0.55)
                    Rectangle {
                        x: -1; y: -1.5
                        width: Math.max(0, parent.width * Math.max(0, Math.min(100, modelData.cpu || 0)) / 100 + 2)
                        height: parent.height + 3; radius: 4
                        color: Qt.alpha(Store.accent, 0.3)
                    }
                    Rectangle {
                        width: parent.width * Math.max(0, Math.min(100, modelData.cpu || 0)) / 100
                        height: parent.height; radius: 2.5; color: Store.accent
                    }
                }
                IsleText { text: modelData.cpu === null ? "—" : modelData.cpu + "%"; Layout.preferredWidth: 50; horizontalAlignment: Text.AlignRight; color: Store.slimeTheme ? Store.muted : Store.ink; font.pixelSize: Store.slimeTheme ? 12 : Store.config.appearance.fontSize }
                IsleText { text: (modelData.memory / 1048576).toFixed(0) + " MiB"; Layout.preferredWidth: 68; horizontalAlignment: Text.AlignRight; color: Store.slimeTheme ? Store.muted : Store.ink; font.pixelSize: Store.slimeTheme ? 12 : Store.config.appearance.fontSize }
                IsleButton {
                    iconName: "close"
                    iconSize: 15
                    subtle: Store.slimeTheme
                    hint: "End process"
                    enabled: modelData.canEnd
                    opacity: (!Store.slimeTheme || rowHover.hovered) ? 1 : 0.38
                    Layout.preferredWidth: 32; Layout.preferredHeight: 32
                    onClicked: root.pending = modelData
                }
            }
        }
        IsleText { anchors.centerIn: parent; visible: list.count === 0; text: "No processes to show"; color: Store.muted }
    }

    Tile {
        visible: root.pending !== null
        glowing: true
        Layout.fillWidth: true
        implicitHeight: 88
        ColumnLayout {
            anchors.fill: parent; anchors.margins: 10
            IsleText { text: root.pending ? "End " + root.pending.name + " (PID " + root.pending.pid + ")? Unsaved work may be lost." : ""; Layout.fillWidth: true; wrapMode: Text.WordWrap }
            RowLayout {
                IsleButton { text: "End process"; iconName: "close"; showText: true; selected: true; onClicked: { Store.send({op: "task-end", pid: root.pending.pid, start: root.pending.start, confirmed: true}); root.pending = null; } }
                IsleButton { text: "Cancel"; subtle: true; onClicked: root.pending = null }
            }
        }
    }
}
