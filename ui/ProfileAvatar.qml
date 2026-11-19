import QtQuick
import QtQuick.Window
Rectangle {
    id:root
    property url imageSource: ""
    property string initials: ""
    signal clicked()
    implicitWidth:64;implicitHeight:64
    radius:Math.min(width,height)/2
    color:Store.colors.card
    // The managed PNG carries an antialiased circular alpha mask. No offscreen
    // effect or per-frame masking is needed; transparency reveals this live color.
    Image {
        id:portrait;anchors.fill:parent;anchors.margins:2
        source:root.imageSource;fillMode:Image.PreserveAspectFit
        sourceSize:Qt.size(Math.ceil(width*Screen.devicePixelRatio),Math.ceil(height*Screen.devicePixelRatio))
        asynchronous:true;smooth:true
    }
    IsleText{anchors.centerIn:parent;visible:portrait.status!==Image.Ready;text:root.initials;font.pixelSize:parent.width*.39;color:Store.accent}
    Rectangle{anchors.fill:parent;radius:parent.radius;color:"transparent";border.width:2;border.color:Store.accent}
    MouseArea{anchors.fill:parent;cursorShape:Qt.PointingHandCursor;onClicked:root.clicked()}
    Accessible.name:"Choose profile picture"
}
