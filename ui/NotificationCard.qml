import QtQuick
import QtQuick.Layouts
Tile {
    id:root
    property var note:({})
    signal dismissed()
    signal opened()
    readonly property var allActions:root.note.live && root.note.live.actions ? root.note.live.actions : []
    readonly property var defaultAction:{
        for(let i=0;i<allActions.length;i++){
            let a=allActions[i];
            let id=(a.identifier||"").toLowerCase();
            let txt=(a.text||"").toLowerCase();
            if(id==="default" || txt==="activate" || txt==="active")return a;
        }
        return null;
    }
    readonly property var extraActions:{
        let out=[];
        for(let i=0;i<allActions.length;i++){
            let a=allActions[i];
            if(a===defaultAction)continue;
            out.push(a);
        }
        return out;
    }
    readonly property bool clickable:!!root.note.screenshot || !!root.defaultAction
    implicitHeight:content.implicitHeight+24
    color:Qt.alpha(Store.colors.background,.97)
    border.color:cardMouse.containsMouse && root.clickable ? Store.accent : Qt.alpha(Store.accent,.4)
    MouseArea {
        id:cardMouse;anchors.fill:parent;hoverEnabled:true;enabled:root.clickable
        cursorShape:root.clickable?Qt.PointingHandCursor:Qt.ArrowCursor
        onClicked:{
            if(root.note.screenshot)Store.send({op:"annotate",value:root.note.screenshot});
            else if(root.defaultAction)root.defaultAction.invoke();
            Store.banner=null;
        }
    }
    ColumnLayout {
        id:content;anchors.left:parent.left;anchors.right:parent.right;anchors.top:parent.top;anchors.margins:12;spacing:6
        RowLayout {
            Layout.fillWidth:true;spacing:10
            NotificationIcon{note:root.note;Layout.preferredWidth:42;Layout.preferredHeight:42}
            ColumnLayout{Layout.fillWidth:true;spacing:2
                IsleText{text:root.note.app || "Notification";color:Store.accent;font.pixelSize:11;Layout.fillWidth:true;elide:Text.ElideRight}
                IsleText{text:root.note.summary || "";font.bold:true;Layout.fillWidth:true;wrapMode:Text.WordWrap;maximumLineCount:2}
            }
            IsleButton{visible:!!root.note.screenshot;iconName:"edit";iconSize:16;implicitWidth:28;implicitHeight:28;subtle:true;hint:"Annotate screenshot";onClicked:{Store.send({op:"annotate",value:root.note.screenshot});Store.banner=null}}
            IsleButton{iconName:"close";iconSize:16;implicitWidth:28;implicitHeight:28;subtle:true;hint:"Dismiss";onClicked:root.dismissed()}
        }
        IsleText{text:root.note.body || "";visible:text!=="";Layout.fillWidth:true;wrapMode:Text.WordWrap;maximumLineCount:4;color:Store.muted}
        Flow {
            visible:root.extraActions.length>0
            Layout.fillWidth:true;spacing:6
            Repeater {
                model:root.extraActions
                delegate:IsleButton {
                    required property var modelData
                    readonly property string lowerText:(modelData.text||"").toLowerCase()
                    readonly property string lowerId:(modelData.identifier||"").toLowerCase()
                    readonly property bool isSettings:lowerId.indexOf("setting")>=0 || lowerText.indexOf("setting")>=0
                    iconName:isSettings?"settings":""
                    showText:!isSettings
                    subtle:isSettings
                    text:modelData.text
                    hint:isSettings?modelData.text:""
                    implicitHeight:30
                    onClicked:{modelData.invoke();Store.banner=null}
                }
            }
        }
    }
}
