//@ pragma UseQApplication
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Services.Greetd

ShellRoot {
    id: root

    property var greeterState: ({
        user: "gooba",
        palette: { accent: "#a5b4fc", background: "#0f1220", card: "#161a2c", text: "#f1f4ff", muted: "#98a1c2" },
        appearance: { opacity: 0.84, glassEffect: true, font: "Inter", reducedMotion: false },
        clock24: true,
        blurredWallpaper: "",
        weather: "",
        sessions: [{ name: "Hyprland", exec: "/usr/bin/start-hyprland", type: "wayland" }],
        keyboard: { layouts: ["us", "latam"], variants: ["", ""], labels: ["US", "LATAM"], options: "grp:alt_shift_toggle" }
    })

    property var users: ["gooba"]
    property int userIndex: 0
    property int sessionIndex: 0
    property int layoutIndex: 0
    property string liveLayoutLabel: ""
    property string activeScreen: ""
    property bool checking: false
    property string pendingPassword: ""
    property string lastError: ""
    property int errorSerial: 0

    readonly property var sessions: (greeterState.sessions && greeterState.sessions.length > 0)
        ? greeterState.sessions
        : [{ name: "Hyprland", exec: "/usr/bin/start-hyprland", type: "wayland" }]
    readonly property var layoutLabels: (greeterState.keyboard && greeterState.keyboard.labels && greeterState.keyboard.labels.length > 0)
        ? greeterState.keyboard.labels
        : ["US"]
    readonly property string displayLayout: liveLayoutLabel !== ""
        ? liveLayoutLabel
        : (layoutLabels[layoutIndex % layoutLabels.length] || "US")
    readonly property string currentUser: users.length > 0 ? users[userIndex % users.length] : (greeterState.user || "gooba")
    readonly property var currentSession: sessions[sessionIndex % sessions.length]

    readonly property string statePath: Quickshell.env("GOOBA_GREETER_STATE") || "/var/cache/gooba-greeter/state.json"

    function shortKeymap(km) {
        let low = String(km || "").toLowerCase();
        if (!low) return "";
        if (low.indexOf("latin american") >= 0) return "LATAM";
        if (low.indexOf("spanish") >= 0) return "ES";
        if (low.indexOf("english (us)") >= 0) return "US";
        if (low.indexOf("english (uk)") >= 0) return "UK";
        if (low.indexOf("french") >= 0) return "FR";
        if (low.indexOf("german") >= 0) return "DE";
        if (low.indexOf("portuguese") >= 0) return "PT";
        if (low.indexOf("italian") >= 0) return "IT";
        if (low.indexOf("russian") >= 0) return "RU";
        if (low.indexOf("japanese") >= 0) return "JP";
        return String(km).slice(0, 5).toUpperCase();
    }

    FileView {
        id: stateFile
        path: root.statePath
        blockLoading: true
        onLoaded: {
            try {
                let parsed = JSON.parse(text());
                if (parsed && typeof parsed === "object") {
                    root.greeterState = parsed;
                    if (parsed.user && root.users.indexOf(parsed.user) < 0) {
                        root.users = [parsed.user].concat(root.users.filter(u => u !== parsed.user));
                        root.userIndex = 0;
                    }
                }
            } catch (e) {}
        }
    }

    // Discover regular desktop accounts from /etc/passwd
    FileView {
        id: passwdFile
        path: "/etc/passwd"
        blockLoading: true
        onLoaded: {
            let found = [];
            for (let line of text().split("\n")) {
                let parts = line.split(":");
                if (parts.length < 7) continue;
                let uid = parseInt(parts[2], 10);
                let shell = parts[6] || "";
                if (uid >= 1000 && uid < 60000 && shell.indexOf("nologin") < 0 && shell.indexOf("false") < 0) {
                    found.push(parts[0]);
                }
            }
            if (found.length > 0) {
                let preferred = root.greeterState.user || found[0];
                let idx = found.indexOf(preferred);
                root.users = found;
                root.userIndex = idx >= 0 ? idx : 0;
            }
        }
    }

    // Live keyboard layout query & switcher (supports both clicking the badge and physical Alt+Shift!)
    Process {
        id: kbdQueryProc
        command: ["hyprctl", "-j", "devices"]
        running: true
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    let kbds = JSON.parse(text).keyboards || [];
                    let main = kbds.find(k => k.main) || kbds[0];
                    if (main && main.active_keymap) {
                        root.liveLayoutLabel = root.shortKeymap(main.active_keymap);
                    }
                } catch (e) {}
            }
        }
    }
    Timer {
        interval: 900
        running: true
        repeat: true
        onTriggered: if (!kbdQueryProc.running) kbdQueryProc.running = true
    }

    Process {
        id: kbdSwitchProc
        command: ["hyprctl", "switchxkblayout", "all", "next"]
        onExited: kbdRefreshDelay.restart()
    }
    Timer { id: kbdRefreshDelay; interval: 80; onTriggered: if (!kbdQueryProc.running) kbdQueryProc.running = true }

    function switchLayout() {
        root.layoutIndex = (root.layoutIndex + 1) % Math.max(1, root.layoutLabels.length);
        root.liveLayoutLabel = root.layoutLabels[root.layoutIndex] || root.liveLayoutLabel;
        if (!kbdSwitchProc.running) kbdSwitchProc.running = true;
    }

    Process {
        id: powerProc
        command: ["systemctl", "poweroff"]
    }

    function runPower(action) {
        if (action !== "suspend" && action !== "reboot" && action !== "poweroff") return;
        powerProc.command = ["systemctl", action];
        powerProc.running = true;
    }

    function beginLogin(password) {
        if (root.checking || !password) return;
        root.checking = true;
        root.lastError = "";
        root.pendingPassword = password;
        if (!Greetd.available) {
            root.checking = false;
            root.lastError = "greetd socket unavailable";
            root.errorSerial++;
            return;
        }
        Greetd.createSession(root.currentUser);
    }

    function splitCommand(cmd) {
        let out = [];
        let cur = "";
        let quote = "";
        let s = String(cmd || "").trim();
        for (let i = 0; i < s.length; i++) {
            let ch = s[i];
            if (quote) {
                if (ch === quote) quote = "";
                else cur += ch;
            } else if (ch === '"' || ch === "'") {
                quote = ch;
            } else if (ch === " " || ch === "\t") {
                if (cur.length > 0) { out.push(cur); cur = ""; }
            } else {
                cur += ch;
            }
        }
        if (cur.length > 0) out.push(cur);
        return out.length > 0 ? out : ["/usr/bin/start-hyprland"];
    }

    Connections {
        target: Greetd
        function onAuthMessage(message, error, responseRequired, echoResponse) {
            if (responseRequired) {
                let pwd = root.pendingPassword;
                root.pendingPassword = "";
                Greetd.respond(pwd);
            } else if (error && message) {
                root.lastError = message;
                root.errorSerial++;
            }
        }
        function onReadyToLaunch() {
            let sess = root.currentSession || {};
            let argv = (sess.argv && sess.argv.length > 0)
                ? sess.argv.map(x => String(x))
                : root.splitCommand(sess.exec || "/usr/bin/start-hyprland");
            let sessType = sess.type ? String(sess.type) : "wayland";
            let env = [
                "XDG_SESSION_TYPE=" + sessType,
                "XDG_SESSION_CLASS=user"
            ];
            if (sess.id) env.push("XDG_SESSION_DESKTOP=" + String(sess.id));
            if (sess.desktopNames) env.push("XDG_CURRENT_DESKTOP=" + String(sess.desktopNames));
            console.info("[gooba-greeter] launching session:", JSON.stringify(argv), JSON.stringify(env));
            Greetd.launch(argv, env);
        }
        function onLaunched() {
            Qt.quit();
        }
        function onAuthFailure(message) {
            root.checking = false;
            root.pendingPassword = "";
            if (Greetd.state !== GreetdState.Inactive) Greetd.cancelSession();
            root.lastError = message || "Incorrect password";
            root.errorSerial++;
        }
        function onError(error) {
            root.checking = false;
            root.pendingPassword = "";
            if (Greetd.state !== GreetdState.Inactive) Greetd.cancelSession();
            root.lastError = error || "Login failed";
            root.errorSerial++;
        }
    }

    Variants {
        model: Quickshell.screens
        PanelWindow {
            id: win
            required property var modelData
            screen: modelData
            anchors { left: true; right: true; top: true; bottom: true }
            exclusionMode: ExclusionMode.Ignore
            color: (root.greeterState.palette && root.greeterState.palette.background) || "#0f1220"
            WlrLayershell.layer: WlrLayer.Overlay
            WlrLayershell.namespace: "gooba-greeter"
            WlrLayershell.keyboardFocus: isPrimary ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None

            readonly property string screenName: win.screen ? win.screen.name : ""
            readonly property bool isPrimary: root.activeScreen !== ""
                ? (screenName === root.activeScreen)
                : (Quickshell.screens.length === 0 || win.screen === Quickshell.screens[0])

            SlimeMascotAuth {
                id: authView
                anchors.fill: parent
                accentColor: (root.greeterState.palette && root.greeterState.palette.accent) || "#a5b4fc"
                backgroundColor: (root.greeterState.palette && root.greeterState.palette.background) || "#0f1220"
                cardColor: (root.greeterState.palette && root.greeterState.palette.card) || "#161a2c"
                inkColor: (root.greeterState.palette && root.greeterState.palette.text) || "#f1f4ff"
                mutedColor: (root.greeterState.palette && root.greeterState.palette.muted) || "#98a1c2"
                fontFamily: (root.greeterState.appearance && root.greeterState.appearance.font) || "Inter"
                surfaceOpacity: (root.greeterState.appearance && root.greeterState.appearance.opacity !== undefined) ? root.greeterState.appearance.opacity : 0.84
                glassEffect: (root.greeterState.appearance && root.greeterState.appearance.glassEffect !== undefined) ? root.greeterState.appearance.glassEffect : true
                reducedMotion: !!(root.greeterState.appearance && root.greeterState.appearance.reducedMotion)
                clock24: root.greeterState.clock24 !== undefined ? root.greeterState.clock24 : true

                wallpaperSource: root.greeterState.blurredWallpaper ? ("file://" + root.greeterState.blurredWallpaper) : ""
                preBlurred: true

                username: root.currentUser
                sessionName: root.currentSession ? root.currentSession.name : "Hyprland"
                sessionsList: root.sessions
                currentSessionIndex: root.sessionIndex
                layoutName: root.displayLayout
                weatherText: ""

                loginMode: true
                interactive: win.isPrimary
                checking: root.checking
                canCycleUser: root.users.length > 1
                canCycleSession: root.sessions.length > 1
                canSwitchLayout: root.layoutLabels.length > 1

                onSubmitPassword: pwd => root.beginLogin(pwd)
                onCycleUser: root.userIndex = (root.userIndex + 1) % Math.max(1, root.users.length)
                onCycleSession: root.sessionIndex = (root.sessionIndex + 1) % Math.max(1, root.sessions.length)
                onSelectSession: idx => { if (idx >= 0 && idx < root.sessions.length) root.sessionIndex = idx; }
                onCycleLayout: root.switchLayout()
                onPowerAction: action => root.runPower(action)
                onUserInteracted: if (win.screenName) root.activeScreen = win.screenName
            }

            MouseArea {
                anchors.fill: parent
                visible: !win.isPrimary
                onClicked: {
                    if (win.screenName) root.activeScreen = win.screenName;
                    Qt.callLater(() => authView.openAndFocus(""));
                }
            }

            Connections {
                target: root
                function onErrorSerialChanged() {
                    if (win.isPrimary && root.lastError) authView.triggerError(root.lastError);
                }
            }
        }
    }
}
