import QtQuick

// Gooey analytical metaball toggle switch (wallpaper-accented via Store.colors).
Item {
    id: root
    property bool checked: false
    implicitWidth: 46
    implicitHeight: 24
    width: implicitWidth
    height: implicitHeight

    readonly property real targetX: checked ? width - 12 : 12
    property real leadX: targetX
    property real trailX: targetX

    Behavior on leadX {
        NumberAnimation {
            duration: Store.motion ? Math.round(Store.motion * 0.78) : 0
            easing.type: Easing.OutBack
            easing.overshoot: 1.0
        }
    }
    Behavior on trailX {
        NumberAnimation {
            duration: Store.motion ? Math.round(Store.motion * 1.15) : 0
            easing.type: Easing.InOutCubic
        }
    }

    Rectangle {
        anchors.fill: parent
        radius: height / 2
        color: root.checked ? Qt.alpha(Store.accent, 0.28) : Qt.alpha(Store.colors.border, 0.55)
        border.width: 1
        border.color: root.checked ? Qt.alpha(Store.accent, 0.72) : Qt.alpha(Store.colors.border, 0.85)
        Behavior on color { ColorAnimation { duration: Store.motion ? 130 : 0 } }
        Behavior on border.color { ColorAnimation { duration: Store.motion ? 130 : 0 } }
    }

    Canvas {
        id: blob
        anchors.fill: parent
        antialiasing: true
        property real lx: root.leadX
        property real tx: root.trailX
        property bool on: root.checked
        property color accent: Store.accent
        property color ink: Store.ink

        function dirty() { if (visible && width > 0 && height > 0) requestPaint(); }
        onLxChanged: dirty()
        onTxChanged: dirty()
        onOnChanged: dirty()
        onAccentChanged: dirty()
        onInkChanged: dirty()
        onVisibleChanged: dirty()

        onPaint: {
            let ctx = getContext("2d");
            ctx.reset();
            ctx.clearRect(0, 0, width, height);
            let cy = height * 0.5;
            let r1 = 8.4, r2 = 7.6;
            let dx = tx - lx;
            let d = Math.abs(dx);

            ctx.fillStyle = on ? accent : ink;
            ctx.beginPath();
            ctx.arc(lx, cy, r1, 0, Math.PI * 2);
            if (d > 0.6) {
                ctx.arc(tx, cy, r2, 0, Math.PI * 2);
                // Smooth concave neck between lead & trail circles
                let minX = Math.min(lx, tx), maxX = Math.max(lx, tx);
                let pinch = Math.max(3.6, r2 * (1.0 - Math.min(0.45, d / 32.0)));
                let midX = (minX + maxX) * 0.5;
                ctx.moveTo(minX, cy - r2);
                ctx.quadraticCurveTo(midX, cy - pinch, maxX, cy - r2);
                ctx.lineTo(maxX, cy + r2);
                ctx.quadraticCurveTo(midX, cy + pinch, minX, cy + r2);
                ctx.closePath();
            }
            ctx.fill();

            // Subtle specular highlight
            ctx.beginPath();
            ctx.arc(lx - 2.4, cy - 2.4, 1.8, 0, Math.PI * 2);
            ctx.fillStyle = Qt.alpha("#ffffff", on ? 0.5 : 0.25);
            ctx.fill();
        }
    }
}
