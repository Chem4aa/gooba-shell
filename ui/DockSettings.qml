import QtQuick
import QtQuick.Layouts
import QtQuick.Controls.Basic

ColumnLayout {
    id: root
    spacing: 10
    readonly property bool dockOn: !!(Store.config && Store.config.dock && Store.config.dock.enabled)
    readonly property string targetMonitor: (Store.config && Store.config.dock && Store.config.dock.monitor)
        ? Store.config.dock.monitor
        : (Store.mainMonitor || "main monitor")

    Component.onCompleted: Store.send({op: "applications"})

    // Prominent Bottom App Dock toggle card
    Tile {
        Layout.fillWidth: true
        implicitHeight: 68
        border.color: dockHover.hovered ? Store.accent : (root.dockOn ? Qt.alpha(Store.accent, 0.55) : Store.colors.border)
        HoverHandler { id: dockHover }
        MouseArea {
            anchors.fill: parent
            cursorShape: Qt.PointingHandCursor
            enabled: !Store.settingsPending["dock.enabled"]
            onClicked: Store.set("dock.enabled", !root.dockOn)
        }
        RowLayout {
            anchors.fill: parent
            anchors.leftMargin: 14
            anchors.rightMargin: 14
            spacing: 12
            Rectangle {
                Layout.preferredWidth: 36; Layout.preferredHeight: 36; radius: 18
                color: root.dockOn ? Store.accent : Qt.alpha(Store.accent, 0.16)
                IsleIcon {
                    anchors.centerIn: parent; width: 18; height: 18
                    name: "modules"
                    color: root.dockOn ? Store.colors.background : Store.accent
                }
            }
            ColumnLayout {
                Layout.fillWidth: true
                spacing: 2
                IsleText { text: "Bottom App Dock"; font.pixelSize: 15; font.bold: true }
                IsleText {
                    Layout.fillWidth: true
                    font.pixelSize: 11
                    color: root.dockOn ? Store.accent : Store.muted
                    elide: Text.ElideRight
                    text: root.dockOn
                        ? ("Shown on " + root.targetMonitor + (Store.config.dock.autoHide ? " · Auto-hide enabled" : " · Always visible"))
                        : "Hidden · Turn on to show the floating bottom app dock"
                }
            }
            Item {
                Layout.preferredWidth: 46; Layout.preferredHeight: 26
                SlimeToggle {
                    anchors.centerIn: parent
                    visible: Store.slimeTheme
                    checked: root.dockOn
                }
                Rectangle {
                    visible: !Store.slimeTheme
                    anchors.centerIn: parent
                    width: 44; height: 24; radius: 12
                    color: root.dockOn ? Store.accent : Qt.alpha(Store.colors.border, 0.75)
                    Behavior on color { ColorAnimation { duration: Store.motion ? 120 : 0 } }
                    Rectangle {
                        width: 18; height: 18; radius: 9; y: 3
                        x: root.dockOn ? 23 : 3
                        color: root.dockOn ? Store.colors.background : Store.ink
                        Behavior on x { NumberAnimation { duration: Store.motion ? 120 : 0; easing.type: Easing.OutCubic } }
                    }
                }
            }
        }
    }

    IsleText { text: "Pinned apps"; font.pixelSize: 15; font.bold: true }
    Repeater {
        model: Store.config.dock.pins
        delegate: RowLayout {
            required property var modelData
            required property int index
            Layout.fillWidth: true; spacing: 4
            IsleText { text: { let a = Store.applications.find(a => a.id === parent.modelData); return a ? a.title : Store.pretty(parent.modelData); } Layout.fillWidth: true; elide: Text.ElideRight }
            IsleButton { iconName: "up"; iconSize: 15; subtle: true; hint: "Move up"; enabled: parent.index > 0; onClicked: Store.reorder("dock.pins", parent.index, -1) }
            IsleButton { iconName: "forward"; iconSize: 15; subtle: true; hint: "Move down"; enabled: parent.index < Store.config.dock.pins.length - 1; onClicked: Store.reorder("dock.pins", parent.index, 1) }
            IsleButton { iconName: "close"; iconSize: 15; subtle: true; hint: "Unpin"; onClicked: Store.send({op: "dock-pin", value: parent.modelData}) }
        }
    }
    RowLayout {
        IsleCombo { id: apps; model: Store.applications; textRole: "title"; Layout.fillWidth: true; palette.button: Store.colors.card; palette.buttonText: Store.ink; palette.text: Store.ink; palette.base: Store.colors.card; palette.highlight: Store.accent }
        IsleButton { iconName: "plus"; hint: "Pin app"; enabled: apps.currentIndex >= 0 && !Store.config.dock.pins.includes(Store.applications[apps.currentIndex].id); onClicked: Store.send({op: "dock-pin", value: Store.applications[apps.currentIndex].id}) }
    }
}
