import QtQuick
import QtQuick.Controls.Basic

TextField {
    id: control
    color: Store.ink
    placeholderTextColor: Store.muted
    selectionColor: Store.accent
    selectedTextColor: Store.colors.background
    font.family: Store.config.appearance.font
    font.pixelSize: Store.config.appearance.fontSize
    implicitHeight: 38
    leftPadding: 14; rightPadding: 14
    background: Rectangle {
        color: Qt.alpha(Store.colors.card, Store.slimeTheme ? 0.72 : 1)
        radius: Store.slimeTheme ? 14 : 10
        border.width: 1
        border.color: control.activeFocus ? Store.accent : (Store.slimeTheme ? Qt.alpha(Store.accent, 0.26) : Store.colors.border)
        Rectangle {
            visible: Store.slimeTheme && control.activeFocus
            anchors.fill: parent
            anchors.margins: -3
            radius: parent.radius + 3
            color: "transparent"
            border.width: 3
            border.color: Qt.alpha(Store.accent, 0.22)
            z: -1
        }
    }
}
