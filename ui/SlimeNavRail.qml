import QtQuick

// Minimalist Slime Island top icon-only pill navigation bar with a glowing
// metaball active droplet that glides smoothly across icons.
Item {
    id: root
    readonly property var items: [
        {id: "home", icon: "home", label: "Home"},
        {id: "tasks", icon: "tasks", label: "Processes"},
        {id: "usage", icon: "cpu", label: "Usage"},
        {id: "wallpaper", icon: "wallpaper", label: "Wallpapers"},
        {id: "notifications", icon: "notifications", label: "Notifications"},
        {id: "settings", icon: "settings", label: "Settings"},
        {id: "session", icon: "session", label: "Session"}
    ]
    readonly property int activeIndex: {
        let idx = items.findIndex(it => it.id === Store.panel);
        return idx >= 0 ? idx : 0;
    }

    readonly property real itemStep: 36
    readonly property real padX: 6
    implicitWidth: items.length * itemStep + padX * 2
    implicitHeight: 36

    property real leadIdx: activeIndex
    property real trailIdx: activeIndex
    Behavior on leadIdx {
        NumberAnimation {
            duration: Store.motion ? Math.round(Store.motion * 1.1) : 0
            easing.type: Easing.OutBack
            easing.overshoot: 1.0
        }
    }
    Behavior on trailIdx {
        NumberAnimation {
            duration: Store.motion ? Math.round(Store.motion * 1.65) : 0
            easing.type: Easing.InOutCubic
        }
    }

    function centerX(idx) { return padX + idx * itemStep + itemStep * 0.5; }

    Rectangle {
        anchors.fill: parent
        radius: height / 2
        color: Qt.alpha(Store.colors.card, 0.78)
        border.width: Store.config.appearance.border ? 1 : 0
        border.color: Qt.alpha(Store.accent, 0.26)
    }

    Canvas {
        id: droplet
        anchors.fill: parent
        antialiasing: true
        property real li: root.leadIdx
        property real ti: root.trailIdx
        property color accent: Store.accent

        function dirty() { if (visible && width > 0 && height > 0) requestPaint(); }
        onLiChanged: dirty(); onTiChanged: dirty(); onAccentChanged: dirty(); onVisibleChanged: dirty()

        onPaint: {
            let ctx = getContext("2d");
            ctx.reset();
            ctx.clearRect(0, 0, width, height);
            let cy = height * 0.5;
            let lx = root.centerX(li);
            let tx = root.centerX(ti);
            let d = Math.abs(lx - tx);

            // Soft outer halo
            ctx.fillStyle = Qt.alpha(accent, 0.28);
            ctx.beginPath();
            ctx.arc(lx, cy, 15.5, 0, Math.PI * 2);
            ctx.fill();

            // Main active metaball droplet
            let r1 = 13.0, r2 = Math.max(8.5, 11.8 - Math.min(3.5, d / 30.0));
            ctx.fillStyle = accent;
            ctx.beginPath();
            ctx.arc(lx, cy, r1, 0, Math.PI * 2);
            if (d > 1.0) {
                ctx.arc(tx, cy, r2, 0, Math.PI * 2);
                let minX = Math.min(lx, tx), maxX = Math.max(lx, tx);
                let midX = (minX + maxX) * 0.5;
                let pinch = Math.max(5.0, r2 * (1.0 - Math.min(0.55, d / 95.0)));
                ctx.moveTo(minX, cy - r2);
                ctx.quadraticCurveTo(midX, cy - pinch, maxX, cy - r2);
                ctx.lineTo(maxX, cy + r2);
                ctx.quadraticCurveTo(midX, cy + pinch, minX, cy + r2);
                ctx.closePath();
            }
            ctx.fill();
        }
    }

    Row {
        x: root.padX
        height: parent.height
        Repeater {
            model: root.items
            delegate: Item {
                required property var modelData
                required property int index
                width: root.itemStep
                height: parent.height
                readonly property bool isCurrent: Store.panel === modelData.id
                IsleIcon {
                    anchors.centerIn: parent
                    width: 17; height: 17
                    name: modelData.icon
                    color: isCurrent ? Store.colors.background : hit.containsMouse ? Store.accent : Store.ink
                }
                MouseArea {
                    id: hit
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: Store.open(modelData.id)
                }
                IsleToolTip { visible: hit.containsMouse; text: modelData.label }
            }
        }
    }
}
