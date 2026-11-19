import QtQuick
import Quickshell
Item {
    id:root
    property var note:({})
    implicitWidth:46;implicitHeight:46
    function resolve(value){
        if(!value)return "";
        if(value.startsWith("/") )return "file://"+value;
        if(value.startsWith("image://") || value.startsWith("file://") || value.startsWith("data:"))return value;
        if(value.indexOf("://")>=0)return "";
        return Store.themedIcon(value);
    }
    Rectangle{anchors.fill:parent;radius:13;color:Qt.alpha(Store.accent,.13)}
    IsleIcon{anchors.centerIn:parent;width:26;height:26;name:"notifications";color:Store.accent;visible:primary.status!==Image.Ready && app.status!==Image.Ready}
    Image{id:primary;anchors.fill:parent;anchors.margins:2;source:root.resolve(root.note.image || "");fillMode:Image.PreserveAspectFit;sourceSize:Qt.size(96,96);visible:status===Image.Ready}
    Image{id:app;anchors.fill:parent;anchors.margins:7;source:root.resolve(root.note.icon || "");fillMode:Image.PreserveAspectFit;sourceSize:Qt.size(64,64);visible:primary.status!==Image.Ready && status===Image.Ready}
    Rectangle{
        anchors.right:parent.right;anchors.bottom:parent.bottom;width:20;height:20;radius:7;color:Store.colors.card
        visible:primary.status===Image.Ready && badge.status===Image.Ready
        Image{id:badge;anchors.fill:parent;anchors.margins:2;source:app.source;fillMode:Image.PreserveAspectFit;sourceSize:Qt.size(32,32)}
    }
}
