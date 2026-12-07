import QtQuick

Item {
    id: root
    property var samples: []
    property string metric: "cpu"
    property string gpu: ""
    property color lineColor: Store.accent
    property bool liquidWave: false
    property real currentValue: -1
    readonly property bool hasData: samples.some(p => value(p) !== null) || (liquidWave && currentValue >= 0)
    function value(p) { let n = gpu ? (p.gpus || {})[gpu] : p[metric]; return typeof n === "number" && isFinite(n) ? n : null; }
    onSamplesChanged: if (visible) chart.requestPaint()
    onLineColorChanged: if (visible) chart.requestPaint()
    onCurrentValueChanged: if (visible && liquidWave) chart.requestPaint()
    onLiquidWaveChanged: if (visible) chart.requestPaint()
    onVisibleChanged: if (visible) chart.requestPaint()
    Connections {
        target: Store
        function onSlimeThemeChanged() { chart.requestPaint(); }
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
            if (w <= 2 || h <= 2) return;

            if (Store.slimeTheme && root.liquidWave) {
                // Slime liquid wave meter (matches RAM card in mockup, 100% wallpaper-colored)
                let pad = 2;
                let r = 12;
                let pct = root.currentValue >= 0 ? Math.max(0, Math.min(100, root.currentValue)) / 100 : 0;
                if (pct === 0 && root.samples.length > 0) {
                    let lv = root.value(root.samples[root.samples.length - 1]);
                    if (lv !== null) pct = Math.max(0, Math.min(100, lv)) / 100;
                }
                c.save();
                c.beginPath();
                c.roundedRect(pad, pad, w - pad * 2, h - pad * 2, r, r);
                c.fillStyle = Qt.alpha(Store.colors.background, 0.55);
                c.fill();
                c.clip();

                // Gentle organic wave surface proportional to RAM percentage
                let baseY = h - pad - (h - pad * 2) * Math.max(0.14, pct);
                let amp = Math.min(8, (h - pad * 2) * 0.11);
                let phase = root.samples.length * 0.45;

                // Secondary soft back wave
                c.beginPath();
                c.moveTo(0, h);
                for (let x = 0; x <= w; x += 6) {
                    let wy = baseY - 2 + Math.sin(x / w * Math.PI * 3.2 + phase + 1.4) * (amp * 0.7);
                    c.lineTo(x, wy);
                }
                c.lineTo(w, h);
                c.closePath();
                c.fillStyle = Qt.alpha(root.lineColor, 0.28);
                c.fill();

                // Primary rich luminous liquid fill
                c.beginPath();
                c.moveTo(0, h);
                for (let x = 0; x <= w; x += 5) {
                    let wy = baseY + Math.sin(x / w * Math.PI * 2.8 + phase) * amp + Math.cos(x / w * Math.PI * 5.2 - phase * 0.6) * (amp * 0.35);
                    c.lineTo(x, wy);
                }
                c.lineTo(w, h);
                c.closePath();
                let grad = c.createLinearGradient(0, baseY - amp, 0, h);
                grad.addColorStop(0.0, Qt.alpha(Qt.lighter(root.lineColor, 1.2), 0.92));
                grad.addColorStop(0.55, Qt.alpha(root.lineColor, 0.72));
                grad.addColorStop(1.0, Qt.alpha(root.lineColor, 0.42));
                c.fillStyle = grad;
                c.fill();

                // Glowing wave crest line
                c.beginPath();
                for (let x = 0; x <= w; x += 5) {
                    let wy = baseY + Math.sin(x / w * Math.PI * 2.8 + phase) * amp + Math.cos(x / w * Math.PI * 5.2 - phase * 0.6) * (amp * 0.35);
                    if (x === 0) c.moveTo(x, wy); else c.lineTo(x, wy);
                }
                c.strokeStyle = Qt.alpha("#ffffff", 0.55);
                c.lineWidth = 1.6;
                c.stroke();
                c.restore();

                // Crisp rounded tank border
                c.beginPath();
                c.roundedRect(pad, pad, w - pad * 2, h - pad * 2, r, r);
                c.strokeStyle = Qt.alpha(root.lineColor, 0.32);
                c.lineWidth = 1;
                c.stroke();
                return;
            }

            if (Store.slimeTheme) {
                // Smooth glowing spline area waveform (matches CPU & GPU cards in mockup)
                let topPad = 8, botPad = 4;
                let gh = Math.max(4, h - topPad - botPad);
                if (!root.samples.length) return;
                let end = root.samples[root.samples.length - 1].time;
                let pts = [];
                for (let p of root.samples) {
                    let v = root.value(p);
                    if (p.time < end - 60 || v === null) continue;
                    let x = w * (p.time - end + 60) / 60;
                    let y = topPad + gh * (1 - Math.max(0, Math.min(100, v)) / 100);
                    pts.push({x: x, y: y});
                }
                if (pts.length === 0 && root.currentValue >= 0) {
                    let y0 = topPad + gh * (1 - Math.max(0, Math.min(100, root.currentValue)) / 100);
                    pts.push({x: 0, y: y0});
                    pts.push({x: w, y: y0});
                } else if (pts.length === 1) {
                    // Extend first sample gracefully across left baseline so graph looks alive immediately
                    pts.unshift({x: 0, y: pts[0].y});
                }
                if (pts.length === 0) return;

                // Subtle horizontal baseline
                c.strokeStyle = Qt.alpha(root.lineColor, 0.14);
                c.lineWidth = 1;
                c.beginPath();
                c.moveTo(0, h - botPad);
                c.lineTo(w, h - botPad);
                c.stroke();

                // Helper to trace smooth quadratic midpoint spline
                function traceSpline(ctx) {
                    ctx.moveTo(pts[0].x, pts[0].y);
                    for (let i = 1; i < pts.length - 1; i++) {
                        let mx = (pts[i].x + pts[i + 1].x) * 0.5;
                        let my = (pts[i].y + pts[i + 1].y) * 0.5;
                        ctx.quadraticCurveTo(pts[i].x, pts[i].y, mx, my);
                    }
                    let last = pts[pts.length - 1];
                    ctx.lineTo(last.x, last.y);
                }

                // Glowing area gradient beneath curve
                c.beginPath();
                traceSpline(c);
                c.lineTo(pts[pts.length - 1].x, h - botPad);
                c.lineTo(pts[0].x, h - botPad);
                c.closePath();
                let areaGrad = c.createLinearGradient(0, topPad, 0, h - botPad);
                areaGrad.addColorStop(0.0, Qt.alpha(root.lineColor, 0.48));
                areaGrad.addColorStop(0.65, Qt.alpha(root.lineColor, 0.16));
                areaGrad.addColorStop(1.0, Qt.alpha(root.lineColor, 0.0));
                c.fillStyle = areaGrad;
                c.fill();

                // Soft luminous outer glow stroke
                c.beginPath();
                traceSpline(c);
                c.strokeStyle = Qt.alpha(root.lineColor, 0.28);
                c.lineWidth = 6;
                c.lineJoin = "round";
                c.lineCap = "round";
                c.stroke();

                // Crisp bright spline core
                c.beginPath();
                traceSpline(c);
                c.strokeStyle = Qt.lighter(root.lineColor, 1.15);
                c.lineWidth = 2.2;
                c.lineJoin = "round";
                c.lineCap = "round";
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
