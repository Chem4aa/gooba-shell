import QtQuick
import QtQuick.Controls.Basic

Slider {
    id: control
    implicitHeight: 28
    background: Rectangle {
        x: control.leftPadding
        y: control.topPadding + control.availableHeight / 2 - height / 2
        width: control.availableWidth
        height: Store.slimeTheme ? 6 : 5
        radius: height / 2
        color: Store.slimeTheme ? Qt.alpha(Store.colors.border, 0.55) : Store.colors.border
        // Soft glowing halo behind filled slider segment in Slime mode
        Rectangle {
            visible: Store.slimeTheme
            x: -1; y: -2
            width: Math.max(0, control.visualPosition * parent.width + 2)
            height: parent.height + 4
            radius: height / 2
            color: Qt.alpha(Store.accent, 0.25)
        }
        Rectangle {
            width: control.visualPosition * parent.width
            height: parent.height
            radius: height / 2
            color: Store.accent
        }
    }
    handle: Item {
        x: control.leftPadding + control.visualPosition * (control.availableWidth - width)
        y: control.topPadding + control.availableHeight / 2 - height / 2
        width: 16; height: 16
        Rectangle {
            visible: Store.slimeTheme
            anchors.centerIn: parent
            width: control.pressed ? 24 : 21
            height: width
            radius: width / 2
            color: Qt.alpha(Store.accent, control.pressed ? 0.38 : 0.24)
            Behavior on width { NumberAnimation { duration: Store.motion ? 110 : 0 } }
        }
        Rectangle {
            anchors.centerIn: parent
            width: 15; height: 15; radius: 7.5
            color: Store.slimeTheme ? Qt.lighter(Store.accent, 1.18) : Store.accent
            border.width: control.activeFocus ? 2 : (Store.slimeTheme ? 1 : 0)
            border.color: control.activeFocus ? Store.ink : Qt.alpha("#ffffff", 0.45)
        }
    }
}
