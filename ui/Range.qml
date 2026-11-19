import QtQuick
import QtQuick.Controls.Basic
Slider {
    id: control
    implicitHeight: 28
    background: Rectangle {
        x:control.leftPadding;y:control.topPadding+control.availableHeight/2-height/2
        width:control.availableWidth;height:5;radius:3;color:Store.colors.border
        Rectangle {width:control.visualPosition*parent.width;height:parent.height;radius:3;color:Store.accent}
    }
    handle: Rectangle {
        x:control.leftPadding+control.visualPosition*(control.availableWidth-width)
        y:control.topPadding+control.availableHeight/2-height/2
        width:15;height:15;radius:8;color:Store.accent
        border.width:control.activeFocus?2:0;border.color:Store.ink
    }
}
