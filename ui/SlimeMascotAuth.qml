import QtQuick
import QtQuick.Layouts
import QtQuick.Effects
import QtQuick.Shapes

// Interactive Gooba Slime Mascot Lock & Login screen surface.
// Mascot matches the official Gooba art (plump mochi-oval body with bottom dimple,
// stepped joystick antenna, big open-top nerdy glasses & chill half-lidded eyes)
// tinted dynamically from the active wallpaper palette.
// On click/typing, a gooey metaball lobe pulls out to the right, pinches off into
// a detached living goo capsule around the auth input, and merges back on collapse.
Item {
    id: root

    // Theme & dynamic wallpaper palette tokens (self-contained for lockscreen & greetd greeter)
    property color accentColor: "#a5b4fc"
    property color backgroundColor: "#0f1220"
    property color cardColor: "#161a2c"
    property color inkColor: "#f1f4ff"
    property color mutedColor: "#98a1c2"
    property string fontFamily: "Inter"
    property real surfaceOpacity: 0.84
    property bool glassEffect: true
    property bool reducedMotion: false

    // Background blurred wallpaper
    property string wallpaperSource: ""
    property bool preBlurred: false

    // Identity, session, layout, ambient metadata
    property string username: "gooba"
    property string sessionName: "Hyprland"
    property string layoutName: "US"
    property bool clock24: true
    property string weatherText: ""
    property string mediaTitle: ""
    property string mediaArtist: ""
    property bool mediaPlaying: false

    // Modes & live auth state
    property bool loginMode: false
    property bool interactive: true
    property bool checking: false
    property string errorText: ""
    property bool expanded: false
    property bool canCycleUser: false
    property bool canCycleSession: false
    property bool canSwitchLayout: false
    property var sessionsList: []
    property int currentSessionIndex: 0
    property bool sessionMenuOpen: false

    signal submitPassword(string password)
    signal cycleUser()
    signal cycleSession()
    signal selectSession(int index)
    signal cycleLayout()
    signal powerAction(string action)
    signal toggleMedia()
    signal userInteracted()

    function openAndFocus(initialChar) {
        if (!root.interactive) return;
        root.userInteracted();
        if (!root.expanded) {
            root.expanded = true;
            // Smooth liquid anticipation squash + outward launch impulse
            phys.squashVel -= 0.14;
            phys.jellyVel += 0.24;
            phys.antennaVel -= 0.20;
            phys.capRippleVel += 0.22;
            if (root.reducedMotion) phys.snap();
        }
        if (initialChar && initialChar.length > 0 && !root.checking) {
            pwdInput.text += initialChar;
            pwdInput.cursorPosition = pwdInput.text.length;
            poke(0.24);
        }
        pwdInput.forceActiveFocus();
    }

    function collapse() {
        if (root.checking) return;
        root.expanded = false;
        root.errorText = "";
        pwdInput.text = "";
        phys.squashVel += 0.10;
        phys.jellyVel -= 0.18;
        phys.capRippleVel -= 0.20;
        if (root.reducedMotion) phys.snap();
    }

    function clearPassword() {
        pwdInput.text = "";
    }

    function poke(strength) {
        if (root.reducedMotion) return;
        let s = strength || 0.20;
        let dir = Math.random() > 0.5 ? 1 : -1;
        phys.jellyVel += s * dir * 0.75;
        phys.capRippleVel += s * 0.95;
        phys.squashVel += s * 0.24;
        phys.antennaVel += s * 0.48;
    }

    function triggerError(msg) {
        root.errorText = msg || "Authentication failed";
        pwdInput.text = "";
        if (!root.reducedMotion) {
            phys.shakeVel = 24.0;
            phys.jellyVel += 0.34;
            phys.capRippleVel += 0.55;
            phys.antennaVel -= 0.50;
            phys.errFlash = 1.0;
        }
        pwdInput.forceActiveFocus();
    }

    property date now: new Date()
    Timer {
        interval: 1000
        running: root.visible
        repeat: true
        onTriggered: root.now = new Date()
    }

    component AuthIcon: Item {
        id: ic
        property string name: "media"
        property color color: root.inkColor
        readonly property var paths: ({
            weather: "M7 16 A4 4 0 1 1 8 8 A6 6 0 0 1 19 10 A3 3 0 1 1 19 16 Z M7 20 H17",
            media: "M9 18 V5 L20 3 V16 M9 18 A3 2 0 1 1 3 18 A3 2 0 1 1 9 18 M20 16 A3 2 0 1 1 14 16 A3 2 0 1 1 20 16",
            play: "M8 5 Q7 4.5 7 6 V18 Q7 19.5 8 19 L19 12.8 Q20 12 19 11.2 Z",
            pause: "M8 5 V19 M16 5 V19",
            suspend: "M20 15 A9 9 0 0 1 9 3 A8 8 0 0 0 20 15 Z",
            reboot: "M20 9 A8 8 0 1 0 20 15 M20 3 V9 H14",
            session: "M12 2 V11 M6 5 A9 9 0 1 0 18 5"
        })
        Item {
            width: 24; height: 24; anchors.centerIn: parent
            scale: Math.min(ic.width, ic.height) / 24
            Shape {
                anchors.fill: parent
                preferredRendererType: Shape.CurveRenderer
                ShapePath {
                    strokeColor: ic.color; strokeWidth: 1.9; fillColor: "transparent"
                    capStyle: ShapePath.RoundCap; joinStyle: ShapePath.RoundJoin
                    PathSvg { path: ic.paths[ic.name] || ic.paths.media }
                }
            }
        }
    }

    // ---- VSYNC-LOCKED GOOEY SPRING PHYSICS + DETACHED IDLE MOTION ----
    // Kept warm via FrameAnimation while lock/login surface is visible so even the very
    // first click is 100% vsync-fluid with zero cold-start hitch.
    QtObject {
        id: phys
        property real expand: root.expanded ? 1.0 : 0.0
        property real expandVel: 0.0
        property real squash: 0.0
        property real squashVel: 0.0
        property real jelly: 0.0
        property real jellyVel: 0.0
        property real capRipple: 0.0
        property real capRippleVel: 0.0
        property real antenna: root.expanded ? 1.0 : 0.0
        property real antennaVel: 0.0
        property real shakeX: 0.0
        property real shakeVel: 0.0
        property real errFlash: 0.0
        property real time: 0.0
        property real blink: 0.0
        property real nextBlink: 3.4
        property bool wasDetached: root.expanded

        function snap() {
            expand = root.expanded ? 1.0 : 0.0;
            expandVel = 0; squash = 0; squashVel = 0;
            jelly = 0; jellyVel = 0; capRipple = 0; capRippleVel = 0;
            antenna = root.expanded ? 1.0 : 0.0; antennaVel = 0;
            shakeX = 0; shakeVel = 0; errFlash = 0; blink = 0;
            wasDetached = root.expanded;
            slimeCanvas.requestPaint();
        }
    }

    onExpandedChanged: if (root.reducedMotion) phys.snap()
    onAccentColorChanged: slimeCanvas.requestPaint()
    onGlassEffectChanged: slimeCanvas.requestPaint()
    onSurfaceOpacityChanged: slimeCanvas.requestPaint()

    // Detach threshold: below 0.72 the goo stretches from Gooba's cheek via a thinning metaball bridge;
    // above 0.72 it pinches off cleanly into a separate floating living goo capsule!
    readonly property real detachThreshold: 0.72

    FrameAnimation {
        running: root.visible && root.interactive && !root.reducedMotion
        onTriggered: {
            // Clamp dt cleanly so even a busy first frame never jumps physics
            let dt = Math.min(0.030, Math.max(0.004, frameTime));
            let step = dt * 60.0;

            phys.time += dt;

            let targetE = root.expanded ? 1.0 : 0.0;
            let targetA = root.expanded ? 1.0 : 0.0;

            // 1. Elastic expansion / collapse spring (smooth pull-out & merge-back)
            let prevE = phys.expand;
            let kE = root.expanded ? 0.072 : 0.088;
            let dampE = Math.pow(root.expanded ? 0.80 : 0.79, step);
            phys.expandVel = (phys.expandVel + (targetE - phys.expand) * kE * step) * dampE;
            phys.expand += phys.expandVel * step;
            if (phys.expand < -0.02) { phys.expand = -0.02; phys.expandVel *= -0.25; }
            if (phys.expand > 1.12) { phys.expand = 1.12; phys.expandVel *= -0.25; }

            let deltaE = phys.expand - prevE;

            // Detect pinch-off (detach) and snap-back (merge) transitions for elastic liquid recoil!
            let nowDetached = phys.expand >= root.detachThreshold;
            if (nowDetached !== phys.wasDetached) {
                phys.wasDetached = nowDetached;
                if (nowDetached) {
                    // Goo snaps free from Gooba's cheek -> lively surface-tension recoil on both!
                    phys.squashVel += 0.16;
                    phys.jellyVel += 0.30;
                    phys.capRippleVel += 0.48;
                    phys.antennaVel += 0.26;
                } else {
                    // Goo snaps back onto Gooba's cheek -> soft suction merge jiggle!
                    phys.squashVel -= 0.14;
                    phys.jellyVel -= 0.28;
                    phys.capRippleVel -= 0.32;
                    phys.antennaVel -= 0.18;
                }
            }

            // 2. Volume-preserving squash & stretch
            phys.squashVel += -deltaE * 0.45;
            phys.squashVel = (phys.squashVel + (0.0 - phys.squash) * 0.13 * step) * Math.pow(0.81, step);
            phys.squash += phys.squashVel * step;

            // 3. Slime surface ripple
            phys.jellyVel += deltaE * 0.75;
            phys.jellyVel = (phys.jellyVel + (0.0 - phys.jelly) * 0.11 * step) * Math.pow(0.84, step);
            phys.jelly += phys.jellyVel * step;

            // 4. Detached goo capsule ripple
            phys.capRippleVel = (phys.capRippleVel + (0.0 - phys.capRipple) * 0.11 * step) * Math.pow(0.85, step);
            phys.capRipple += phys.capRippleVel * step;

            // 5. Stepped joystick antenna elastic lag
            phys.antennaVel += -deltaE * 0.48;
            phys.antennaVel = (phys.antennaVel + (targetA - phys.antenna) * 0.082 * step) * Math.pow(0.81, step);
            phys.antenna += phys.antennaVel * step;

            // 6. Wrong-password shake & coral tint decay
            phys.shakeVel = (phys.shakeVel + (0.0 - phys.shakeX) * 0.26 * step) * Math.pow(0.76, step);
            phys.shakeX += phys.shakeVel * step;
            if (phys.errFlash > 0) phys.errFlash = Math.max(0, phys.errFlash - 0.024 * step);

            // 7. Occasional cute chill blink
            if (phys.time >= phys.nextBlink) {
                let bt = phys.time - phys.nextBlink;
                if (bt < 0.16) {
                    phys.blink = Math.sin((bt / 0.16) * Math.PI);
                } else {
                    phys.blink = 0.0;
                    phys.nextBlink = phys.time + 3.6 + Math.random() * 3.4;
                }
            }

            slimeCanvas.requestPaint();
        }
    }

    // ---- BLURRED LAST-ACTIVE WALLPAPER BACKDROP ----
    Rectangle {
        anchors.fill: parent
        color: root.backgroundColor
    }

    Item {
        anchors.fill: parent
        clip: true
        Image {
            id: wpImg
            anchors.centerIn: parent
            width: parent.width * 1.08
            height: parent.height * 1.08
            source: root.wallpaperSource
            fillMode: Image.PreserveAspectCrop
            asynchronous: true
            visible: root.preBlurred && status === Image.Ready
        }
        MultiEffect {
            anchors.fill: wpImg
            source: wpImg
            visible: !root.preBlurred && wpImg.status === Image.Ready
            blurEnabled: true
            blur: 0.84
            blurMax: 64
            autoPaddingEnabled: false
        }
    }

    Rectangle {
        anchors.fill: parent
        gradient: Gradient {
            GradientStop { position: 0.0; color: Qt.alpha(root.backgroundColor, 0.56) }
            GradientStop { position: 0.45; color: Qt.alpha(root.backgroundColor, 0.36) }
            GradientStop { position: 1.0; color: Qt.alpha(root.backgroundColor, 0.72) }
        }
    }

    // Global click & key capture: clicking background or typing ANY key wakes Gooba!
    focus: root.interactive
    Keys.onPressed: event => {
        if (!root.interactive) return;
        if (event.key === Qt.Key_Escape) {
            if (root.sessionMenuOpen) {
                root.sessionMenuOpen = false;
                event.accepted = true;
                return;
            }
            if (root.expanded) {
                root.collapse();
                event.accepted = true;
            }
            return;
        }
        if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) {
            if (!root.expanded) {
                root.openAndFocus("");
            } else if (!root.checking && pwdInput.text.length > 0) {
                root.submitPassword(pwdInput.text);
            }
            event.accepted = true;
            return;
        }
        if (!root.expanded && event.text.length > 0 && !(event.modifiers & (Qt.ControlModifier | Qt.AltModifier | Qt.MetaModifier))) {
            let code = event.text.charCodeAt(0);
            if (code >= 32) {
                root.openAndFocus(event.text);
                event.accepted = true;
            }
        }
    }

    MouseArea {
        anchors.fill: parent
        onClicked: {
            if (!root.interactive) return;
            if (root.sessionMenuOpen) {
                root.sessionMenuOpen = false;
                return;
            }
            if (root.expanded && pwdInput.text.length === 0 && !root.checking) {
                root.collapse();
            } else if (!root.expanded) {
                root.openAndFocus("");
            } else {
                pwdInput.forceActiveFocus();
            }
        }
    }

    // ---- UPPER-CENTER EDITORIAL CLOCK, DATE & AMBIENT WEATHER ----
    Column {
        anchors.horizontalCenter: parent.horizontalCenter
        y: Math.max(48, Math.round(root.height * 0.13))
        spacing: 4

        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            text: Qt.formatTime(root.now, root.clock24 ? "HH:mm" : "h:mm AP")
            font.family: root.fontFamily
            font.pixelSize: Math.max(64, Math.min(116, Math.round(root.height * 0.125)))
            font.weight: Font.DemiBold
            font.letterSpacing: -2
            color: root.inkColor
        }
        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            text: Qt.formatDate(root.now, "dddd · MMM dd")
            font.family: root.fontFamily
            font.pixelSize: Math.max(16, Math.min(24, Math.round(root.height * 0.024)))
            color: root.mutedColor
        }
        Row {
            visible: root.weatherText !== ""
            anchors.horizontalCenter: parent.horizontalCenter
            spacing: 7
            topPadding: 5
            AuthIcon {
                name: "weather"
                width: 17; height: 17
                color: root.accentColor
                anchors.verticalCenter: parent.verticalCenter
            }
            Text {
                text: root.weatherText
                font.family: root.fontFamily
                font.pixelSize: 15
                color: Qt.alpha(root.inkColor, 0.82)
            }
        }
    }

    // ---- INTERACTIVE GOOBA SLIME MASCOT + SEPARATING LIVING GOO CAPSULE ----
    Item {
        id: authRig
        visible: root.interactive
        width: Math.min(root.width - 32, 600)
        height: 236
        anchors.horizontalCenter: parent.horizontalCenter
        y: Math.round(root.height * 0.45)

        readonly property real eRaw: phys.expand
        readonly property real eVis: Math.max(0, eRaw)
        readonly property real eClamp: Math.max(0, Math.min(1, eRaw))
        readonly property real t: phys.time
        readonly property real idleBreathe: Math.sin(t * 2.0) * 0.018

        // Plump mochi-oval Gooba dimensions
        readonly property real slimeW: 136 * (1.0 + phys.squash * 0.16 + idleBreathe)
        readonly property real slimeH: 98 * (1.0 - phys.squash * 0.14 - idleBreathe * 0.8)

        // Smooth continuous capsule emergence from Gooba's right cheek -> detached floating goo!
        // Zero threshold jump: at e=0 capsule is tucked inside Gooba; by e=1 it floats 36px to the right.
        readonly property real targetCapW: 306
        readonly property real capW: 64 + (targetCapW - 64) * Math.min(1.06, Math.pow(eVis, 0.82))
        readonly property real capH: 98 + phys.capRipple * 6.0
        readonly property real capFloatY: (eClamp > 0.65 ? Math.sin(t * 1.95) * 3.0 * Math.min(1, (eClamp - 0.65) / 0.35) : 0)

        // Center shift keeps the whole composition balanced horizontally as it stretches
        readonly property real totalSpan: slimeW + (36 + targetCapW) * eClamp
        readonly property real slimeX: (width - totalSpan) * 0.5 + phys.shakeX * 0.55
        readonly property real baseY: height * 0.5 + 16
        readonly property real slimeY: baseY - slimeH * 0.5 + Math.sin(t * 1.7 + 0.8) * 1.4

        // Continuous horizontal offset of capsule left edge (emerges from inside slime -> detaches!)
        readonly property real capStartOffset: slimeW * 0.35
        readonly property real capEndOffset: slimeW + 36
        readonly property real capX: slimeX + capStartOffset + (capEndOffset - capStartOffset) * eVis + phys.shakeX * 0.45
        readonly property real capY: baseY - capH * 0.5 + capFloatY

        readonly property color liveAccent: phys.errFlash > 0.01
            ? Qt.rgba(
                root.accentColor.r + (0.97 - root.accentColor.r) * phys.errFlash,
                root.accentColor.g + (0.44 - root.accentColor.g) * phys.errFlash,
                root.accentColor.b + (0.44 - root.accentColor.b) * phys.errFlash,
                1.0)
            : root.accentColor

        Canvas {
            id: slimeCanvas
            anchors.fill: parent
            antialiasing: true
            renderStrategy: Canvas.Cooperative
            onWidthChanged: requestPaint()
            onHeightChanged: requestPaint()
            Component.onCompleted: requestPaint()

            onPaint: {
                let ctx = getContext("2d");
                ctx.clearRect(0, 0, width, height);
                ctx.lineJoin = "round";
                ctx.lineCap = "round";

                let e = authRig.eVis;
                let ec = authRig.eClamp;
                let t = authRig.t;
                let sx = authRig.slimeX;
                let sy = authRig.slimeY;
                let sw = authRig.slimeW;
                let sh = authRig.slimeH;
                let sCY = sy + sh * 0.5;

                let cx = authRig.capX;
                let cy = authRig.capY;
                let cw = authRig.capW;
                let ch = authRig.capH;
                let cCY = cy + ch * 0.5;

                let acc = authRig.liveAccent;
                let accBright = Qt.lighter(acc, 1.34);
                let accDeep = Qt.darker(acc, 1.38);
                let jW = phys.jelly;
                let cRip = phys.capRipple;

                // Soft feathered radial ambient aura
                if (root.glassEffect) {
                    let auraCX = sx + authRig.totalSpan * 0.5;
                    let auraR = 152 + ec * 110;
                    let aura = ctx.createRadialGradient(auraCX, authRig.baseY, 14, auraCX, authRig.baseY, auraR);
                    aura.addColorStop(0.0, Qt.alpha(acc, 0.16));
                    aura.addColorStop(0.55, Qt.alpha(acc, 0.05));
                    aura.addColorStop(1.0, "transparent");
                    ctx.fillStyle = aura;
                    ctx.fillRect(0, 0, width, height);
                }

                // ---- HELPER: Plump Mochi-Oval Gooba Slime Contour (with subtle bottom dimple!) ----
                function traceGoobaBody(x, y, w, h, rightPull) {
                    let pull = rightPull || 0;
                    let dimple = 3.2 - Math.sin(t * 2.0) * 0.6;
                    let jTop = Math.sin(t * 3.1) * jW * 3.0;
                    let jSide = Math.cos(t * 2.7) * jW * 3.2;

                    ctx.beginPath();
                    // Start at bottom-center subtle dimple
                    ctx.moveTo(x + w * 0.50, y + h - dimple);
                    // Bottom-left plump belly -> wide lower-left cheek -> rounded dome top
                    ctx.bezierCurveTo(x + w * 0.24, y + h + 3.5, x - 3 - jSide, y + h * 0.92, x - 2 - jSide, y + h * 0.58);
                    ctx.bezierCurveTo(x - 1, y + h * 0.18, x + w * 0.22, y - 1 + jTop, x + w * 0.50, y + jTop);
                    // Crown -> right shoulder -> plump lower-right cheek (pulls gently rightward while bridging)
                    ctx.bezierCurveTo(x + w * 0.78, y - 1 - jTop, x + w + 1 + pull, y + h * 0.18, x + w + 2 + pull + jSide, y + h * 0.58);
                    ctx.bezierCurveTo(x + w + 3 + pull * 0.7 + jSide, y + h * 0.92, x + w * 0.76, y + h + 3.5, x + w * 0.50, y + h - dimple);
                    ctx.closePath();
                }

                // ---- HELPER: Living Organic Floating Goo Capsule (48-point undulating liquid spline!) ----
                function traceLivingGooCapsule(x, y, w, h, animAmp) {
                    let r = Math.min(32, h * 0.46, w * 0.46);
                    let straightW = Math.max(0, w - 2 * r);
                    let straightH = Math.max(0, h - 2 * r);
                    let perim = 2 * straightW + 2 * straightH + 2 * Math.PI * r;
                    let segs = 48;
                    let pts = [];

                    for (let i = 0; i < segs; i++) {
                        let s = (i / segs) * perim;
                        let px = 0, py = 0, nx = 0, ny = 0;

                        if (s < straightW) {
                            // Top edge
                            px = x + r + s; py = y; nx = 0; ny = -1;
                        } else if (s < straightW + Math.PI * 0.5 * r) {
                            // Top-right arc
                            let a = -Math.PI * 0.5 + (s - straightW) / r;
                            nx = Math.cos(a); ny = Math.sin(a);
                            px = x + w - r + nx * r; py = y + r + ny * r;
                        } else if (s < straightW + Math.PI * 0.5 * r + straightH) {
                            // Right edge
                            let d = s - (straightW + Math.PI * 0.5 * r);
                            px = x + w; py = y + r + d; nx = 1; ny = 0;
                        } else if (s < straightW + Math.PI * r + straightH) {
                            // Bottom-right arc
                            let a = (s - (straightW + Math.PI * 0.5 * r + straightH)) / r;
                            nx = Math.cos(a); ny = Math.sin(a);
                            px = x + w - r + nx * r; py = y + h - r + ny * r;
                        } else if (s < 2 * straightW + Math.PI * r + straightH) {
                            // Bottom edge
                            let d = s - (straightW + Math.PI * r + straightH);
                            px = x + w - r - d; py = y + h; nx = 0; ny = 1;
                        } else if (s < 2 * straightW + Math.PI * 1.5 * r + straightH) {
                            // Bottom-left arc
                            let a = Math.PI * 0.5 + (s - (2 * straightW + Math.PI * r + straightH)) / r;
                            nx = Math.cos(a); ny = Math.sin(a);
                            px = x + r + nx * r; py = y + h - r + ny * r;
                        } else if (s < 2 * straightW + Math.PI * 1.5 * r + 2 * straightH) {
                            // Left edge
                            let d = s - (2 * straightW + Math.PI * 1.5 * r + straightH);
                            px = x; py = y + h - r - d; nx = -1; ny = 0;
                        } else {
                            // Top-left arc
                            let a = Math.PI + (s - (2 * straightW + Math.PI * 1.5 * r + 2 * straightH)) / r;
                            nx = Math.cos(a); ny = Math.sin(a);
                            px = x + r + nx * r; py = y + r + ny * r;
                        }

                        // Organic multi-harmonic liquid idle wave + elastic recoil ripple!
                        let theta = (i / segs) * Math.PI * 2.0;
                        let idleWave = (1.65 * Math.sin(theta * 3.0 + t * 2.2)
                                      + 1.05 * Math.sin(theta * 5.0 - t * 1.65)
                                      + 0.60 * Math.cos(theta * 7.0 + t * 2.9)) * animAmp;
                        let snapWave = Math.sin(theta * 4.0 + t * 6.5) * cRip * 5.5;
                        let disp = idleWave + snapWave;
                        pts.push({ x: px + nx * disp, y: py + ny * disp });
                    }

                    ctx.beginPath();
                    let pLast = pts[segs - 1];
                    let p0 = pts[0];
                    ctx.moveTo((pLast.x + p0.x) * 0.5, (pLast.y + p0.y) * 0.5);
                    for (let i = 0; i < segs; i++) {
                        let cur = pts[i];
                        let nxt = pts[(i + 1) % segs];
                        ctx.quadraticCurveTo(cur.x, cur.y, (cur.x + nxt.x) * 0.5, (cur.y + nxt.y) * 0.5);
                    }
                    ctx.closePath();
                }

                // ---- HELPER: Paint translucent frosted goo fill + inner sheen + rim ----
                function paintGooSurface(traceFn, gxTop, gxBot, isMascot) {
                    if (root.glassEffect) {
                        traceFn();
                        ctx.strokeStyle = Qt.alpha(acc, 0.11);
                        ctx.lineWidth = 11;
                        ctx.stroke();

                        traceFn();
                        ctx.strokeStyle = Qt.alpha(acc, 0.24);
                        ctx.lineWidth = 4.2;
                        ctx.stroke();
                    }

                    traceFn();
                    let baseAlpha = Math.max(0.50, Math.min(0.95, root.surfaceOpacity));
                    let fillG = ctx.createLinearGradient(0, gxTop, 0, gxBot);
                    if (isMascot) {
                        // Luminous translucent Gooba jelly gradient (bright crown -> rich mid -> cool deep base)
                        fillG.addColorStop(0.0, Qt.alpha(accBright, Math.min(0.92, baseAlpha * 0.62 + 0.26)));
                        fillG.addColorStop(0.45, Qt.alpha(acc, Math.min(0.88, baseAlpha * 0.54 + 0.22)));
                        fillG.addColorStop(1.0, Qt.alpha(Qt.darker(root.backgroundColor, 0.85), Math.min(0.94, baseAlpha * 0.92)));
                    } else {
                        // Sleek frosted dark-glass goo capsule so password dots & username pop crisply
                        fillG.addColorStop(0.0, Qt.alpha(Qt.lighter(root.cardColor, 1.16), baseAlpha));
                        fillG.addColorStop(0.55, Qt.alpha(root.backgroundColor, baseAlpha * 0.96));
                        fillG.addColorStop(1.0, Qt.alpha(accDeep, Math.min(0.94, baseAlpha * 0.72 + 0.18)));
                    }
                    ctx.fillStyle = fillG;
                    ctx.fill();

                    // Inner organic translucent goo clouds & crown specular sheen
                    ctx.save();
                    traceFn();
                    ctx.clip();

                    if (isMascot) {
                        // Subtle inner jelly patches (centered properly for Qt Context2D.ellipse!)
                        function centeredOval(ox, oy, rx, ry, rot) {
                            ctx.save();
                            ctx.translate(ox, oy);
                            if (rot) ctx.rotate(rot);
                            ctx.beginPath();
                            ctx.ellipse(-rx, -ry, rx * 2, ry * 2);
                            ctx.restore();
                        }
                        let driftX = Math.sin(t * 1.1) * 3.0;
                        let driftY = Math.cos(t * 1.3) * 2.0;

                        centeredOval(sx + sw * 0.30 + driftX, sy + sh * 0.34 + driftY, sw * 0.22, sh * 0.18, -0.22);
                        ctx.fillStyle = Qt.alpha(accBright, 0.20);
                        ctx.fill();

                        centeredOval(sx + sw * 0.72 - driftX * 0.8, sy + sh * 0.36 - driftY, sw * 0.18, sh * 0.20, 0.30);
                        ctx.fillStyle = Qt.alpha(accBright, 0.16);
                        ctx.fill();

                        centeredOval(sx + sw * 0.48 + driftX * 0.6, sy + sh * 0.80, sw * 0.28, sh * 0.15, 0.05);
                        ctx.fillStyle = Qt.alpha(accDeep, 0.22);
                        ctx.fill();

                        // Glossy dome crown highlight
                        let crownG = ctx.createLinearGradient(0, sy, 0, sy + sh * 0.36);
                        crownG.addColorStop(0.0, Qt.alpha("#ffffff", 0.28));
                        crownG.addColorStop(1.0, "transparent");
                        ctx.fillStyle = crownG;
                        ctx.fillRect(sx - 8, sy - 4, sw + 16, sh * 0.40);
                    } else if (root.glassEffect) {
                        // Floating goo capsule inner top glass highlight + drifting bottom slime shimmer
                        let topS = ctx.createLinearGradient(0, cy - 4, 0, cy + 32);
                        topS.addColorStop(0.0, Qt.alpha(accBright, 0.24));
                        topS.addColorStop(1.0, "transparent");
                        ctx.fillStyle = topS;
                        ctx.fillRect(cx - 10, cy - 6, cw + 20, 38);

                        // Gentle living inner caustic wave at bottom of the detached goo capsule
                        let waveY = cy + ch - 18;
                        ctx.beginPath();
                        ctx.moveTo(cx - 8, cy + ch + 8);
                        for (let wx = cx - 8; wx <= cx + cw + 8; wx += 14) {
                            let wu = (wx - cx) / Math.max(1, cw);
                            let wy = waveY + Math.sin(wu * 6.5 + t * 2.4) * 3.8 + Math.cos(wu * 10.5 - t * 1.7) * 2.0;
                            ctx.lineTo(wx, wy);
                        }
                        ctx.lineTo(cx + cw + 8, cy + ch + 8);
                        ctx.closePath();
                        let poolG = ctx.createLinearGradient(0, waveY - 6, 0, cy + ch + 4);
                        poolG.addColorStop(0.0, Qt.alpha(accBright, 0.22));
                        poolG.addColorStop(1.0, Qt.alpha(acc, 0.06));
                        ctx.fillStyle = poolG;
                        ctx.fill();
                    }
                    ctx.restore();

                    // Crisp luminous rim
                    traceFn();
                    ctx.strokeStyle = Qt.alpha(accBright, root.glassEffect ? 0.85 : 0.60);
                    ctx.lineWidth = isMascot ? 2.1 : 1.8;
                    ctx.stroke();
                }

                // ---- DRAW LAYER 1: CONCAVE METABALL STRETCH BRIDGE (only while e in 0.04 .. detachThreshold) ----
                let isBridging = e > 0.04 && e < root.detachThreshold;
                if (isBridging) {
                    // Bridge progress: thick near e=0.25, stretches thin & taut as e approaches detachThreshold!
                    let bProg = (e - 0.04) / (root.detachThreshold - 0.04);
                    let thinFactor = Math.max(0.06, 1.0 - Math.pow(bProg, 1.45));
                    let sAnchorX = sx + sw * 0.78;
                    let cAnchorX = cx + Math.min(28, cw * 0.25);
                    let midX = (sAnchorX + cAnchorX) * 0.5;
                    let midY = (sCY + cCY) * 0.5;
                    let waist = Math.max(2.5, 28.0 * thinFactor);
                    let flareS = Math.min(sh * 0.36, 30.0 * (0.45 + 0.55 * thinFactor));
                    let flareC = Math.min(ch * 0.36, 28.0 * (0.45 + 0.55 * thinFactor));
                    let jOff = Math.sin(t * 5.0) * jW * 4.5;

                    function traceBridge() {
                        ctx.beginPath();
                        ctx.moveTo(sAnchorX, sCY - flareS);
                        ctx.bezierCurveTo(midX - 4, midY - waist + jOff, midX + 4, midY - waist + jOff, cAnchorX, cCY - flareC);
                        ctx.lineTo(cAnchorX, cCY + flareC);
                        ctx.bezierCurveTo(midX + 4, midY + waist - jOff, midX - 4, midY + waist - jOff, sAnchorX, sCY + flareS);
                        ctx.closePath();
                    }

                    // Soft glow + liquid bridge fill + subtle concave rim lines
                    if (root.glassEffect) {
                        traceBridge();
                        ctx.strokeStyle = Qt.alpha(acc, 0.20 * thinFactor);
                        ctx.lineWidth = 6;
                        ctx.stroke();
                    }
                    traceBridge();
                    let brG = ctx.createLinearGradient(sAnchorX, 0, cAnchorX, 0);
                    brG.addColorStop(0.0, Qt.alpha(acc, 0.65));
                    brG.addColorStop(0.5, Qt.alpha(accBright, 0.55));
                    brG.addColorStop(1.0, Qt.alpha(root.cardColor, 0.82));
                    ctx.fillStyle = brG;
                    ctx.fill();

                    // Top & bottom glowing concave liquid meniscus edges
                    ctx.beginPath();
                    ctx.moveTo(sAnchorX + 8, sCY - flareS * 0.85);
                    ctx.bezierCurveTo(midX - 4, midY - waist + jOff, midX + 4, midY - waist + jOff, cAnchorX - 6, cCY - flareC * 0.85);
                    ctx.moveTo(sAnchorX + 8, sCY + flareS * 0.85);
                    ctx.bezierCurveTo(midX - 4, midY + waist - jOff, midX + 4, midY + waist - jOff, cAnchorX - 6, cCY + flareC * 0.85);
                    ctx.strokeStyle = Qt.alpha(accBright, 0.72);
                    ctx.lineWidth = 1.8;
                    ctx.stroke();
                }

                // ---- DRAW LAYER 2: EMERGING / DETACHED LIVING GOO CAPSULE ----
                if (e > 0.03) {
                    let capAlpha = Math.min(1.0, e / 0.16);
                    let livingAmp = e >= root.detachThreshold ? 1.0 : Math.max(0.3, e);
                    ctx.save();
                    ctx.globalAlpha = capAlpha;
                    paintGooSurface(function() {
                        traceLivingGooCapsule(cx, cy, cw, ch, livingAmp);
                    }, cy - 6, cy + ch + 8, false);
                    ctx.restore();
                }

                // ---- DRAW LAYER 3: STEPPED JOYSTICK ANTENNA (behind Gooba's crown seam!) ----
                let baseAX = sx + sw * 0.25;
                let baseAY = sy + 10;
                let antAngle = -0.58 + phys.antenna * 0.22 + phys.jelly * 0.20 + Math.sin(t * 1.9) * 0.03;

                ctx.save();
                ctx.translate(baseAX, baseAY);
                ctx.rotate(antAngle);

                // Tier 1 (lower wider socket base) & Tier 2 (upper narrower collar) — matches official art!
                let collarDark = Qt.darker(root.cardColor, 1.35);
                let collarMid = Qt.lighter(root.cardColor, 1.25);

                ctx.beginPath();
                ctx.roundedRect(-14, -7, 28, 12, 4, 4);
                ctx.fillStyle = collarDark;
                ctx.fill();
                ctx.strokeStyle = Qt.alpha(accBright, 0.55);
                ctx.lineWidth = 1.4;
                ctx.stroke();

                ctx.beginPath();
                ctx.roundedRect(-10, -14, 20, 9, 3.5, 3.5);
                ctx.fillStyle = collarMid;
                ctx.fill();
                ctx.strokeStyle = Qt.alpha(accBright, 0.55);
                ctx.lineWidth = 1.3;
                ctx.stroke();

                // Metallic/glass tapered stalk
                ctx.beginPath();
                ctx.moveTo(-4.2, -14);
                ctx.lineTo(-3.2, -37);
                ctx.lineTo(3.2, -37);
                ctx.lineTo(4.2, -14);
                ctx.closePath();
                let stalkG = ctx.createLinearGradient(-4, 0, 4, 0);
                stalkG.addColorStop(0.0, Qt.alpha(root.mutedColor, 0.85));
                stalkG.addColorStop(0.5, Qt.alpha(root.inkColor, 0.90));
                stalkG.addColorStop(1.0, Qt.alpha(collarDark, 0.95));
                ctx.fillStyle = stalkG;
                ctx.fill();
                ctx.strokeStyle = Qt.alpha(accBright, 0.50);
                ctx.lineWidth = 1.2;
                ctx.stroke();

                // Big glossy glowing joystick orb (r = 11.5)
                let orbY = -44;
                if (root.glassEffect) {
                    ctx.beginPath();
                    ctx.arc(0, orbY, 16, 0, Math.PI * 2);
                    ctx.fillStyle = Qt.alpha(acc, 0.22);
                    ctx.fill();
                }
                let orbG = ctx.createRadialGradient(-3.5, orbY - 4, 2, 0, orbY, 12);
                orbG.addColorStop(0.0, Qt.lighter(acc, 1.55));
                orbG.addColorStop(0.55, acc);
                orbG.addColorStop(1.0, accDeep);
                ctx.beginPath();
                ctx.arc(0, orbY, 11.5, 0, Math.PI * 2);
                ctx.fillStyle = orbG;
                ctx.fill();
                ctx.strokeStyle = Qt.alpha(accBright, 0.85);
                ctx.lineWidth = 1.8;
                ctx.stroke();

                // Glossy curved specular highlight on orb (like official art!)
                ctx.beginPath();
                ctx.arc(0, orbY, 7.6, -Math.PI * 0.42, -Math.PI * 0.08);
                ctx.strokeStyle = Qt.alpha("#ffffff", 0.78);
                ctx.lineWidth = 2.6;
                ctx.stroke();
                ctx.restore();

                // ---- DRAW LAYER 4: PLUMP MOCHI-OVAL GOOBA BODY ----
                let rightPull = isBridging ? (8.0 * Math.sin((e / root.detachThreshold) * Math.PI)) : 0;
                paintGooSurface(function() {
                    traceGoobaBody(sx, sy, sw, sh, rightPull);
                }, sy - 4, sy + sh + 6, true);

                // ---- DRAW LAYER 5: BIG EXPRESSIVE GOOBA GLASSES & CHILL HALF-LIDDED WHITE EYES ----
                let lookX = ec * 2.2 + phys.jelly * 1.4;
                let faceCX = sx + sw * 0.50 + lookX;
                let faceCY = sy + sh * 0.56;

                let lensW = 42;
                let lensH = 33;
                let bridgeW = 11;
                let lX = faceCX - bridgeW * 0.5 - lensW;
                let rX = faceCX + bridgeW * 0.5;
                let gTop = faceCY - lensH * 0.52;
                let gBot = gTop + lensH;
                let frameInk = "#0b0d14";
                let frameRim = Qt.alpha(accBright, 0.35);

                // Side temple arms extending cleanly to Gooba's outer edges
                ctx.beginPath();
                ctx.moveTo(sx + 1, gTop + 9);
                ctx.lineTo(lX + 1, gTop + 3);
                ctx.moveTo(rX + lensW - 1, gTop + 3);
                ctx.lineTo(sx + sw - 1 + rightPull * 0.4, gTop + 9);
                ctx.strokeStyle = frameInk;
                ctx.lineWidth = 3.2;
                ctx.stroke();

                function drawGoobaLensAndEye(lx, isLeft) {
                    let rx = lx + lensW;
                    // Subtle trapezoid taper inward toward nose/bottom like official Gooba art
                    let bL = isLeft ? lx + 3 : lx + 2;
                    let bR = isLeft ? rx - 2 : rx - 3;

                    // 1. Subtle tinted glass fill + diagonal white reflection streaks inside lens
                    ctx.save();
                    ctx.beginPath();
                    ctx.moveTo(lx, gTop + 2);
                    ctx.lineTo(rx, gTop + 2);
                    ctx.lineTo(bR, gBot - 4);
                    ctx.quadraticCurveTo((bL + bR) * 0.5, gBot + 2, bL, gBot - 4);
                    ctx.closePath();
                    ctx.fillStyle = Qt.alpha("#ffffff", 0.08);
                    ctx.fill();
                    ctx.clip();

                    // Big crisp white U-shaped eye peeking under the chill flat eyelid!
                    let eyeCX = (lx + rx) * 0.5 + ec * 4.5;
                    let eyeTop = gTop + 6;
                    let eyeW = 17;
                    let eyeH = Math.max(1.5, 20 * (1.0 - phys.blink * 0.92));
                    ctx.beginPath();
                    ctx.moveTo(eyeCX - eyeW * 0.5, eyeTop);
                    ctx.lineTo(eyeCX + eyeW * 0.5, eyeTop);
                    ctx.bezierCurveTo(eyeCX + eyeW * 0.56, eyeTop + eyeH * 0.85, eyeCX + eyeW * 0.28, eyeTop + eyeH, eyeCX, eyeTop + eyeH);
                    ctx.bezierCurveTo(eyeCX - eyeW * 0.28, eyeTop + eyeH, eyeCX - eyeW * 0.56, eyeTop + eyeH * 0.85, eyeCX - eyeW * 0.5, eyeTop);
                    ctx.closePath();
                    ctx.fillStyle = "#ffffff";
                    ctx.fill();
                    ctx.strokeStyle = frameInk;
                    ctx.lineWidth = 2.4;
                    ctx.stroke();

                    // Diagonal glossy lens shine streaks (just like official Gooba art!)
                    ctx.beginPath();
                    ctx.moveTo(lx + 4, gTop + 14);
                    ctx.lineTo(lx + 18, gBot + 2);
                    ctx.strokeStyle = Qt.alpha("#ffffff", 0.24);
                    ctx.lineWidth = 5.5;
                    ctx.stroke();

                    ctx.beginPath();
                    ctx.moveTo(lx + 24, gTop + 4);
                    ctx.lineTo(rx + 2, gBot - 2);
                    ctx.strokeStyle = Qt.alpha("#ffffff", 0.16);
                    ctx.lineWidth = 3.2;
                    ctx.stroke();
                    ctx.restore();

                    // 2. Iconic thick flat chill brow / top eyelid bar
                    ctx.beginPath();
                    ctx.moveTo(lx + 4, gTop + 6);
                    ctx.lineTo(rx - 4, gTop + 6);
                    ctx.strokeStyle = frameInk;
                    ctx.lineWidth = 4.2;
                    ctx.stroke();

                    // 3. Bold open-top / U-shaped rectangular frame outline
                    ctx.beginPath();
                    ctx.moveTo(lx, gTop - 1);
                    ctx.lineTo(bL, gBot - 4);
                    ctx.quadraticCurveTo((bL + bR) * 0.5, gBot + 1.5, bR, gBot - 4);
                    ctx.lineTo(rx, gTop - 1);
                    if (root.glassEffect) {
                        ctx.strokeStyle = frameRim;
                        ctx.lineWidth = 5.6;
                        ctx.stroke();
                    }
                    ctx.strokeStyle = frameInk;
                    ctx.lineWidth = 3.4;
                    ctx.stroke();
                }

                drawGoobaLensAndEye(lX, true);
                drawGoobaLensAndEye(rX, false);

                // Bold curved glasses nose bridge
                ctx.beginPath();
                ctx.moveTo(lX + lensW - 1, gTop + 7);
                ctx.quadraticCurveTo(faceCX, gTop + 2.5, rX + 1, gTop + 7);
                ctx.lineTo(rX + 1, gTop + 13);
                ctx.quadraticCurveTo(faceCX, gTop + 9, lX + lensW - 1, gTop + 13);
                ctx.closePath();
                ctx.fillStyle = frameInk;
                ctx.fill();
            }
        }

        // Direct click area on the Gooba Slime mascot itself
        MouseArea {
            x: authRig.slimeX - 12
            y: authRig.slimeY - 34
            width: authRig.slimeW + 24
            height: authRig.slimeH + 44
            cursorShape: Qt.PointingHandCursor
            onClicked: {
                if (!root.expanded) {
                    root.openAndFocus("");
                } else {
                    root.poke(0.28);
                    pwdInput.forceActiveFocus();
                }
            }
        }

        // Detached Floating Goo Auth Capsule Content (pre-mounted at opacity 0 for zero first-click hitch!)
        Item {
            id: capsuleContent
            x: authRig.capX + 18
            y: authRig.capY + 13
            width: Math.max(0, authRig.capW - 36)
            height: Math.max(0, authRig.capH - 26)
            opacity: Math.max(0, Math.min(1, (authRig.eClamp - 0.52) / 0.40))
            enabled: root.expanded

            // Block background click dismissal when clicking inside the floating goo capsule
            MouseArea { anchors.fill: parent; enabled: capsuleContent.enabled; onClicked: pwdInput.forceActiveFocus() }

            ColumnLayout {
                anchors.fill: parent
                spacing: 8

                RowLayout {
                    Layout.fillWidth: true
                    spacing: 8

                    Item {
                        Layout.preferredWidth: userLbl.implicitWidth + (root.canCycleUser ? 14 : 0)
                        Layout.preferredHeight: 22
                        Text {
                            id: userLbl
                            anchors.verticalCenter: parent.verticalCenter
                            text: root.username
                            font.family: root.fontFamily
                            font.pixelSize: 16
                            font.bold: true
                            color: root.inkColor
                        }
                        MouseArea {
                            anchors.fill: parent
                            enabled: capsuleContent.enabled && root.canCycleUser
                            cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
                            onClicked: { root.cycleUser(); root.poke(0.18); }
                        }
                    }

                    Rectangle {
                        visible: root.sessionName !== ""
                        Layout.preferredWidth: sessLbl.implicitWidth + 14
                        Layout.preferredHeight: 20
                        radius: 10
                        color: sessMouse.containsMouse ? Qt.alpha(root.accentColor, 0.28) : Qt.alpha(root.accentColor, 0.16)
                        border.width: 1
                        border.color: Qt.alpha(root.accentColor, 0.38)
                        Text {
                            id: sessLbl
                            anchors.centerIn: parent
                            text: root.sessionName
                            font.family: root.fontFamily
                            font.pixelSize: 10
                            font.bold: true
                            color: root.accentColor
                        }
                        MouseArea {
                            id: sessMouse
                            anchors.fill: parent
                            hoverEnabled: capsuleContent.enabled && root.canCycleSession
                            enabled: capsuleContent.enabled && root.canCycleSession
                            cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
                            onClicked: {
                                if (root.sessionsList && root.sessionsList.length > 1) root.sessionMenuOpen = !root.sessionMenuOpen;
                                else root.cycleSession();
                                root.poke(0.18);
                            }
                        }
                    }

                    Item { Layout.fillWidth: true }

                    Rectangle {
                        visible: root.layoutName !== ""
                        Layout.preferredWidth: Math.max(28, layLbl.implicitWidth + 12)
                        Layout.preferredHeight: 20
                        radius: 6
                        color: layMouse.containsMouse && root.canSwitchLayout ? Qt.alpha(root.accentColor, 0.24) : Qt.alpha(root.inkColor, 0.08)
                        border.width: 1
                        border.color: Qt.alpha(root.accentColor, layMouse.containsMouse && root.canSwitchLayout ? 0.65 : 0.26)
                        Text {
                            id: layLbl
                            anchors.centerIn: parent
                            text: root.layoutName
                            font.family: root.fontFamily
                            font.pixelSize: 10
                            font.bold: true
                            color: layMouse.containsMouse && root.canSwitchLayout ? root.accentColor : root.mutedColor
                        }
                        MouseArea {
                            id: layMouse
                            anchors.fill: parent
                            hoverEnabled: capsuleContent.enabled && root.canSwitchLayout
                            enabled: capsuleContent.enabled && root.canSwitchLayout
                            cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
                            onClicked: { root.cycleLayout(); root.poke(0.14); }
                        }
                    }
                }

                Rectangle {
                    Layout.fillWidth: true
                    Layout.preferredHeight: 40
                    radius: 20
                    color: Qt.alpha(Qt.darker(root.backgroundColor, 1.35), 0.78)
                    border.width: 1.3
                    border.color: Qt.alpha(authRig.liveAccent, pwdInput.activeFocus ? 0.78 : 0.44)

                    TextInput {
                        id: pwdInput
                        anchors.left: parent.left
                        anchors.leftMargin: 16
                        anchors.right: submitBtn.left
                        anchors.rightMargin: 8
                        anchors.verticalCenter: parent.verticalCenter
                        echoMode: TextInput.Password
                        passwordCharacter: "•"
                        color: root.inkColor
                        selectionColor: Qt.alpha(root.accentColor, 0.35)
                        font.family: root.fontFamily
                        font.pixelSize: 14
                        clip: true
                        enabled: capsuleContent.enabled && !root.checking
                        onTextEdited: {
                            if (root.errorText !== "") root.errorText = "";
                            root.poke(0.16);
                        }
                        Keys.onReturnPressed: {
                            if (!root.checking && text.length > 0) root.submitPassword(text);
                        }
                        Keys.onEnterPressed: {
                            if (!root.checking && text.length > 0) root.submitPassword(text);
                        }
                        Keys.onEscapePressed: root.collapse()
                    }

                    Text {
                        visible: pwdInput.text.length === 0
                        anchors.left: parent.left
                        anchors.leftMargin: 16
                        anchors.verticalCenter: parent.verticalCenter
                        text: root.checking ? "Verifying..." : "Enter password..."
                        font.family: root.fontFamily
                        font.pixelSize: 13
                        color: root.mutedColor
                    }

                    Rectangle {
                        id: submitBtn
                        width: 32; height: 32; radius: 16
                        anchors.right: parent.right
                        anchors.rightMargin: 4
                        anchors.verticalCenter: parent.verticalCenter
                        color: root.checking ? Qt.alpha(root.accentColor, 0.45) : (submitMouse.containsMouse ? Qt.lighter(root.accentColor, 1.12) : root.accentColor)
                        Behavior on color { ColorAnimation { duration: 110 } }
                        Text {
                            anchors.centerIn: parent
                            text: root.checking ? "…" : "→"
                            font.pixelSize: 16
                            font.bold: true
                            color: root.backgroundColor
                        }
                        MouseArea {
                            id: submitMouse
                            anchors.fill: parent
                            hoverEnabled: capsuleContent.enabled
                            enabled: capsuleContent.enabled
                            cursorShape: Qt.PointingHandCursor
                            onClicked: if (!root.checking && pwdInput.text.length > 0) root.submitPassword(pwdInput.text)
                        }
                    }
                }
            }
        }

        // Subtle Idle Hint OR Error Status beneath the mascot
        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            y: authRig.baseY + authRig.slimeH * 0.5 + 22
            text: root.errorText !== "" ? root.errorText : (root.loginMode ? "Click or type to sign in" : "Click or type to unlock")
            font.family: root.fontFamily
            font.pixelSize: 12
            font.bold: root.errorText !== ""
            color: root.errorText !== "" ? "#f87171" : Qt.alpha(root.mutedColor, 0.85)
            opacity: root.errorText !== "" ? 1.0 : Math.max(0, 1.0 - authRig.eClamp * 2.4)
        }
    }

    // ---- BOTTOM AMBIENT NOW-PLAYING PILL (Lock mode) ----
    Rectangle {
        visible: root.interactive && !root.loginMode && root.mediaTitle !== ""
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.bottom: parent.bottom
        anchors.bottomMargin: 28
        width: Math.min(root.width - 48, Math.max(210, mediaRow.implicitWidth + 32))
        height: 44
        radius: 22
        color: Qt.alpha(root.cardColor, Math.max(0.55, root.surfaceOpacity * 0.88))
        border.width: 1
        border.color: Qt.alpha(root.accentColor, root.glassEffect ? 0.42 : 0.25)

        RowLayout {
            id: mediaRow
            anchors.centerIn: parent
            spacing: 10
            AuthIcon { name: "media"; width: 17; height: 17; color: root.accentColor }
            Text {
                text: root.mediaArtist !== "" ? (root.mediaTitle + " · " + root.mediaArtist) : root.mediaTitle
                font.family: root.fontFamily
                font.pixelSize: 12
                color: root.inkColor
                elide: Text.ElideRight
                Layout.maximumWidth: 260
            }
            Item {
                Layout.preferredWidth: 26; Layout.preferredHeight: 26
                Rectangle {
                    anchors.fill: parent; radius: 13
                    color: mpMouse.containsMouse ? Qt.alpha(root.accentColor, 0.28) : Qt.alpha(root.accentColor, 0.14)
                }
                AuthIcon { anchors.centerIn: parent; name: root.mediaPlaying ? "pause" : "play"; width: 13; height: 13; color: root.accentColor }
                MouseArea { id: mpMouse; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: root.toggleMedia() }
            }
        }
    }

    // ---- DESKTOP ENVIRONMENT PICKER POPUP (Login mode, floats above bottom pill) ----
    Rectangle {
        id: sessionPicker
        visible: root.interactive && root.loginMode && root.sessionMenuOpen && root.sessionsList && root.sessionsList.length > 0
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.bottom: loginBar.top
        anchors.bottomMargin: 10
        width: Math.min(root.width - 40, Math.max(296, sessCol.implicitWidth + 24))
        height: sessCol.implicitHeight + 20
        radius: 18
        color: Qt.alpha(root.cardColor, 0.96)
        border.width: 1.2
        border.color: Qt.alpha(root.accentColor, root.glassEffect ? 0.52 : 0.30)
        z: 10

        MouseArea { anchors.fill: parent }

        ColumnLayout {
            id: sessCol
            anchors.fill: parent
            anchors.margins: 10
            spacing: 4

            Text {
                text: "DESKTOP ENVIRONMENT"
                font.family: root.fontFamily
                font.pixelSize: 10
                font.bold: true
                font.letterSpacing: 0.8
                color: root.mutedColor
                Layout.leftMargin: 8
                Layout.bottomMargin: 2
            }

            Repeater {
                model: root.sessionsList || []
                delegate: Rectangle {
                    required property var modelData
                    required property int index
                    readonly property bool isSelected: index === root.currentSessionIndex
                    Layout.fillWidth: true
                    Layout.preferredHeight: 34
                    Layout.minimumWidth: 268
                    radius: 11
                    color: isSelected
                        ? Qt.alpha(root.accentColor, 0.24)
                        : spMouse.containsMouse ? Qt.alpha(root.accentColor, 0.12) : "transparent"
                    border.width: isSelected ? 1 : 0
                    border.color: Qt.alpha(root.accentColor, 0.55)

                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: 10
                        anchors.rightMargin: 10
                        spacing: 8
                        Rectangle {
                            width: 7; height: 7; radius: 3.5
                            color: isSelected ? root.accentColor : Qt.alpha(root.mutedColor, 0.35)
                        }
                        Text {
                            text: modelData.name || "Session"
                            font.family: root.fontFamily
                            font.pixelSize: 12
                            font.bold: isSelected
                            color: isSelected ? root.inkColor : Qt.alpha(root.inkColor, 0.85)
                            Layout.fillWidth: true
                            elide: Text.ElideRight
                        }
                        Text {
                            visible: !!modelData.type
                            text: String(modelData.type || "").toUpperCase()
                            font.family: root.fontFamily
                            font.pixelSize: 9
                            font.bold: true
                            color: root.mutedColor
                        }
                    }

                    MouseArea {
                        id: spMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            root.selectSession(index);
                            root.sessionMenuOpen = false;
                            root.poke(0.18);
                        }
                    }
                }
            }
        }
    }

    // ---- BOTTOM SESSION, KEYBOARD LAYOUT & POWER PILL (Login mode) ----
    Rectangle {
        id: loginBar
        visible: root.interactive && root.loginMode
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.bottom: parent.bottom
        anchors.bottomMargin: 18
        width: Math.min(root.width - 36, powerRow.implicitWidth + 28)
        height: 44
        radius: 22
        color: Qt.alpha(root.cardColor, Math.max(0.60, root.surfaceOpacity * 0.90))
        border.width: 1.2
        border.color: Qt.alpha(root.accentColor, root.glassEffect ? 0.48 : 0.28)

        RowLayout {
            id: powerRow
            anchors.centerIn: parent
            spacing: 10

            // Desktop environment selector pill
            Rectangle {
                Layout.preferredWidth: deRow.implicitWidth + 16
                Layout.preferredHeight: 30
                radius: 15
                color: root.sessionMenuOpen || deBtn.containsMouse ? Qt.alpha(root.accentColor, 0.22) : "transparent"
                RowLayout {
                    id: deRow
                    anchors.centerIn: parent
                    spacing: 6
                    Text {
                        text: root.sessionName
                        font.family: root.fontFamily
                        font.pixelSize: 12
                        font.bold: true
                        color: root.accentColor
                    }
                    Text {
                        visible: root.canCycleSession
                        text: root.sessionMenuOpen ? "▾" : "▴"
                        font.pixelSize: 11
                        color: root.mutedColor
                    }
                }
                MouseArea {
                    id: deBtn
                    anchors.fill: parent
                    hoverEnabled: root.canCycleSession
                    enabled: root.canCycleSession
                    cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
                    onClicked: {
                        if (root.sessionsList && root.sessionsList.length > 1) root.sessionMenuOpen = !root.sessionMenuOpen;
                        else root.cycleSession();
                    }
                }
            }

            Rectangle { visible: root.layoutName !== ""; width: 1; height: 16; color: Qt.alpha(root.accentColor, 0.28) }

            // Keyboard layout switcher pill
            Rectangle {
                visible: root.layoutName !== ""
                Layout.preferredWidth: Math.max(38, kbLbl.implicitWidth + 16)
                Layout.preferredHeight: 30
                radius: 15
                color: kbBtn.containsMouse && root.canSwitchLayout ? Qt.alpha(root.accentColor, 0.22) : "transparent"
                Text {
                    id: kbLbl
                    anchors.centerIn: parent
                    text: root.layoutName
                    font.family: root.fontFamily
                    font.pixelSize: 11
                    font.bold: true
                    color: kbBtn.containsMouse && root.canSwitchLayout ? root.accentColor : root.inkColor
                }
                MouseArea {
                    id: kbBtn
                    anchors.fill: parent
                    hoverEnabled: root.canSwitchLayout
                    enabled: root.canSwitchLayout
                    cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
                    onClicked: { root.cycleLayout(); root.poke(0.14); }
                }
            }

            Rectangle { width: 1; height: 16; color: Qt.alpha(root.accentColor, 0.28) }
            Repeater {
                model: [{id: "suspend", icon: "suspend"}, {id: "reboot", icon: "reboot"}, {id: "poweroff", icon: "session"}]
                delegate: Item {
                    required property var modelData
                    Layout.preferredWidth: 30; Layout.preferredHeight: 30
                    Rectangle {
                        anchors.fill: parent; radius: 15
                        color: pBtn.containsMouse ? Qt.alpha(root.accentColor, 0.22) : "transparent"
                    }
                    AuthIcon { anchors.centerIn: parent; name: modelData.icon; width: 17; height: 17; color: pBtn.containsMouse ? root.accentColor : root.inkColor }
                    MouseArea { id: pBtn; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: root.powerAction(modelData.id) }
                }
            }
        }
    }
}
