import QtQuick

// Fluid, shallow-water-coupled Rising Slime Pool with high-transparency glassy jelly finish.
// Optimizations:
//  - Canvas covers only the bottom 78% of the media card (~22% fewer pixels rasterized & uploaded)
//  - Zero per-frame heap allocations (pre-allocated Float32Array physics & geometry buffers)
//  - Precomputed Gaussian band weights & horizontal taper (zero Math.exp / Math.pow per frame)
//  - Cached Canvas LinearGradients (rebuilt only on size or accent change)
//  - Smooth settle-to-rest on pause, then 0% idle CPU/GPU when paused, closed, or in Game Mode
Item {
    id: root
    property real cornerRadius: 18
    property bool active: true
    readonly property bool playing: Store.state && Store.state.media && Store.state.media.status === "Playing"
    readonly property bool allowAnim: visible && active && Store.slimeTheme && !Store.config.gaming.enabled && !Store.config.appearance.reducedMotion
    property bool settling: false
    readonly property bool running: allowAnim && (playing || settling)

    onPlayingChanged: {
        if (!playing && allowAnim) settling = true;
        else if (playing) settling = false;
        waveCanvas.schedulePaint();
    }
    onVisibleChanged: if (visible) waveCanvas.schedulePaint()
    onActiveChanged: if (active) waveCanvas.schedulePaint()

    Canvas {
        id: waveCanvas
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.bottom: parent.bottom
        height: Math.max(4, Math.round(parent.height * 0.78))
        antialiasing: true
        renderStrategy: Canvas.Cooperative

        readonly property int n: 36          // 37 fluid surface control points
        readonly property int ptsCount: 37
        property real phase: 0
        property real energy: 0.18
        property color accentColor: Store.accent

        // Pre-allocated typed arrays & cached paint resources (zero per-frame allocations)
        property var sim: null
        property var cachedGrads: null
        property real gradW: -1
        property real gradH: -1
        property string gradAccent: ""

        function ensureSim() {
            if (sim) return sim;
            let count = ptsCount;
            let nodes = new Float32Array(count);
            let vels = new Float32Array(count);
            let backNodes = new Float32Array(count);
            let backVels = new Float32Array(count);
            let leftD = new Float32Array(count);
            let rightD = new Float32Array(count);
            let xs = new Float32Array(count);
            let ys = new Float32Array(count);
            let bys = new Float32Array(count);
            let prevBands = new Float32Array(5);
            let smoothBands = new Float32Array(5);
            let bandImpulse = new Float32Array(5);
            let weights = new Float32Array(count * 5);
            let rightBoost = new Float32Array(count);
            let wallMeniscus = new Float32Array(count);

            let centers = [0.09, 0.28, 0.49, 0.70, 0.89];
            let invTwoSigmaSq = 1.0 / (2.0 * 0.145 * 0.145);

            for (let i = 0; i < count; i++) {
                let u = i / n;
                let rest = 0.17 + 0.025 * Math.sin(u * Math.PI * 3.0);
                nodes[i] = rest;
                backNodes[i] = rest * 0.94;
                rightBoost[i] = 0.58 + 0.50 * Math.pow(u, 0.78);
                // Subtle capillary liquid rise where the slime meets the left & right glass walls
                let edgeDist = Math.min(u, 1.0 - u);
                wallMeniscus[i] = edgeDist < 0.09 ? 0.032 * (1.0 - edgeDist / 0.09) * (1.0 - edgeDist / 0.09) : 0.0;

                let wSum = 0;
                for (let k = 0; k < 5; k++) {
                    let d = u - centers[k];
                    let w = Math.exp(-d * d * invTwoSigmaSq);
                    weights[i * 5 + k] = w;
                    wSum += w;
                }
                if (wSum > 0) {
                    for (let k = 0; k < 5; k++) weights[i * 5 + k] /= wSum;
                }
            }

            sim = {
                nodes: nodes, vels: vels,
                backNodes: backNodes, backVels: backVels,
                leftD: leftD, rightD: rightD,
                xs: xs, ys: ys, bys: bys,
                prevBands: prevBands, smoothBands: smoothBands, bandImpulse: bandImpulse,
                weights: weights, rightBoost: rightBoost, wallMeniscus: wallMeniscus
            };
            return sim;
        }

        function schedulePaint() {
            if (root.visible && width > 4 && height > 4) requestPaint();
        }

        Component.onCompleted: {
            ensureSim();
            schedulePaint();
        }
        onWidthChanged: {
            let s = ensureSim();
            for (let i = 0; i < ptsCount; i++) s.xs[i] = (i / n) * width;
            cachedGrads = null;
            schedulePaint();
        }
        onHeightChanged: { cachedGrads = null; schedulePaint(); }
        onAccentColorChanged: { cachedGrads = null; schedulePaint(); }

        Timer {
            interval: 20 // Smooth ~50 FPS pacing: fluid liquid motion with ~17% fewer GPU uploads than 60 FPS
            repeat: true
            running: root.running
            onTriggered: {
                let s = waveCanvas.ensureSim();
                let count = waveCanvas.ptsCount;
                let N = waveCanvas.n;
                let playing = root.playing;

                waveCanvas.phase += 0.056;
                let ph = waveCanvas.phase;

                let raw = Store.audioLevels || [0, 0, 0, 0, 0];
                let sb = s.smoothBands;
                let pb = s.prevBands;
                let bandImpulse = s.bandImpulse;
                let total = 0;

                for (let k = 0; k < 5; k++) {
                    let v = playing ? Math.max(0, Math.min(1, Number(raw[k] || 0))) : 0;
                    let delta = v - pb[k];
                    pb[k] = v;
                    sb[k] = sb[k] * 0.72 + v * 0.28;
                    total += v;
                    // Beat transient impulse creates traveling liquid swells
                    bandImpulse[k] = (playing && delta > 0.035) ? Math.min(0.18, delta * 0.34) : 0;
                }

                let hasAudio = playing && total > 0.05;
                let targetEnergy = hasAudio ? (total * 0.2) : (playing ? 0.24 : 0.0);
                waveCanvas.energy = waveCanvas.energy * 0.88 + targetEnergy * 0.12;
                let en = waveCanvas.energy;

                let nodes = s.nodes;
                let vels = s.vels;
                let bNodes = s.backNodes;
                let bVels = s.backVels;
                let weights = s.weights;
                let rBoost = s.rightBoost;
                let meniscus = s.wallMeniscus;
                let leftD = s.leftD;
                let rightD = s.rightD;

                let maxMotion = 0;

                // 1. Shallow-water spring forces + multi-harmonic rolling swells + beat splash impulses
                for (let i = 0; i < count; i++) {
                    let u = i / N;
                    let target = 0.16 + meniscus[i];
                    let backTarget = 0.15 + meniscus[i] * 0.8;

                    if (playing) {
                        let audioDrive = 0;
                        let impulse = 0;
                        let baseIdx = i * 5;
                        if (hasAudio) {
                            for (let k = 0; k < 5; k++) {
                                let w = weights[baseIdx + k];
                                audioDrive += sb[k] * w;
                                impulse += bandImpulse[k] * w;
                            }
                        } else {
                            // Rich rolling liquid flow when track is playing without live CAVA signal
                            audioDrive = 0.20
                                       + 0.12 * Math.sin(u * 7.8 + ph * 1.15)
                                       + 0.08 * Math.sin(u * 13.4 - ph * 0.88)
                                       + 0.05 * Math.cos(u * 21.0 + ph * 1.55);
                        }

                        // Traveling liquid surface waves across all 37 nodes
                        let flow = (0.058 * Math.sin(u * 8.6 + ph * 1.18)
                                  + 0.038 * Math.sin(u * 15.8 - ph * 0.92)
                                  + 0.022 * Math.cos(u * 24.5 + ph * 1.62)) * (0.72 + en * 1.25);

                        target = 0.20 + audioDrive * 0.50 * rBoost[i] + flow + meniscus[i];
                        if (target < 0.10) target = 0.10;
                        else if (target > 0.86) target = 0.86;

                        // Inject transient beat momentum directly into fluid velocity
                        vels[i] += impulse * (0.65 + 0.55 * rBoost[i]);

                        // Opposing slower translucent depth wave for genuine dual-surface liquid parallax
                        let backFlow = (0.064 * Math.sin(u * 7.2 - ph * 0.82 + 1.4)
                                      + 0.034 * Math.cos(u * 14.2 + ph * 0.68 + 0.7)) * (0.75 + en * 1.1);
                        backTarget = 0.21 + audioDrive * 0.42 * rBoost[i] + backFlow + meniscus[i] * 0.8;
                        if (backTarget < 0.10) backTarget = 0.10;
                        else if (backTarget > 0.84) backTarget = 0.84;
                    }

                    // Lighter restoring spring + higher momentum = genuine sloshing liquid rebound
                    vels[i] = (vels[i] + (target - nodes[i]) * 0.068) * 0.905;
                    nodes[i] += vels[i];

                    bVels[i] = (bVels[i] + (backTarget - bNodes[i]) * 0.052) * 0.915;
                    bNodes[i] += bVels[i];

                    if (!playing) {
                        let m = Math.abs(vels[i]) + Math.abs(nodes[i] - target);
                        if (m > maxMotion) maxMotion = m;
                    }
                }

                // 2. Shallow-water lateral wave propagation (4 passes -> crisp traveling ripples & wall reflections)
                for (let pass = 0; pass < 4; pass++) {
                    for (let i = 0; i < count; i++) {
                        if (i > 0) {
                            let dL = 0.24 * (nodes[i] - nodes[i - 1]);
                            leftD[i] = dL;
                            vels[i - 1] += dL * 0.34;
                        }
                        if (i < N) {
                            let dR = 0.24 * (nodes[i] - nodes[i + 1]);
                            rightD[i] = dR;
                            vels[i + 1] += dR * 0.34;
                        }
                    }
                    for (let i = 0; i < count; i++) {
                        if (i > 0) nodes[i - 1] += leftD[i] * 0.36;
                        if (i < N) nodes[i + 1] += rightD[i] * 0.36;
                    }
                }

                // 2 passes for the slower back liquid layer
                for (let pass = 0; pass < 2; pass++) {
                    for (let i = 0; i < count; i++) {
                        if (i > 0) {
                            let dL = 0.20 * (bNodes[i] - bNodes[i - 1]);
                            leftD[i] = dL;
                            bVels[i - 1] += dL * 0.28;
                        }
                        if (i < N) {
                            let dR = 0.20 * (bNodes[i] - bNodes[i + 1]);
                            rightD[i] = dR;
                            bVels[i + 1] += dR * 0.28;
                        }
                    }
                    for (let i = 0; i < count; i++) {
                        if (i > 0) bNodes[i - 1] += leftD[i] * 0.32;
                        if (i < N) bNodes[i + 1] += rightD[i] * 0.32;
                    }
                }

                // Soft clamp inside canvas height
                for (let i = 0; i < count; i++) {
                    if (nodes[i] < 0.08) { nodes[i] = 0.08; vels[i] *= -0.3; }
                    else if (nodes[i] > 0.90) { nodes[i] = 0.90; vels[i] *= -0.3; }
                    if (bNodes[i] < 0.08) bNodes[i] = 0.08;
                    else if (bNodes[i] > 0.88) bNodes[i] = 0.88;
                }

                // Smoothly finish settling after pause -> 0% idle CPU
                if (!playing && root.settling && maxMotion < 0.008) {
                    root.settling = false;
                }

                waveCanvas.requestPaint();
            }
        }

        onPaint: {
            let w = width, h = height;
            if (w <= 4 || h <= 4) return;
            let ctx = getContext("2d");
            ctx.clearRect(0, 0, w, h);

            let s = ensureSim();
            let count = ptsCount;
            let N = n;
            let xs = s.xs;
            let ys = s.ys;
            let bys = s.bys;
            let nodes = s.nodes;
            let bNodes = s.backNodes;

            if (xs[N] !== w) {
                for (let i = 0; i < count; i++) xs[i] = (i / N) * w;
            }

            // Rebuild gradients ONLY on resize or palette change
            let accentStr = String(accentColor);
            if (!cachedGrads || gradW !== w || gradH !== h || gradAccent !== accentStr) {
                let backGrad = ctx.createLinearGradient(0, h * 0.08, 0, h);
                backGrad.addColorStop(0.0, Qt.alpha(accentColor, 0.13));
                backGrad.addColorStop(1.0, Qt.alpha(accentColor, 0.02));

                let frontGrad = ctx.createLinearGradient(0, h * 0.05, 0, h);
                frontGrad.addColorStop(0.0, Qt.alpha(Qt.lighter(accentColor, 1.24), 0.27));
                frontGrad.addColorStop(0.48, Qt.alpha(accentColor, 0.15));
                frontGrad.addColorStop(1.0, Qt.alpha(accentColor, 0.06));

                cachedGrads = {
                    backFill: backGrad,
                    frontFill: frontGrad,
                    backRim: Qt.alpha(Qt.lighter(accentColor, 1.26), 0.20),
                    glowRim: Qt.alpha(accentColor, 0.16),
                    crestRim: Qt.alpha(Qt.lighter(accentColor, 1.38), 0.52),
                    caustic: Qt.alpha("#ffffff", 0.11)
                };
                gradW = w;
                gradH = h;
                gradAccent = accentStr;
            }

            let isLive = root.playing || root.settling;
            for (let i = 0; i < count; i++) {
                let lv = isLive ? nodes[i] : (0.16 + 0.024 * Math.sin((i / N) * Math.PI * 3.0 + 0.4) + s.wallMeniscus[i]);
                let blv = isLive ? bNodes[i] : (0.145 + 0.020 * Math.cos((i / N) * Math.PI * 2.6 + 1.0));
                let y = h - lv * h;
                let by = h - blv * h - 3;
                ys[i] = y < 4 ? 4 : (y > h - 6 ? h - 6 : y);
                bys[i] = by < 4 ? 4 : (by > h - 6 ? h - 6 : by);
            }

            // Clip only the bottom rounded corners of the media card (cheaper than full roundedRect)
            let r = Math.max(0, Math.min(root.cornerRadius - 1, w * 0.5, h));
            ctx.save();
            ctx.beginPath();
            ctx.moveTo(1, 0);
            ctx.lineTo(w - 1, 0);
            ctx.lineTo(w - 1, h - 1 - r);
            ctx.quadraticCurveTo(w - 1, h - 1, w - 1 - r, h - 1);
            ctx.lineTo(1 + r, h - 1);
            ctx.quadraticCurveTo(1, h - 1, 1, h - 1 - r);
            ctx.closePath();
            ctx.clip();

            function traceArr(arr) {
                ctx.moveTo(xs[0], arr[0]);
                for (let i = 1; i < count - 1; i++) {
                    let mx = (xs[i] + xs[i + 1]) * 0.5;
                    let my = (arr[i] + arr[i + 1]) * 0.5;
                    ctx.quadraticCurveTo(xs[i], arr[i], mx, my);
                }
                ctx.lineTo(xs[N], arr[N]);
            }

            // 1. Opposing translucent back liquid wave
            ctx.beginPath();
            traceArr(bys);
            ctx.lineTo(w, h);
            ctx.lineTo(0, h);
            ctx.closePath();
            ctx.fillStyle = cachedGrads.backFill;
            ctx.fill();

            ctx.beginPath();
            traceArr(bys);
            ctx.strokeStyle = cachedGrads.backRim;
            ctx.lineWidth = 1.0;
            ctx.stroke();

            // 2. Primary shallow-water translucent slime pool
            ctx.beginPath();
            traceArr(ys);
            ctx.lineTo(w, h);
            ctx.lineTo(0, h);
            ctx.closePath();
            ctx.fillStyle = cachedGrads.frontFill;
            ctx.fill();

            // Subtle inner glossy caustic line 4px below crest
            ctx.save();
            ctx.translate(0, 4.5);
            ctx.beginPath();
            traceArr(ys);
            ctx.strokeStyle = cachedGrads.caustic;
            ctx.lineWidth = 2.4;
            ctx.stroke();
            ctx.restore();

            // Luminous soft outer halo + crisp glassy crest highlight
            ctx.beginPath();
            traceArr(ys);
            ctx.strokeStyle = cachedGrads.glowRim;
            ctx.lineWidth = 5.0;
            ctx.stroke();

            ctx.strokeStyle = cachedGrads.crestRim;
            ctx.lineWidth = 1.4;
            ctx.stroke();

            ctx.restore();
        }
    }
}
