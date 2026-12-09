import QtQuick
import QtQuick.Controls.Basic
ToolTip {
    id:root
    delay:450;timeout:5000
    padding:10;margins:10
    x:parent?(parent.width-width)/2:0
    contentItem:IsleText { text:root.text;font.pixelSize:12;wrapMode:Text.WordWrap;elide:Text.ElideNone }
    background:Rectangle {
        color:Store.colors.card;radius:11
        border.width:1;border.color:Qt.alpha(Store.accent,.45)
        Rectangle{anchors.left:parent.left;anchors.right:parent.right;anchors.top:parent.top;anchors.margins:1;height:1;radius:1;color:Qt.alpha(Store.accent,.16)}
    }
    enter:Transition { NumberAnimation{property:"opacity";from:0;to:1;duration:Store.motion?110:0} }
    exit:Transition { NumberAnimation{property:"opacity";to:0;duration:Store.motion?80:0} }
}
