import QtQuick
import QtQuick.Layouts
ColumnLayout {
    RowLayout {
        IsleButton{iconName:"notifications";subtle:!Store.config.notifications.dnd;selected:Store.config.notifications.dnd;hint:Store.config.notifications.dnd?"Do Not Disturb: On":"Do Not Disturb: Off";onClicked:Store.set("notifications.dnd",!Store.config.notifications.dnd)}
        Item{Layout.fillWidth:true}
        IsleButton{iconName:"settings";subtle:true;hint:"Notification settings";onClicked:{Store.section="Notifications";Store.open("settings")}}
        IsleButton{iconName:"trash";subtle:true;enabled:Store.notifications.length>0;hint:"Clear all";onClicked:{while(Store.notifications.length)Store.dismissNotification(0)}}
    }
    ListView {
        id:list;Layout.fillWidth:true;Layout.fillHeight:true;model:Store.notifications;spacing:10;clip:true
        delegate:NotificationCard {
            required property var modelData
            required property int index
            note:modelData;width:list.width;height:implicitHeight
            onDismissed:Store.dismissNotification(index)
        }
        IsleText{anchors.centerIn:parent;visible:list.count===0;text:"All caught up";color:Store.muted}
    }
}
