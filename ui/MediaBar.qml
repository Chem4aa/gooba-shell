import QtQuick
Item {
    id:root
    property bool vertical:false
    property bool active:true
    property string monitorName:""
    signal mediaHoverChanged(bool hovered)
    implicitWidth:vertical?36:Store.config.bar.showMediaTitle?190:36
    implicitHeight:36
    readonly property string title:Store.state.media.title || "Nothing playing"
    Row {
        anchors.centerIn:parent;spacing:9
        Item {
            width:24;height:24
            Row {
                anchors.centerIn:parent;spacing:2;height:24
                Repeater {
                    model:5
                    Rectangle {
                        required property int index
                        objectName:"soundwaveLine"+index
                        width:3;radius:1.5;color:Store.accent
                        height:3+(Store.config.bar.audioVisualizer?Store.audioLevels[index] || 0:0)*19
                        anchors.verticalCenter:parent.verticalCenter
                        anchors.alignWhenCentered:false
                        Behavior on height{enabled:root.active && !Store.config.appearance.reducedMotion;NumberAnimation{duration:80}}
                    }
                }
            }
        }
        Item {
            id:viewport;width:148;height:24;clip:true
            visible:!root.vertical && Store.config.bar.showMediaTitle
            readonly property bool scroll:root.active && visible && label.implicitWidth>width && Store.config.bar.scrollMediaTitle && !Store.config.gaming.enabled && !Store.config.appearance.reducedMotion
            IsleText {
                id:label;text:root.title;anchors.verticalCenter:parent.verticalCenter
                onTextChanged:{marquee.stop();x=0;if(viewport.scroll)marquee.restart()}
            }
            SequentialAnimation {
                id:marquee;running:viewport.scroll;loops:Animation.Infinite
                PropertyAction{target:label;property:"x";value:0}
                PauseAnimation{duration:1600}
                NumberAnimation{target:label;property:"x";to:Math.min(0,viewport.width-label.implicitWidth);duration:Math.max(1000,(label.implicitWidth-viewport.width)*35)}
                PauseAnimation{duration:1200}
                NumberAnimation{target:label;property:"x";to:0;duration:350;easing.type:Easing.OutCubic}
                onStopped:label.x=0
            }
        }
    }
    HoverHandler {
        id: mediaHover
        onHoveredChanged: root.mediaHoverChanged(hovered)
    }
    MouseArea {
        id: mouse
        anchors.fill: parent
        cursorShape: Qt.PointingHandCursor
        onClicked: Store.open("home", root.monitorName)
    }
    IsleToolTip { visible: mediaHover.hovered && !Store.slimeTheme; text: root.title }
}
