import QtQuick

// Gooey analytical metaball workspace switcher for the Slime Island bar.
// Switching between adjacent OR distant workspaces stretches an elastic liquid
// bridge colored dynamically by Store.accent (wallpaper palette).
Item {
    id: root
    property string monitorName: ""
    property int count: Math.max(1, Store.config.bar.workspaceCount || 5)
    readonly property int activeIndex: {
        let m = (Store.state.monitors || []).find(mon => mon.name === root.monitorName) || (Store.state.monitors || [])[0];
        let wid = m && m.activeWorkspace ? m.activeWorkspace.id : 1;
        return Math.max(0, Math.min(count - 1, wid - 1));
    }

    readonly property real slotWidth: 22
    readonly property real padX: 8
    implicitWidth: count * slotWidth + padX * 2
    implicitHeight: 32

    // Dual-phase positions: lead races ahead with elastic OutBack, trail follows behind
    property real leadPos: activeIndex
    property real trailPos: activeIndex
    Behavior on leadPos {
        NumberAnimation {
            duration: Store.motion ? Math.round(Store.motion * 1.15) : 0
            easing.type: Easing.OutBack
            easing.overshoot: 1.15
        }
    }
    Behavior on trailPos {
        NumberAnimation {
            duration: Store.motion ? Math.round(Store.motion * 1.75) : 0
            easing.type: Easing.InOutCubic
        }
    }

    function slotX(idx) { return padX + idx * slotWidth + slotWidth * 0.5; }

    Canvas {
        id: canvas
        anchors.fill: parent
        antialiasing: true

        property real lead: root.leadPos
        property real trail: root.trailPos
        property int cnt: root.count
        property color accent: Store.accent
        property color ink: Store.ink
        property color bg: Store.colors.background

        function dirty() { if (visible && width > 0 && height > 0) requestPaint(); }
        onLeadChanged: dirty()
        onTrailChanged: dirty()
        onCntChanged: dirty()
        onAccentChanged: dirty()
        onInkChanged: dirty()
        onBgChanged: dirty()
        onWidthChanged: dirty()
        onHeightChanged: dirty()
        onVisibleChanged: dirty()

        // Classic analytical two-circle metaball bridge path
        function drawMetaballPair(ctx, x1, y1, r1, x2, y2, r2, maxDist) {
            let dx = x2 - x1, dy = y2 - y1;
            let d = Math.hypot(dx, dy);
            if (d <= Math.abs(r1 - r2) + 0.5) {
                ctx.beginPath();
                ctx.arc(r1 >= r2 ? x1 : x2, r1 >= r2 ? y1 : y2, Math.max(r1, r2), 0, Math.PI * 2);
                ctx.fill();
                return;
            }
            ctx.beginPath();
            ctx.arc(x1, y1, r1, 0, Math.PI * 2);
            ctx.arc(x2, y2, r2, 0, Math.PI * 2);
            ctx.fill();

            if (d >= maxDist) return;

            let u1 = 0, u2 = 0;
            if (d < r1 + r2) {
                u1 = Math.acos(Math.max(-1, Math.min(1, (r1 * r1 + d * d - r2 * r2) / (2 * r1 * d))));
                u2 = Math.acos(Math.max(-1, Math.min(1, (r2 * r2 + d * d - r1 * r1) / (2 * r2 * d))));
            }
            let angleBetween = Math.atan2(dy, dx);
            let maxSpread = Math.acos(Math.max(-1, Math.min(1, (r1 - r2) / d)));
            let v = 0.52;
            let a1 = angleBetween + u1 + (maxSpread - u1) * v;
            let a2 = angleBetween - u1 - (maxSpread - u1) * v;
            let a3 = angleBetween + Math.PI - u2 - (Math.PI - u2 - maxSpread) * v;
            let a4 = angleBetween - Math.PI + u2 + (Math.PI - u2 - maxSpread) * v;

            let p1x = x1 + Math.cos(a1) * r1, p1y = y1 + Math.sin(a1) * r1;
            let p2x = x1 + Math.cos(a2) * r1, p2y = y1 + Math.sin(a2) * r1;
            let p3x = x2 + Math.cos(a3) * r2, p3y = y2 + Math.sin(a3) * r2;
            let p4x = x2 + Math.cos(a4) * r2, p4y = y2 + Math.sin(a4) * r2;

            let totalR = r1 + r2;
            let d2 = Math.min(v * 2.4, Math.hypot(p1x - p3x, p1y - p3y) / totalR);
            d2 *= Math.min(1, (d * 2) / totalR);
            let h1 = r1 * d2 * 0.55;
            let h2 = r2 * d2 * 0.55;

            ctx.beginPath();
            ctx.moveTo(p1x, p1y);
            ctx.bezierCurveTo(
                p1x + Math.cos(a1 - Math.PI / 2) * h1, p1y + Math.sin(a1 - Math.PI / 2) * h1,
                p3x + Math.cos(a3 + Math.PI / 2) * h2, p3y + Math.sin(a3 + Math.PI / 2) * h2,
                p3x, p3y
            );
            ctx.lineTo(p4x, p4y);
            ctx.bezierCurveTo(
                p4x + Math.cos(a4 - Math.PI / 2) * h2, p4y + Math.sin(a4 - Math.PI / 2) * h2,
                p2x + Math.cos(a2 + Math.PI / 2) * h1, p2y + Math.sin(a2 + Math.PI / 2) * h1,
                p2x, p2y
            );
            ctx.closePath();
            ctx.fill();
        }

        onPaint: {
            let ctx = getContext("2d");
            ctx.reset();
            ctx.clearRect(0, 0, width, height);
            let cy = height * 0.5;

            // Inactive workspace dot wells
            for (let i = 0; i < root.count; i++) {
                let x = root.slotX(i);
                ctx.beginPath();
                ctx.arc(x, cy, 3.3, 0, Math.PI * 2);
                ctx.fillStyle = Qt.alpha(root.ink, 0.28);
                ctx.fill();
            }

            let lx = root.slotX(lead);
            let tx = root.slotX(trail);
            let dist = Math.abs(lx - tx);
            let moving = dist > 0.6;

            // Soft luminous halo behind active liquid droplet
            ctx.fillStyle = Qt.alpha(accent, 0.24);
            if (!moving) {
                let hw = 9.5, hh = 5.6;
                ctx.beginPath();
                ctx.roundedRect(lx - hw - 3, cy - hh - 3, (hw + 3) * 2, (hh + 3) * 2, hh + 3, hh + 3);
                ctx.fill();
            } else {
                drawMetaballPair(ctx, lx, cy, 8.2, tx, cy, 6.8, root.slotWidth * 2.4);
            }

            // Core glowing liquid pill / metaball body
            ctx.fillStyle = accent;
            if (!moving) {
                let hw = 9.0, hh = 4.8;
                ctx.beginPath();
                ctx.roundedRect(lx - hw, cy - hh, hw * 2, hh * 2, hh, hh);
                ctx.fill();
            } else {
                let headR = 5.4;
                let tailR = Math.max(3.6, 5.0 - Math.min(1.4, dist / 40.0));
                // Bridge across intermediate droplets on multi-hop jumps
                let minX = Math.min(lx, tx), maxX = Math.max(lx, tx);
                let hops = [];
                hops.push({x: lx, r: headR});
                for (let i = 0; i < root.count; i++) {
                    let wx = root.slotX(i);
                    if (wx > minX + 4 && wx < maxX - 4) hops.push({x: wx, r: 3.7});
                }
                hops.push({x: tx, r: tailR});
                hops.sort((a, b) => a.x - b.x);
                for (let j = 0; j < hops.length - 1; j++) {
                    drawMetaballPair(ctx, hops[j].x, cy, hops[j].r, hops[j + 1].x, cy, hops[j + 1].r, root.slotWidth * 1.9);
                }
            }

            // Tiny specular dot on leading droplet
            ctx.beginPath();
            ctx.arc(lx - 2.5, cy - 1.5, 1.3, 0, Math.PI * 2);
            ctx.fillStyle = Qt.alpha("#ffffff", 0.55);
            ctx.fill();
        }
    }

    Row {
        x: root.padX
        height: parent.height
        Repeater {
            model: root.count
            delegate: Item {
                required property int index
                width: root.slotWidth
                height: parent.height
                MouseArea {
                    id: slotMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: Store.send({op: "workspace", value: index + 1, monitor: root.monitorName})
                    onWheel: event => {
                        let next = Math.max(1, Math.min(root.count, root.activeIndex + 1 + (event.angleDelta.y < 0 ? 1 : -1)));
                        if (next !== root.activeIndex + 1) Store.send({op: "workspace", value: next, monitor: root.monitorName});
                    }
                }
                IsleToolTip { visible: slotMouse.containsMouse; text: "Workspace " + (index + 1) }
            }
        }
    }
}
