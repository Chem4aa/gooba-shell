import QtQuick
Item {
    id:root
    property color color:Store.accent
    implicitWidth:24;implicitHeight:24
    Image {
        id:customImg;anchors.fill:parent
        visible:Store.brandIconIsImage && status===Image.Ready
        source:Store.brandIconSource
        fillMode:Image.PreserveAspectFit;smooth:true;asynchronous:true
        sourceSize:Qt.size(Math.max(48,width*2),Math.max(48,height*2))
    }
    IsleIcon {
        anchors.fill:parent
        visible:!customImg.visible
        name:Store.brandIconName
        color:root.color
    }
}
