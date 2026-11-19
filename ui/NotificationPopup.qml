import QtQuick
Item {
    id:root
    property alias card:card
    readonly property var cfg:Store.config.notifications
    readonly property real margin:Math.min(cfg.margin,width/4,height/4)
    readonly property real rangeX:Math.max(0,width-card.width-2*margin)
    readonly property real rangeY:Math.max(0,height-card.height-2*margin)
    NotificationCard {
        id:card
        visible:Store.banner!==null && !Store.config.notifications.dnd && !Store.suppressNotificationPopup
        note:Store.banner || ({})
        width:Math.max(0,Math.min(380,root.width-2*root.margin));height:implicitHeight
        x:root.margin+root.rangeX*(root.cfg.position==="custom"?root.cfg.x/100:root.cfg.position.endsWith("right")?1:root.cfg.position.endsWith("center")?.5:0)
        y:root.margin+root.rangeY*(root.cfg.position==="custom"?root.cfg.y/100:root.cfg.position.startsWith("bottom")?1:0)
        onDismissed:Store.dismissById(note.id)
        Behavior on x {NumberAnimation{duration:Store.motion}}
        Behavior on y {NumberAnimation{duration:Store.motion}}
    }
}
