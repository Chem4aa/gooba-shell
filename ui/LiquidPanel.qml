import QtQuick

Item {
    id: root
    default property alias content: body.data
    property alias surface: surface
    property bool opened: false
    property bool animateProgress: true
    property real progress: opened ? 1 : 0
    property real sourceX: width / 2
    property real sourceY: 0
    property color color: Qt.alpha(Store.colors.background, .97)
    property real cornerRadius: 20
    property bool hideBorder: false
    readonly property bool animating: progress > 0 && progress < 1
    readonly property real bloom: smooth((progress - .12) / .88)
    readonly property real contentOpacity: smooth((progress - .45) / .55)
    function smooth(t) { t = Math.max(0, Math.min(1, t)); return t * t * (3 - 2 * t); }
    Behavior on progress {
        enabled: root.animateProgress
        NumberAnimation {
            duration: Store.motion ? Math.round(Store.motion * 1.8) : 0
            easing.type: Easing.InOutCubic
        }
    }
    enabled: opened && progress > .85

    // Metaball meniscus bridge from sourceX/sourceY into the blooming panel (Slime theme)
    SlimeMeniscus {
        id: liquidMeniscus
        anchors.fill: parent
        visible: Store.slimeTheme && !root.hideBorder && root.progress > 0.02 && root.progress < 0.98
        edge: root.sourceY > root.height / 2 ? "bottom" : "top"
        ax: Math.max(0, Math.min(root.width - 80, root.sourceX - 40))
        ay: Math.max(0, Math.min(root.height - 16, root.sourceY - 8))
        aw: 80 * (1 - root.bloom * 0.5)
        ah: 16 * (1 - root.bloom * 0.4)
        ar: 8
        bx: surface.x
        by: surface.y
        bw: surface.width
        bh: surface.height
        br: surface.radius
        neckStrength: Math.sin(root.progress * Math.PI)
        fillColor: root.color
        surfaceOpacity: 0.96
    }

    // Soft outer wallpaper-accent glow ring outside the clipped surface (Slime theme)
    Rectangle {
        visible: Store.slimeTheme && Store.glassEffect && !liquidMeniscus.visible && !root.hideBorder && root.progress > 0.02
        x: surface.x - 3; y: surface.y - 3
        width: surface.width + 6; height: surface.height + 6
        radius: surface.radius + 3
        opacity: surface.opacity
        color: "transparent"
        border.width: 3
        border.color: Qt.alpha(Store.accent, 0.22)
    }

    Rectangle {
        id: surface
        readonly property real wobble: Math.sin(root.bloom * Math.PI * 3) * Math.sin(root.bloom * Math.PI)
        width: Math.max(1, (54 + (root.width - 54) * root.bloom) * (1 + .045 * wobble))
        height: Math.max(1, (54 + (root.height - 54) * root.bloom) * (1 - .055 * wobble))
        x: root.sourceX * (1 - root.bloom) + (root.width / 2) * root.bloom - width / 2
        y: root.sourceY * (1 - root.bloom) + (root.height / 2) * root.bloom - height / 2
        radius: 27 * (1 - root.bloom) + root.cornerRadius * root.bloom
        opacity: root.smooth(root.progress / .18)
        color: liquidMeniscus.visible ? "transparent" : root.color
        border.color: (Store.slimeTheme && Store.glassEffect) ? Qt.alpha(Store.accent, 0.62) : Store.colors.border
        border.width: (liquidMeniscus.visible || root.hideBorder) ? 0 : 1
        clip: true
        Item { id: body; width: root.width; height: root.height; anchors.centerIn: parent; opacity: root.contentOpacity }
    }
}
