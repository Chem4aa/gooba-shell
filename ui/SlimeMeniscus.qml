import QtQuick

// Bounding-box-optimized vector metaball glass surface uniting an anchor pill/edge
// and a rounded panel via smooth concave Bezier meniscus curves.
// Sizes its internal Canvas strictly to (anchor U body) + 18px glow margin (0x0 when hidden)
// to minimize GPU texture VRAM and frame upload bandwidth.
Item {
    id: root

    // Anchor pill (e.g. top island bar or screen-edge puddle)
    property real ax: 0
    property real ay: 0
    property real aw: 0
    property real ah: 0
    property real ar: 18
    property bool anchorVisible: true

    // Emerging / attached panel body
    property real bx: 0
    property real by: 0
    property real bw: 0
    property real bh: 0
    property real br: 24
    property bool bodyVisible: true

    // Edge direction from anchor toward body: "top" (body below), "bottom" (body above), "left", "right"
    property string edge: "top"
    // 0 = detached shapes, 1 = full smooth concave meniscus bridge
    property real neckStrength: 1.0
    // Optional custom neck half-width (0 = auto)
    property real neckHalfWidth: 0
    property real surfaceOpacity: Store.surfaceAlpha
    property real glowIntensity: 1.0
    property bool glassEffect: Store.glassEffect
    property color fillColor: Store.colors.background
    property color accentColor: Store.accent
    property color borderColor: Store.colors.border
    property bool showBorder: Store.config.appearance.border

    readonly property bool hasA: anchorVisible && aw > 1 && ah > 1
    readonly property bool hasB: bodyVisible && bw > 1 && bh > 1
    readonly property bool activeDraw: visible && (hasA || hasB) && width > 0 && height > 0
    readonly property real pad: 18

    readonly property real minX: Math.max(0, Math.floor(Math.min(hasA ? ax : 1e9, hasB ? bx : 1e9) - pad))
    readonly property real minY: Math.max(0, Math.floor(Math.min(hasA ? ay : 1e9, hasB ? by : 1e9) - pad))
    readonly property real maxX: Math.min(width, Math.ceil(Math.max(hasA ? ax + aw : 0, hasB ? bx + bw : 0) + pad))
    readonly property real maxY: Math.min(height, Math.ceil(Math.max(hasA ? ay + ah : 0, hasB ? by + bh : 0) + pad))

    function paintSoon() { if (activeDraw && paintCanvas.width > 0 && paintCanvas.height > 0) paintCanvas.requestPaint(); }
    onAxChanged: paintSoon(); onAyChanged: paintSoon(); onAwChanged: paintSoon(); onAhChanged: paintSoon(); onArChanged: paintSoon()
    onBxChanged: paintSoon(); onByChanged: paintSoon(); onBwChanged: paintSoon(); onBhChanged: paintSoon(); onBrChanged: paintSoon()
    onAnchorVisibleChanged: paintSoon(); onBodyVisibleChanged: paintSoon()
    onEdgeChanged: paintSoon(); onNeckStrengthChanged: paintSoon(); onNeckHalfWidthChanged: paintSoon()
    onSurfaceOpacityChanged: paintSoon(); onGlowIntensityChanged: paintSoon(); onGlassEffectChanged: paintSoon()
    onFillColorChanged: paintSoon(); onAccentColorChanged: paintSoon(); onBorderColorChanged: paintSoon(); onShowBorderChanged: paintSoon()
    onWidthChanged: paintSoon(); onHeightChanged: paintSoon(); onVisibleChanged: paintSoon()

    Canvas {
        id: paintCanvas
        antialiasing: true
        x: root.activeDraw ? root.minX : 0
        y: root.activeDraw ? root.minY : 0
        width: root.activeDraw ? Math.max(0, root.maxX - root.minX) : 0
        height: root.activeDraw ? Math.max(0, root.maxY - root.minY) : 0
        onWidthChanged: root.paintSoon()
        onHeightChanged: root.paintSoon()

        function roundedRectPath(ctx, x, y, w, h, r) {
            if (w <= 0.5 || h <= 0.5) return;
            let cr = Math.max(0, Math.min(r, w / 2, h / 2));
            ctx.moveTo(x + cr, y);
            ctx.lineTo(x + w - cr, y);
            ctx.arcTo(x + w, y, x + w, y + cr, cr);
            ctx.lineTo(x + w, y + h - cr);
            ctx.arcTo(x + w, y + h, x + w - cr, y + h, cr);
            ctx.lineTo(x + cr, y + h);
            ctx.arcTo(x, y + h, x, y + h - cr, cr);
            ctx.lineTo(x, y + cr);
            ctx.arcTo(x, y, x + cr, y, cr);
            ctx.closePath();
        }

        function buildVerticalMeniscusPath(ctx, topX, topY, topW, topH, topR, botX, botY, botW, botH, botR, neckS) {
            let tr = Math.max(1, Math.min(topR, topW / 2, topH / 2));
            let br2 = Math.max(1, Math.min(botR, botW / 2, botH / 2));
            let tBot = topY + topH;
            let bTop = botY;
            let gap = bTop - tBot;

            let leftBound = Math.max(topX + tr, botX + br2);
            let rightBound = Math.min(topX + topW - tr, botX + botW - br2);
            if (rightBound <= leftBound + 6 || gap < -Math.min(topH, botH) * 0.45) {
                roundedRectPath(ctx, topX, topY, topW, topH, tr);
                roundedRectPath(ctx, botX, botY, botW, botH, br2);
                return;
            }

            let ncx = (leftBound + rightBound) * 0.5;
            let maxHalf = (rightBound - leftBound) * 0.5;
            let autoHalf = Math.min(maxHalf * 0.56, Math.max(12, Math.min(topW, botW) * 0.24));
            let nhw = Math.min(maxHalf - 2, Math.max(6, (root.neckHalfWidth > 0 ? root.neckHalfWidth : autoHalf) * (0.55 + 0.45 * neckS)));
            let flare = Math.min(maxHalf - nhw, Math.max(14, Math.min(46, Math.max(16, gap * 1.05))) * neckS);

            let tJoinL = Math.max(topX + tr, ncx - nhw - flare);
            let tJoinR = Math.min(topX + topW - tr, ncx + nhw + flare);
            let bJoinL = Math.max(botX + br2, ncx - nhw - flare);
            let bJoinR = Math.min(botX + botW - br2, ncx + nhw + flare);
            let midY = (tBot + bTop) * 0.5;
            let neckL = ncx - nhw;
            let neckR = ncx + nhw;

            ctx.moveTo(topX + tr, topY);
            ctx.lineTo(topX + topW - tr, topY);
            ctx.arcTo(topX + topW, topY, topX + topW, topY + tr, tr);
            ctx.lineTo(topX + topW, tBot - tr);
            ctx.arcTo(topX + topW, tBot, topX + topW - tr, tBot, tr);

            ctx.lineTo(tJoinR, tBot);
            ctx.bezierCurveTo(neckR, tBot, neckR, midY, neckR, midY);
            ctx.bezierCurveTo(neckR, midY, neckR, bTop, bJoinR, bTop);

            ctx.lineTo(botX + botW - br2, bTop);
            ctx.arcTo(botX + botW, bTop, botX + botW, bTop + br2, br2);
            ctx.lineTo(botX + botW, botY + botH - br2);
            ctx.arcTo(botX + botW, botY + botH, botX + botW - br2, botY + botH, br2);
            ctx.lineTo(botX + br2, botY + botH);
            ctx.arcTo(botX, botY + botH, botX, botY + botH - br2, br2);
            ctx.lineTo(botX, bTop + br2);
            ctx.arcTo(botX, bTop, botX + br2, bTop, br2);

            ctx.lineTo(bJoinL, bTop);
            ctx.bezierCurveTo(neckL, bTop, neckL, midY, neckL, midY);
            ctx.bezierCurveTo(neckL, midY, neckL, tBot, tJoinL, tBot);

            ctx.lineTo(topX + tr, tBot);
            ctx.arcTo(topX, tBot, topX, tBot - tr, tr);
            ctx.lineTo(topX, topY + tr);
            ctx.arcTo(topX, topY, topX + tr, topY, tr);
            ctx.closePath();
        }

        function buildHorizontalMeniscusPath(ctx, leftX, leftY, leftW, leftH, leftR, rightX, rightY, rightW, rightH, rightR, neckS) {
            let lr = Math.max(1, Math.min(leftR, leftW / 2, leftH / 2));
            let rr = Math.max(1, Math.min(rightR, rightW / 2, rightH / 2));
            let lRight = leftX + leftW;
            let rLeft = rightX;
            let gap = rLeft - lRight;

            let topBound = Math.max(leftY + lr, rightY + rr);
            let botBound = Math.min(leftY + leftH - lr, rightY + rightH - rr);
            if (botBound <= topBound + 6 || gap < -Math.min(leftW, rightW) * 0.45) {
                roundedRectPath(ctx, leftX, leftY, leftW, leftH, lr);
                roundedRectPath(ctx, rightX, rightY, rightW, rightH, rr);
                return;
            }

            let ncy = (topBound + botBound) * 0.5;
            let maxHalf = (botBound - topBound) * 0.5;
            let autoHalf = Math.min(maxHalf * 0.56, Math.max(12, Math.min(leftH, rightH) * 0.24));
            let nhh = Math.min(maxHalf - 2, Math.max(6, (root.neckHalfWidth > 0 ? root.neckHalfWidth : autoHalf) * (0.55 + 0.45 * neckS)));
            let flare = Math.min(maxHalf - nhh, Math.max(14, Math.min(46, Math.max(16, gap * 1.05))) * neckS);

            let lJoinT = Math.max(leftY + lr, ncy - nhh - flare);
            let lJoinB = Math.min(leftY + leftH - lr, ncy + nhh + flare);
            let rJoinT = Math.max(rightY + rr, ncy - nhh - flare);
            let rJoinB = Math.min(rightY + rightH - rr, ncy + nhh + flare);
            let midX = (lRight + rLeft) * 0.5;
            let neckT = ncy - nhh;
            let neckB = ncy + nhh;

            ctx.moveTo(leftX + lr, leftY);
            ctx.lineTo(lRight - lr, leftY);
            ctx.arcTo(lRight, leftY, lRight, leftY + lr, lr);
            ctx.lineTo(lRight, lJoinT);

            ctx.bezierCurveTo(lRight, neckT, midX, neckT, midX, neckT);
            ctx.bezierCurveTo(midX, neckT, rLeft, neckT, rLeft, rJoinT);

            ctx.lineTo(rLeft, rightY + rr);
            ctx.arcTo(rLeft, rightY, rLeft + rr, rightY, rr);
            ctx.lineTo(rightX + rightW - rr, rightY);
            ctx.arcTo(rightX + rightW, rightY, rightX + rightW, rightY + rr, rr);
            ctx.lineTo(rightX + rightW, rightY + rightH - rr);
            ctx.arcTo(rightX + rightW, rightY + rightH, rightX + rightW - rr, rightY + rightH, rr);
            ctx.lineTo(rLeft + rr, rightY + rightH);
            ctx.arcTo(rLeft, rightY + rightH, rLeft, rightY + rightH - rr, rr);
            ctx.lineTo(rLeft, rJoinB);

            ctx.bezierCurveTo(rLeft, neckB, midX, neckB, midX, neckB);
            ctx.bezierCurveTo(midX, neckB, lRight, neckB, lRight, lJoinB);

            ctx.lineTo(lRight, leftY + leftH - lr);
            ctx.arcTo(lRight, leftY + leftH, lRight - lr, leftY + leftH, lr);
            ctx.lineTo(leftX + lr, leftY + leftH);
            ctx.arcTo(leftX, leftY + leftH, leftX, leftY + leftH - lr, lr);
            ctx.lineTo(leftX, leftY + lr);
            ctx.arcTo(leftX, leftY, leftX + lr, leftY, lr);
            ctx.closePath();
        }

        onPaint: {
            let ctx = getContext("2d");
            ctx.reset();
            ctx.clearRect(0, 0, width, height);
            if (!root.activeDraw || width <= 0 || height <= 0) return;

            ctx.save();
            ctx.translate(-x, -y);

            ctx.beginPath();
            if (root.hasA && root.hasB && root.neckStrength > 0.03) {
                if (root.edge === "top") {
                    buildVerticalMeniscusPath(ctx, root.ax, root.ay, root.aw, root.ah, root.ar,
                                              root.bx, root.by, root.bw, root.bh, root.br, root.neckStrength);
                } else if (root.edge === "bottom") {
                    buildVerticalMeniscusPath(ctx, root.bx, root.by, root.bw, root.bh, root.br,
                                              root.ax, root.ay, root.aw, root.ah, root.ar, root.neckStrength);
                } else if (root.edge === "left") {
                    buildHorizontalMeniscusPath(ctx, root.ax, root.ay, root.aw, root.ah, root.ar,
                                                root.bx, root.by, root.bw, root.bh, root.br, root.neckStrength);
                } else {
                    buildHorizontalMeniscusPath(ctx, root.bx, root.by, root.bw, root.bh, root.br,
                                                root.ax, root.ay, root.aw, root.ah, root.ar, root.neckStrength);
                }
            } else {
                if (root.hasA) roundedRectPath(ctx, root.ax, root.ay, root.aw, root.ah, root.ar);
                if (root.hasB) roundedRectPath(ctx, root.bx, root.by, root.bw, root.bh, root.br);
            }

            // Multi-layered outer wallpaper-accent ambient glow (when Glass panel effect is enabled)
            if (root.showBorder && root.glassEffect && root.glowIntensity > 0.01) {
                ctx.save();
                ctx.strokeStyle = Qt.alpha(root.accentColor, 0.09 * root.glowIntensity);
                ctx.lineWidth = 10;
                ctx.lineJoin = "round";
                ctx.stroke();
                ctx.strokeStyle = Qt.alpha(root.accentColor, 0.17 * root.glowIntensity);
                ctx.lineWidth = 5;
                ctx.stroke();
                ctx.strokeStyle = Qt.alpha(root.accentColor, 0.28 * root.glowIntensity);
                ctx.lineWidth = 2.6;
                ctx.stroke();
                ctx.restore();
            }

            // Surface fill honoring the exact user opacity slider
            ctx.fillStyle = Qt.alpha(root.fillColor, root.surfaceOpacity);
            ctx.fill();

            // Subtle luminous top glass sheen (only when Glass panel effect is enabled)
            let minY2 = Math.min(root.hasA ? root.ay : 9999, root.hasB ? root.by : 9999);
            let maxY2 = Math.max(root.hasA ? root.ay + root.ah : 0, root.hasB ? root.by + root.bh : 0);
            if (root.glassEffect && maxY2 > minY2 + 4) {
                let grad = ctx.createLinearGradient(0, minY2, 0, maxY2);
                grad.addColorStop(0.0, Qt.alpha(root.accentColor, 0.13));
                grad.addColorStop(0.28, Qt.alpha(root.accentColor, 0.03));
                grad.addColorStop(1.0, Qt.alpha(root.accentColor, 0.0));
                ctx.fillStyle = grad;
                ctx.fill();
            }

            // Crisp border rim (luminous accent in glass mode, clean border when matte)
            if (root.showBorder) {
                ctx.strokeStyle = root.glassEffect
                    ? Qt.alpha(root.accentColor, 0.68 * Math.max(0.55, root.glowIntensity))
                    : root.borderColor;
                ctx.lineWidth = root.glassEffect ? 1.4 : 1.0;
                ctx.lineJoin = "round";
                ctx.stroke();
            }

            ctx.restore();
        }
    }
}
