import QtQuick
import QtQuick.Layouts
import QtQuick.Controls.Basic

ScrollView {
    id: root
    clip: true
    contentWidth: availableWidth
    ColumnLayout {
        width: root.availableWidth
        spacing: Store.slimeTheme ? 10 : 10
        RowLayout {
            Layout.fillWidth: true
            spacing: 8
            IsleIcon { visible: Store.slimeTheme; name: "windows"; color: Store.accent; Layout.preferredWidth: 18; Layout.preferredHeight: 18 }
            IsleText { text: "Social"; font.pixelSize: Store.slimeTheme ? 17 : 20; font.bold: true; color: Store.slimeTheme ? Store.ink : Store.accent; Layout.fillWidth: true }
        }
        Repeater {
            model: Store.state.social || [{id: "discord", name: "Discord", installed: false, running: false}, {id: "teams", name: "Microsoft Teams", installed: false, running: false}]
            Tile {
                required property var modelData
                Layout.fillWidth: true
                implicitHeight: Store.slimeTheme ? 62 : 68
                glowing: cardMouse.containsMouse || !!modelData.running
                color: cardMouse.containsMouse
                    ? Qt.alpha(Store.accent, Store.slimeTheme ? 0.20 : 0.14)
                    : Qt.alpha(Store.colors.card, Store.slimeTheme ? 0.72 : 0.82)
                MouseArea { id: cardMouse; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: Store.send({op: "social-open", value: modelData.id}) }
                RowLayout {
                    anchors.fill: parent; anchors.leftMargin: 14; anchors.rightMargin: 14; spacing: 12
                    Rectangle {
                        Layout.preferredWidth: 34; Layout.preferredHeight: 34; radius: Store.slimeTheme ? 12 : 10
                        color: Qt.alpha(Store.accent, modelData.running ? 0.26 : 0.12)
                        IsleIcon { anchors.centerIn: parent; name: "windows"; color: Store.accent; width: 18; height: 18 }
                    }
                    ColumnLayout {
                        Layout.fillWidth: true; spacing: 1
                        IsleText { text: modelData.name; Layout.fillWidth: true; font.bold: true; elide: Text.ElideRight }
                        IsleText { Layout.fillWidth: true; text: modelData.running ? "Running" : modelData.installed ? "Installed" : "Web"; color: modelData.running ? Store.accent : Store.muted; font.pixelSize: 11 }
                    }
                    Item {
                        Layout.preferredWidth: 16; Layout.preferredHeight: 16
                        Rectangle { visible: Store.slimeTheme && !!modelData.running; anchors.centerIn: parent; width: 16; height: 16; radius: 8; color: Qt.alpha(Store.accent, 0.30) }
                        Rectangle { anchors.centerIn: parent; width: 8; height: 8; radius: 4; color: modelData.running ? Store.accent : Store.muted }
                    }
                }
            }
        }
    }
}
