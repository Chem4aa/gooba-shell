import QtQuick
import QtQuick.Layouts
Tile {
    id:root
    property var note:({})
    signal dismissed()
    signal opened()
    implicitHeight:content.implicitHeight+28
    color:Qt.alpha(Store.colors.background,.97)
    border.color:Qt.alpha(Store.accent,.4)
    MouseArea{anchors.fill:parent;enabled:!!root.note.screenshot;cursorShape:Qt.PointingHandCursor;onClicked:{Store.send({op:"annotate",value:root.note.screenshot});Store.banner=null}}
    ColumnLayout {
        id:content;anchors.left:parent.left;anchors.right:parent.right;anchors.top:parent.top;anchors.margins:14;spacing:8
        RowLayout{
            Layout.fillWidth:true;spacing:11
            NotificationIcon{note:root.note;Layout.preferredWidth:46;Layout.preferredHeight:46}
            ColumnLayout{Layout.fillWidth:true;spacing:3
                IsleText{text:root.note.app || "Notification";color:Store.accent;font.pixelSize:11;Layout.fillWidth:true}
                IsleText{text:root.note.summary || "";font.bold:true;Layout.fillWidth:true;wrapMode:Text.WordWrap;maximumLineCount:2}
            }
            IsleButton{iconName:"close";iconSize:16;implicitWidth:28;implicitHeight:28;subtle:true;hint:"Dismiss notification";onClicked:root.dismissed()}
        }
        IsleText{text:root.note.body || "";visible:text!=="";Layout.fillWidth:true;wrapMode:Text.WordWrap;maximumLineCount:4;color:Store.muted}
        IsleButton{visible:!!root.note.screenshot;iconName:"edit";text:"Annotate screenshot";showText:true;onClicked:{Store.send({op:"annotate",value:root.note.screenshot});Store.banner=null}}
        Flow {
            Layout.fillWidth:true;spacing:6
            Repeater {
                model:root.note.live?root.note.live.actions:[]
                delegate:IsleButton{required property var modelData;text:modelData.text;onClicked:{modelData.invoke();Store.banner=null}}
            }
        }
    }
}
