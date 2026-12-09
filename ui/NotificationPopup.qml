import QtQuick

Item {
    id: root
    property alias card: card
    property bool activeTarget: true
    readonly property var cfg: Store.config.notifications
    readonly property real margin: Math.min(cfg.margin, width / 4, height / 4)
    readonly property real rangeX: Math.max(0, width - card.width - 2 * margin)
    readonly property real rangeY: Math.max(0, height - card.height - 2 * margin)
    readonly property bool shown: activeTarget && Store.banner !== null && !Store.config.notifications.dnd && !Store.suppressNotificationPopup
    readonly property bool active: shown || (slime && emerge > 0.02)
    readonly property bool slime: Store.slimeTheme

    readonly property real restX: root.margin + root.rangeX * (root.cfg.position === "custom" ? root.cfg.x / 100 : root.cfg.position.endsWith("right") ? 1 : root.cfg.position.endsWith("center") ? 0.5 : 0)
    readonly property real restY: root.margin + root.rangeY * (root.cfg.position === "custom" ? root.cfg.y / 100 : root.cfg.position.startsWith("bottom") ? 1 : 0)
    readonly property string nearestEdge: (root.cfg.position === "custom" ? root.cfg.y > 50 : root.cfg.position.startsWith("bottom")) ? "bottom" : "top"

    // Nearest-edge metaball drop/rise animation (snaps instantly when Store.motion === 0)
    property real emerge: shown ? 1 : 0
    Behavior on emerge {
        NumberAnimation {
            duration: Store.motion ? Math.round(Store.motion * 1.55) : 0
            easing.type: Easing.OutBack
            easing.overshoot: 0.65
        }
    }
    readonly property real emergeClamped: Math.max(0, Math.min(1, emerge))
    // Concave liquid neck stretches from nearest edge during entry/exit and snaps free on settle
    readonly property real neckStrength: (slime && emerge > 0.02 && emerge < 0.96)
        ? Math.sin(emergeClamped * Math.PI)
        : 0

    // Nearest-edge metaball liquid neck layer
    SlimeMeniscus {
        id: edgeMeniscus
        anchors.fill: parent
        visible: root.slime && root.neckStrength > 0.02 && card.width > 0 && card.height > 0
        edge: root.nearestEdge
        ax: card.x + card.width * 0.5 - 48
        ay: root.nearestEdge === "bottom" ? root.height - 6 : -10
        aw: 96
        ah: 16
        ar: 8
        bx: card.x
        by: card.y
        bw: card.width
        bh: card.height
        br: card.radius
        neckStrength: root.neckStrength
        neckHalfWidth: 24
        surfaceOpacity: Store.surfaceAlpha
    }

    NotificationCard {
        id: card
        visible: root.active
        note: Store.banner || ({})
        width: root.width > 0 ? Math.max(0, Math.min(380, root.width - 2 * root.margin)) : 380
        height: implicitHeight
        readonly property real edgeStartY: root.nearestEdge === "bottom" ? root.height - height * 0.15 : -height * 0.85
        x: root.restX
        y: (root.slime && Store.motion > 0)
            ? (edgeStartY + (root.restY - edgeStartY) * root.emerge)
            : root.restY
        opacity: (root.slime && Store.motion > 0) ? Math.max(0, Math.min(1, root.emerge * 1.6)) : 1
        color: edgeMeniscus.visible ? "transparent" : Qt.alpha(Store.colors.background, Store.surfaceAlpha)
        border.width: edgeMeniscus.visible ? 0 : (Store.config.appearance.border ? 1 : 0)
        onDismissed: Store.dismissById(note.id)
        Behavior on x { NumberAnimation { duration: Store.motion } }
        Behavior on y { enabled: !root.slime; NumberAnimation { duration: Store.motion } }
    }
}
