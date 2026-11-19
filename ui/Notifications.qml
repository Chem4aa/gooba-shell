import QtQuick
import QtQuick.Layouts
ColumnLayout {
    RowLayout {
        IsleButton{iconName:"notifications";showText:true;text:Store.config.notifications.dnd?"DND on":"DND off";selected:Store.config.notifications.dnd;onClicked:Store.set("notifications.dnd",!Store.config.notifications.dnd)}
        Item{Layout.fillWidth:true}
        IsleButton{iconName:"settings";hint:"Notification settings";onClicked:{Store.section="Notifications";Store.open("settings")}}
        IsleButton{text:"Clear all";onClicked:{while(Store.notifications.length)Store.dismissNotification(0)}}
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
