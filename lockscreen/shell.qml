//@ pragma UseQApplication
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Services.Pam

ShellRoot {
    id: root

    property var authState: ({
        user: "gooba",
        focusedMonitor: "",
        palette: { accent: "#a5b4fc", background: "#0f1220", card: "#161a2c", text: "#f1f4ff", muted: "#98a1c2" },
        appearance: { opacity: 0.84, glassEffect: true, font: "Inter", reducedMotion: false },
        clock24: true,
        posters: ({}),
        blurredWallpaper: "",
        weather: ""
    })

    property string activeScreen: ""
    property string layoutName: ""
    property string mediaTitle: ""
    property string mediaArtist: ""
    property bool mediaPlaying: false
    property bool checking: false
    property string pendingPassword: ""
    property string lastError: ""
    property int errorSerial: 0

    readonly property string configBase: {
        let xdg = Quickshell.env("XDG_CONFIG_HOME");
        if (xdg && xdg.length > 0) return xdg + "/gooba-shell";
        return Quickshell.env("HOME") + "/.config/gooba-shell";
    }

    FileView {
        id: stateFile
        path: root.configBase + "/cache/theme/auth-state.json"
        blockLoading: true
        onLoaded: {
            try {
                let parsed = JSON.parse(text());
                if (parsed && typeof parsed === "object") {
                    root.authState = parsed;
                    if (parsed.focusedMonitor) root.activeScreen = parsed.focusedMonitor;
                }
            } catch (e) {}
        }
    }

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

    // Live keyboard layout query & switcher (supports both clicking badge and Alt+Shift!)
    Process {
        id: kbdProc
        command: ["hyprctl", "-j", "devices"]
        running: true
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    let kbds = JSON.parse(text).keyboards || [];
                    let main = kbds.find(k => k.main) || kbds[0];
                    if (main && main.active_keymap) {
                        root.layoutName = root.shortKeymap(main.active_keymap);
                    }
                } catch (e) {}
            }
        }
    }
    Timer {
        interval: 900
        running: true
        repeat: true
        onTriggered: if (!kbdProc.running) kbdProc.running = true
    }
    Process {
        id: kbdSwitchProc
        command: ["hyprctl", "switchxkblayout", "all", "next"]
        onExited: kbdRefreshDelay.restart()
    }
    Timer { id: kbdRefreshDelay; interval: 80; onTriggered: if (!kbdProc.running) kbdProc.running = true }

    Process {
        id: mediaProc
        command: ["playerctl", "metadata", "--format", "{{status}}\t{{title}}\t{{artist}}"]
        running: true
        stdout: StdioCollector {
            onStreamFinished: {
                let line = text.trim();
                if (!line) return;
                let parts = line.split("\t");
                root.mediaPlaying = parts[0] === "Playing";
                root.mediaTitle = parts[1] || "";
                root.mediaArtist = parts[2] || "";
            }
        }
    }

    Process {
        id: mediaToggleProc
        command: ["playerctl", "play-pause"]
        onExited: mediaRefreshTimer.restart()
    }
    Timer { id: mediaRefreshTimer; interval: 200; onTriggered: mediaProc.running = true }

    PamContext {
        id: pam
        configDirectory: "/etc/pam.d"
        config: "hyprlock"
        user: root.authState.user || Quickshell.env("USER") || "gooba"

        onPamMessage: {
            if (responseRequired) {
                let pwd = root.pendingPassword;
                root.pendingPassword = "";
                respond(pwd);
            }
        }
        onCompleted: result => {
            root.checking = false;
            root.pendingPassword = "";
            if (result === PamResult.Success) {
                sessionLock.locked = false;
                exitTimer.start();
            } else {
                root.lastError = "Incorrect password";
                root.errorSerial++;
            }
        }
        onError: error => {
            root.checking = false;
            root.pendingPassword = "";
            root.lastError = "Authentication error";
            root.errorSerial++;
        }
    }

    Timer { id: exitTimer; interval: 40; onTriggered: Qt.quit() }

    function tryUnlock(password) {
        if (root.checking || !password) return;
        root.checking = true;
        root.lastError = "";
        root.pendingPassword = password;
        if (pam.active) pam.abort();
        pam.start();
    }

    WlSessionLock {
        id: sessionLock
        locked: true

        surface: Component {
            WlSessionLockSurface {
                id: surf
                color: (root.authState.palette && root.authState.palette.background) || "#0f1220"

                readonly property string screenName: surf.screen ? surf.screen.name : ""
                readonly property bool isPrimary: root.activeScreen !== ""
                    ? (screenName === root.activeScreen)
                    : (Quickshell.screens.length === 0 || surf.screen === Quickshell.screens[0])

                readonly property string monitorPoster: {
                    let p = root.authState.posters || ({});
                    if (screenName && p[screenName]) return "file://" + p[screenName];
                    if (root.authState.blurredWallpaper) return "file://" + root.authState.blurredWallpaper;
                    let keys = Object.keys(p);
                    return keys.length > 0 ? ("file://" + p[keys[0]]) : "";
                }
                readonly property bool isPreBlurred: {
                    let p = root.authState.posters || ({});
                    return !(screenName && p[screenName]) && !!root.authState.blurredWallpaper;
                }

                SlimeMascotAuth {
                    id: authView
                    anchors.fill: parent
                    accentColor: (root.authState.palette && root.authState.palette.accent) || "#a5b4fc"
                    backgroundColor: (root.authState.palette && root.authState.palette.background) || "#0f1220"
                    cardColor: (root.authState.palette && root.authState.palette.card) || "#161a2c"
                    inkColor: (root.authState.palette && root.authState.palette.text) || "#f1f4ff"
                    mutedColor: (root.authState.palette && root.authState.palette.muted) || "#98a1c2"
                    fontFamily: (root.authState.appearance && root.authState.appearance.font) || "Inter"
                    surfaceOpacity: (root.authState.appearance && root.authState.appearance.opacity !== undefined) ? root.authState.appearance.opacity : 0.84
                    glassEffect: (root.authState.appearance && root.authState.appearance.glassEffect !== undefined) ? root.authState.appearance.glassEffect : true
                    reducedMotion: !!(root.authState.appearance && root.authState.appearance.reducedMotion)
                    clock24: root.authState.clock24 !== undefined ? root.authState.clock24 : true

                    wallpaperSource: surf.monitorPoster
                    preBlurred: surf.isPreBlurred

                    username: root.authState.user || Quickshell.env("USER") || "gooba"
                    sessionName: "Hyprland"
                    layoutName: root.layoutName
                    weatherText: root.authState.weather || ""
                    mediaTitle: root.mediaTitle
                    mediaArtist: root.mediaArtist
                    mediaPlaying: root.mediaPlaying

                    loginMode: false
                    interactive: surf.isPrimary
                    checking: root.checking
                    canSwitchLayout: true

                    onSubmitPassword: pwd => root.tryUnlock(pwd)
                    onCycleLayout: if (!kbdSwitchProc.running) kbdSwitchProc.running = true
                    onToggleMedia: mediaToggleProc.running = true
                    onUserInteracted: if (surf.screenName) root.activeScreen = surf.screenName
                }

                // Clicking or hovering a secondary monitor brings the interactive slime mascot there
                MouseArea {
                    anchors.fill: parent
                    visible: !surf.isPrimary
                    onClicked: {
                        if (surf.screenName) root.activeScreen = surf.screenName;
                        Qt.callLater(() => authView.openAndFocus(""));
                    }
                }

                Connections {
                    target: root
                    function onErrorSerialChanged() {
                        if (surf.isPrimary && root.lastError) authView.triggerError(root.lastError);
                    }
                }
            }
        }
    }
}
