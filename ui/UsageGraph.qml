import QtQuick

Item {
    id: root
    property var samples: []
    property string metric: "cpu"
    property string gpu: ""
    property color lineColor: Store.accent
    property bool liquidWave: true
    property real currentValue: -1
    property bool hovering: hoverHandler.hovered
    property real hoverX: -1

    readonly property bool hasData: samples.some(p => value(p) !== null) || (liquidWave && currentValue >= 0)

    function value(p) {
        let n = gpu ? (p.gpus || {})[gpu] : p[metric];
        return typeof n === "number" && isFinite(n) ? n : null;
    }

    onSamplesChanged: if (visible) chart.requestPaint()
    onLineColorChanged: if (visible) chart.requestPaint()
    onCurrentValueChanged: if (visible) chart.requestPaint()
    onLiquidWaveChanged: if (visible) chart.requestPaint()
    onVisibleChanged: if (visible) chart.requestPaint()
    onHoveringChanged: if (visible) chart.requestPaint()
    onHoverXChanged: if (visible && hovering) chart.requestPaint()

    Connections {
        target: Store
        function onSlimeThemeChanged() { chart.requestPaint(); }
    }

    HoverHandler {
        id: hoverHandler
        enabled: Store.slimeTheme
        onPointChanged: root.hoverX = point.position.x
    }

    Canvas {
        id: chart
        anchors.fill: parent
        antialiasing: true
        onWidthChanged: requestPaint()
        onHeightChanged: requestPaint()

        onPaint: {
            let c = getContext("2d");
            c.reset();
            let w = width, h = height;
            if (w <= 4 || h <= 4) return;

            if (Store.slimeTheme) {
                // Precision Slime Liquid Tank (shared style for CPU, RAM & GPU)
                let pad = 2;
                let r = 12;
                let ix = pad, iy = pad;
                let iw = Math.max(4, w - pad * 2);
                let ih = Math.max(4, h - pad * 2);
                let plotTop = iy + 6;
                let plotBot = iy + ih - 4;
                let plotH = Math.max(8, plotBot - plotTop);

                function yFor(v) {
                    let cl = Math.max(0, Math.min(100, v));
                    return plotBot - plotH * (cl / 100);
                }

                // Collect real 60s segments (break on gaps > 3.5s so missing intervals are honest)
                let segments = [];
                let allPts = [];
                let endTime = root.samples.length > 0 ? root.samples[root.samples.length - 1].time : 0;
                if (root.samples.length > 0) {
                    let cur = [];
                    let prevT = null;
                    for (let i = 0; i < root.samples.length; i++) {
                        let p = root.samples[i];
                        let v = root.value(p);
                        if (p.time < endTime - 60 || v === null) {
                            if (cur.length > 0) { segments.push(cur); cur = []; }
                            prevT = null;
                            continue;
                        }
                        if (prevT !== null && (p.time - prevT) > 6.5) {
                            if (cur.length > 0) { segments.push(cur); cur = []; }
                        }
                        let pt = {
                            x: ix + iw * Math.max(0, Math.min(1, (p.time - endTime + 60) / 60)),
                            y: yFor(v),
                            v: Math.max(0, Math.min(100, v)),
                            dt: Math.max(0, endTime - p.time)
                        };
                        cur.push(pt);
                        allPts.push(pt);
                        prevT = p.time;
                    }
                    if (cur.length > 0) segments.push(cur);
                }
                if (allPts.length === 0 && root.currentValue >= 0) {
                    let cv = Math.max(0, Math.min(100, root.currentValue));
                    let pNow = { x: ix + iw, y: yFor(cv), v: cv, dt: 0 };
                    segments.push([pNow]);
                    allPts.push(pNow);
                }

                // Monotone Cubic Hermite (Fritsch-Carlson): silky liquid curves that pass
                // EXACTLY through every measured peak/valley with zero overshoot.
                function traceMonotone(ctx, pts, yOffsetFn) {
                    let n = pts.length;
                    if (n === 0) return;
                    let ys = new Array(n);
                    for (let i = 0; i < n; i++) ys[i] = yOffsetFn ? yOffsetFn(pts, i) : pts[i].y;

                    if (n === 1) {
                        let x0 = Math.max(ix, pts[0].x - Math.min(18, iw * 0.14));
                        ctx.moveTo(x0, ys[0]);
                        ctx.lineTo(pts[0].x, ys[0]);
                        return;
                    }
                    if (n === 2) {
                        ctx.moveTo(pts[0].x, ys[0]);
                        ctx.lineTo(pts[1].x, ys[1]);
                        return;
                    }

                    let d = new Array(n - 1);
                    for (let i = 0; i < n - 1; i++) {
                        let dx = Math.max(0.001, pts[i + 1].x - pts[i].x);
                        d[i] = (ys[i + 1] - ys[i]) / dx;
                    }
                    let m = new Array(n);
                    m[0] = d[0];
                    m[n - 1] = d[n - 2];
                    for (let i = 1; i < n - 1; i++) {
                        if (d[i - 1] * d[i] <= 0) {
                            m[i] = 0;
                        } else {
                            m[i] = 0.5 * (d[i - 1] + d[i]);
                            let lim = 3 * Math.min(Math.abs(d[i - 1]), Math.abs(d[i]));
                            if (Math.abs(m[i]) > lim) m[i] = (m[i] < 0 ? -lim : lim);
                        }
                    }

                    ctx.moveTo(pts[0].x, ys[0]);
                    for (let i = 0; i < n - 1; i++) {
                        let dx = pts[i + 1].x - pts[i].x;
                        let cp1x = pts[i].x + dx / 3;
                        let cp1y = Math.max(iy, Math.min(plotBot, ys[i] + m[i] * dx / 3));
                        let cp2x = pts[i + 1].x - dx / 3;
                        let cp2y = Math.max(iy, Math.min(plotBot, ys[i + 1] - m[i + 1] * dx / 3));
                        ctx.bezierCurveTo(cp1x, cp1y, cp2x, cp2y, pts[i + 1].x, ys[i + 1]);
                    }
                }

                function segmentStartX(pts) {
                    return pts.length === 1 ? Math.max(ix, pts[0].x - Math.min(18, iw * 0.14)) : pts[0].x;
                }

                // ---- Clipped glass tank interior ----
                c.save();
                c.beginPath();
                c.roundedRect(ix, iy, iw, ih, r, r);
                c.fillStyle = Qt.alpha(Store.colors.background, 0.66);
                c.fill();
                c.clip();

                // Subtle top glass sheen inside tank
                let topSheen = c.createLinearGradient(0, iy, 0, iy + Math.min(22, ih * 0.28));
                topSheen.addColorStop(0.0, Qt.alpha("#ffffff", 0.06));
                topSheen.addColorStop(1.0, Qt.alpha("#ffffff", 0.0));
                c.fillStyle = topSheen;
                c.fillRect(ix, iy, iw, Math.min(22, ih * 0.28));

                // Precision vertical time guides (-45s, -30s, -15s)
                c.save();
                c.strokeStyle = Qt.alpha(root.lineColor, 0.09);
                c.lineWidth = 1;
                for (let tf of [0.25, 0.5, 0.75]) {
                    let gx = Math.round(ix + iw * tf) + 0.5;
                    c.beginPath();
                    c.moveTo(gx, iy + 2);
                    c.lineTo(gx, iy + ih - 2);
                    c.stroke();
                }

                // Precision horizontal percentage guides (25%, 50%, 75%)
                for (let pf of [25, 50, 75]) {
                    let gy = Math.round(yFor(pf)) + 0.5;
                    c.strokeStyle = Qt.alpha(root.lineColor, pf === 50 ? 0.20 : 0.11);
                    c.setLineDash(pf === 50 ? [4, 4] : [2, 4]);
                    c.beginPath();
                    c.moveTo(ix + 2, gy);
                    c.lineTo(ix + iw - 2, gy);
                    c.stroke();
                }
                c.setLineDash([]);
                c.restore();

                // Draw each contiguous data segment with the luminous Slime liquid look
                if (segments.length > 0) {
                    let minY = plotBot;
                    for (let p of allPts) if (p.y < minY) minY = p.y;

                    // 1) Secondary translucent back-liquid depth layer (soft 3-point envelope hugging real data)
                    for (let seg of segments) {
                        if (seg.length === 1 && allPts.length > 1) continue;
                        c.beginPath();
                        traceMonotone(c, seg, function(pts, i) {
                            let prev = i > 0 ? pts[i - 1].y : pts[i].y;
                            let next = i < pts.length - 1 ? pts[i + 1].y : pts[i].y;
                            let smoothed = prev * 0.25 + pts[i].y * 0.5 + next * 0.25;
                            return Math.max(iy + 2, Math.min(plotBot, smoothed - 2.2));
                        });
                        c.lineTo(seg[seg.length - 1].x, iy + ih);
                        c.lineTo(segmentStartX(seg), iy + ih);
                        c.closePath();
                        c.fillStyle = Qt.alpha(root.lineColor, 0.24);
                        c.fill();
                    }

                    // 2) Primary luminous vertical-gradient liquid body (exact data contour)
                    let liqGrad = c.createLinearGradient(0, Math.max(iy, minY - 4), 0, iy + ih);
                    liqGrad.addColorStop(0.0, Qt.alpha(Qt.lighter(root.lineColor, 1.24), 0.90));
                    liqGrad.addColorStop(0.50, Qt.alpha(root.lineColor, 0.66));
                    liqGrad.addColorStop(1.0, Qt.alpha(root.lineColor, 0.30));

                    for (let seg of segments) {
                        if (seg.length === 1 && allPts.length > 1) continue;
                        c.beginPath();
                        traceMonotone(c, seg, null);
                        c.lineTo(seg[seg.length - 1].x, iy + ih);
                        c.lineTo(segmentStartX(seg), iy + ih);
                        c.closePath();
                        c.fillStyle = liqGrad;
                        c.fill();
                    }

                    // 3) Luminous slime glow + bright meniscus rim + crisp white glass crest
                    for (let seg of segments) {
                        if (seg.length === 1 && allPts.length > 1) {
                            c.beginPath();
                            c.arc(seg[0].x, seg[0].y, 3.0, 0, Math.PI * 2);
                            c.fillStyle = Qt.lighter(root.lineColor, 1.3);
                            c.fill();
                            continue;
                        }
                        c.lineJoin = "round";
                        c.lineCap = "round";

                        c.beginPath();
                        traceMonotone(c, seg, null);
                        c.strokeStyle = Qt.alpha(root.lineColor, 0.34);
                        c.lineWidth = 4.6;
                        c.stroke();

                        c.beginPath();
                        traceMonotone(c, seg, null);
                        c.strokeStyle = Qt.alpha(Qt.lighter(root.lineColor, 1.35), 0.88);
                        c.lineWidth = 2.0;
                        c.stroke();

                        c.beginPath();
                        traceMonotone(c, seg, null);
                        c.strokeStyle = Qt.alpha("#ffffff", 0.64);
                        c.lineWidth = 1.15;
                        c.stroke();
                    }

                    // 4) Live "Now" glowing bead at latest exact sample
                    let latest = allPts[allPts.length - 1];
                    let bx = Math.min(ix + iw - 6, latest.x);
                    let by = latest.y;
                    c.beginPath();
                    c.arc(bx, by, 5.2, 0, Math.PI * 2);
                    c.fillStyle = Qt.alpha(root.lineColor, 0.36);
                    c.fill();
                    c.beginPath();
                    c.arc(bx, by, 2.5, 0, Math.PI * 2);
                    c.fillStyle = "#ffffff";
                    c.fill();
                    c.lineWidth = 1.2;
                    c.strokeStyle = root.lineColor;
                    c.stroke();
                }

                // Micro scale labels tucked cleanly along the left inside edge
                c.font = "600 8px sans-serif";
                c.textBaseline = "middle";
                c.textAlign = "left";
                c.fillStyle = Qt.alpha(Store.ink, 0.44);
                c.fillText("100", ix + 6, plotTop + 4);
                c.fillText("50", ix + 6, yFor(50));
                c.fillText("0", ix + 6, plotBot - 4);

                // Interactive hover scrub crosshair + exact snapped sample readout pill
                if (root.hovering && allPts.length > 0 && root.hoverX >= ix && root.hoverX <= ix + iw) {
                    let best = allPts[0];
                    let bestDist = Math.abs(best.x - root.hoverX);
                    for (let i = 1; i < allPts.length; i++) {
                        let dist = Math.abs(allPts[i].x - root.hoverX);
                        if (dist < bestDist) {
                            best = allPts[i];
                            bestDist = dist;
                        }
                    }

                    let hx = Math.max(ix + 1, Math.min(ix + iw - 1, best.x));
                    let hy = best.y;

                    // Vertical crosshair
                    c.strokeStyle = Qt.alpha("#ffffff", 0.36);
                    c.lineWidth = 1;
                    c.beginPath();
                    c.moveTo(Math.round(hx) + 0.5, iy + 2);
                    c.lineTo(Math.round(hx) + 0.5, iy + ih - 2);
                    c.stroke();

                    // Horizontal precision guide to hovered value
                    c.save();
                    c.strokeStyle = Qt.alpha(root.lineColor, 0.50);
                    c.setLineDash([2, 3]);
                    c.beginPath();
                    c.moveTo(ix + 2, Math.round(hy) + 0.5);
                    c.lineTo(hx, Math.round(hy) + 0.5);
                    c.stroke();
                    c.setLineDash([]);
                    c.restore();

                    // Snapped point ring
                    c.beginPath();
                    c.arc(hx, hy, 5.5, 0, Math.PI * 2);
                    c.fillStyle = Qt.alpha(root.lineColor, 0.42);
                    c.fill();
                    c.beginPath();
                    c.arc(hx, hy, 2.8, 0, Math.PI * 2);
                    c.fillStyle = "#ffffff";
                    c.fill();
                    c.lineWidth = 1.4;
                    c.strokeStyle = root.lineColor;
                    c.stroke();

                    // Floating precision badge
                    let dtSec = Math.round(best.dt);
                    let label = best.v.toFixed(1) + "% · " + (dtSec <= 0 ? "now" : "-" + dtSec + "s");
                    c.font = "600 10px sans-serif";
                    let tw = c.measureText(label).width;
                    let pw = tw + 12;
                    let ph = 18;
                    let px = hx - pw - 8;
                    if (px < ix + 24) px = Math.min(ix + iw - pw - 6, hx + 8);
                    let py = Math.max(iy + 5, Math.min(iy + ih - ph - 5, hy - ph * 0.5));

                    c.beginPath();
                    c.roundedRect(px, py, pw, ph, 6, 6);
                    c.fillStyle = Qt.alpha(Store.colors.background, 0.88);
                    c.fill();
                    c.strokeStyle = Qt.alpha(root.lineColor, 0.55);
                    c.lineWidth = 1;
                    c.stroke();

                    c.fillStyle = Store.ink;
                    c.textAlign = "left";
                    c.textBaseline = "middle";
                    c.fillText(label, px + 6, py + ph * 0.5 + 0.5);
                }

                c.restore();

                // Crisp rounded glass tank border
                c.beginPath();
                c.roundedRect(ix, iy, iw, ih, r, r);
                c.strokeStyle = Qt.alpha(root.lineColor, root.hovering ? 0.56 : 0.34);
                c.lineWidth = 1;
                c.stroke();
                return;
            }

            // Legacy mode: crisp classic line graph
            let gh2 = h - 2;
            c.strokeStyle = Qt.alpha(root.lineColor, 0.14);
            c.lineWidth = 1;
            for (let v of [0, 0.5, 1]) {
                c.beginPath(); c.moveTo(0, 1 + gh2 * v); c.lineTo(w, 1 + gh2 * v); c.stroke();
            }
            if (!root.samples.length) return;
            let end2 = root.samples[root.samples.length - 1].time, previous = null;
            c.strokeStyle = root.lineColor;
            c.lineWidth = 2.5;
            c.lineJoin = "round";
            c.lineCap = "round";
            for (let p of root.samples) {
                let val = root.value(p);
                if (p.time < end2 - 60 || val === null) { previous = null; continue; }
                let x = w * (p.time - end2 + 60) / 60, y = 1 + gh2 * (1 - Math.max(0, Math.min(100, val)) / 100);
                if (previous && p.time - previous.time <= 3) { c.beginPath(); c.moveTo(previous.x, previous.y); c.lineTo(x, y); c.stroke(); }
                else { c.beginPath(); c.arc(x, y, 1.5, 0, Math.PI * 2); c.fillStyle = root.lineColor; c.fill(); }
                previous = {x: x, y: y, time: p.time};
            }
        }
    }

    IsleText { anchors.centerIn: parent; visible: !root.hasData; text: "Waiting for telemetry"; color: Store.muted; font.pixelSize: 11 }
}
