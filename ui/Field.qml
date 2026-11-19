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
    leftPadding: 12; rightPadding: 12
    background: Rectangle {color:Store.colors.card;radius:10;border.width:1;border.color:control.activeFocus?Store.accent:Store.colors.border}
}
