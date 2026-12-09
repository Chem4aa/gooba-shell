# Gooba Shell Terminal Client & Live Debugger (`gooba-ctl`)

`gooba-ctl` (also available via the backwards-compatible alias `islectl`) is a full-featured terminal client and real-time debugger for **Gooba Shell**. It connects directly to the running backend daemon over `$XDG_RUNTIME_DIR/obsidian-isle/control.sock`, allowing you to trigger every shell action, inspect live state/configuration/palette, fire test notifications, read logs, and stream backend→UI events without disrupting Quickshell.

---

## Architecture

```text
  Terminal (gooba-ctl / islectl)
        │
        │  JSON-lines over UNIX socket
        │  $XDG_RUNTIME_DIR/obsidian-isle/control.sock (0600)
        ▼
  backend/service.py
        ├── Executes any shell op via Service.command(msg)
        ├── Introspects live state, config, palette & ring buffer
        ├── Captures emitted events per command (when reply=true)
        ├── Streams live events to subscribed debug clients (op="subscribe")
        └── Emits JSON-lines to stdout ──► Quickshell UI (Store.qml)
```

---

## Global Flags

Global flags may be placed **anywhere** on the command line (before or after the subcommand):

| Flag | Description |
| :--- | :--- |
| `-j`, `--json` | Emit pure JSON (ideal for `jq` and automation scripts). |
| `-t`, `--trace` | Print the exact JSON request, execution latency (`durationMs`), and every backend→UI event emitted during the command to `stderr`. |
| `--timeout <sec>` | Socket timeout in seconds (default: `30`). |
| `--socket <path>` | Override the UNIX control socket path. |
| `--no-color` | Disable ANSI colors (also auto-disabled when piped or when `NO_COLOR` is set). |

---

## Quick Start

```bash
gooba-ctl ping                          # Check service connectivity, PID, version & uptime
gooba-ctl status                        # Compact live summary (theme, monitors, CPU/RAM, media, greeter)
gooba-ctl open usage                    # Open the Usage panel
gooba-ctl theme slime                   # Switch live between slime and legacy themes
gooba-ctl usage                         # Print live CPU, RAM, swap & GPU telemetry
gooba-ctl notify "Test" "Hello world"   # Fire a real Gooba corner notification + chime
gooba-ctl events --filter state,error   # Stream live backend->UI events (Ctrl+C to stop)
```

---

## Complete Command Reference

### 1. Debugging & Diagnostics

| Command | Description |
| :--- | :--- |
| `gooba-ctl ping` | Check daemon connectivity, PID, version, uptime, lock state, and active subscriber count. |
| `gooba-ctl status` | Pretty overview of theme, dynamic accent palette, monitors, telemetry, media, greeter, and updates. |
| `gooba-ctl doctor` | Verify external binaries (`quickshell`, `hyprctl`, `cava`, `ffmpeg`, `wpctl`, `pw-play`, etc.), compositor connection, and wallpaper renderers. |
| `gooba-ctl state [section]` | Dump the full runtime snapshot or a single section: `state`, `palette`, `config`, `diagnostics`, `greeter`, `updates`, `security`, `replay`, `recording`. |
| `gooba-ctl events [--filter k1,k2] [--include-audio-levels] [--raw]` | Live-stream every event emitted by `service.py` to Quickshell. Skips high-frequency CAVA `audioLevels` frames by default unless `--include-audio-levels` is passed. |
| `gooba-ctl recent [-n 25] [--filter k1,k2]` | Inspect the last `N` (up to `150`) buffered backend→UI events with millisecond timestamps. |
| `gooba-ctl ops` | List every backend operation name supported by `service.py`. |
| `gooba-ctl logs [quickshell\|greeter\|greeter-prev\|wallpapers] [-n 60] [-f]` | View or tail (`-f`) Quickshell, Gooba Greeter, previous greeter run, or wallpaper renderer logs. |
| `gooba-ctl raw '<json>' [--wait-ms N] [--expect-key K]` | Send any raw JSON command object directly to `service.py` and capture its reply/events (`json` is an alias). |

### 2. UI, Panels & Navigation

| Command | Description |
| :--- | :--- |
| `gooba-ctl toggle [--monitor NAME]` | Toggle the Slime Island Home dashboard. |
| `gooba-ctl open <panel> [--monitor NAME]` | Open any panel (`panel` is an alias): `home`, `tasks`, `usage`, `wallpaper`, `notifications`, `session`, `search`, `sound`, `devices`, `notepad`, `gamebar`, `specials`, `weather`, `calendar`, `settings`. |
| `gooba-ctl close` | Collapse any open island panel or game bar. |
| `gooba-ctl search "<query>"` | Execute Spotlight search (apps, windows, actions, and calculator). |
| `gooba-ctl activate <app\|window\|action\|calculation> <id>` | Trigger a Spotlight result directly. |
| `gooba-ctl workspace <number> [--monitor NAME]` | Switch to a Hyprland workspace. |
| `gooba-ctl restart` | Gracefully restart the Gooba Shell daemon (refuses if recording/replay/updates are active). |

### 3. Configuration & Settings

| Command | Description |
| :--- | :--- |
| `gooba-ctl config get [key]` | Print the full configuration or inspect a dotted setting key (e.g., `bar.maxTrayIcons`, `appearance.theme`, `notifications.position`) with its help text and metadata. |
| `gooba-ctl config set <key> <value>` | Update any setting live. Values auto-parse `true`/`false`, integers, floats, and JSON arrays/objects. |
| `gooba-ctl config list [section]` | List all settings in the catalog (optionally filtered by section or key substring). |
| `gooba-ctl config export <file>` | Export current settings JSON to `<file>`. |
| `gooba-ctl config import <file>` | Import settings JSON from `<file>` (starts the 20s safe-placement confirmation timer). |
| `gooba-ctl config reset` | Reset all settings to defaults (with 20s placement rollback safety). |
| `gooba-ctl placement keep\|revert` | Confirm or immediately revert pending island placement changes. |

### 4. Audio & Media

| Command | Description |
| :--- | :--- |
| `gooba-ctl audio status` | Inspect PipeWire sinks, sources, and active per-app playback streams. |
| `gooba-ctl audio volume <0-100>` | Set default sink volume (accepts `0–100` percent or `0.0–1.0` scalar). |
| `gooba-ctl audio mute` | Toggle default sink mute. |
| `gooba-ctl audio mic-volume <0-100>` | Set default microphone input volume. |
| `gooba-ctl audio mic-mute` | Toggle default microphone mute. |
| `gooba-ctl audio default <id>` | Switch the default PipeWire audio device by node ID. |
| `gooba-ctl audio stream-volume <id> <0-100>` | Adjust an individual application stream's volume. |
| `gooba-ctl audio stream-mute <id>` | Toggle mute on an individual application stream. |
| `gooba-ctl media play-pause\|next\|previous` | Control active MPRIS media player. |
| `gooba-ctl media seek <seconds>` | Seek active MPRIS playback position. |

### 5. Devices, Network & Displays

| Command | Description |
| :--- | :--- |
| `gooba-ctl devices` | Query audio devices, Wi-Fi networks, and Bluetooth devices. |
| `gooba-ctl wifi on\|off` | Enable or disable Wi-Fi radio. |
| `gooba-ctl wifi connect "<ssid>" [--password "<pw>"]` | Connect to a Wi-Fi network via NetworkManager. |
| `gooba-ctl bluetooth on\|off\|scan` | Toggle Bluetooth power or trigger a 12-second scan. |
| `gooba-ctl bluetooth connect\|disconnect\|pair\|trust <MAC>` | Manage a paired or discovered Bluetooth device. |
| `gooba-ctl brightness <1-100>` | Set display backlight brightness percentage. |
| `gooba-ctl dpms on\|off` | Turn monitor outputs on or off via Hyprland DPMS. |
| `gooba-ctl displays list\|status\|keep\|revert` | Inspect monitors or confirm/revert pending display layout previews. |
| `gooba-ctl displays main [NAME\|auto]` | Get or set the Main monitor (used by Island, Dock, Notifications, Palette, and XWayland primary). |

### 6. Wallpapers & Theme

| Command | Description |
| :--- | :--- |
| `gooba-ctl wallpaper list` | Scan the configured wallpaper folder and return thumbnails/metadata. |
| `gooba-ctl wallpaper set <path> [--monitor *\|NAME]` | Apply a static image or live video wallpaper to one or all monitors. |
| `gooba-ctl wallpaper remove [*\|NAME]` | Clear a monitor's wallpaper assignment. |
| `gooba-ctl theme [slime\|legacy]` | Get or switch the active shell theme instantaneously. |
| `gooba-ctl palette` | Inspect the active wallpaper-derived dynamic color palette. |
| `gooba-ctl appearance list` | List installed icon themes, cursor packs, and fonts. |

### 7. Capture, Recording, Instant Replay & Gaming

| Command | Description |
| :--- | :--- |
| `gooba-ctl screenshot` | Launch area screenshot capture (`isle-screenshot`). |
| `gooba-ctl annotate <image-path>` | Open the screenshot annotation editor for an existing image. |
| `gooba-ctl record start <monitor> [--no-audio]` | Start screen recording on `<monitor>`. |
| `gooba-ctl record stop\|status` | Stop recording or query active recorder state. |
| `gooba-ctl replay start <monitor>` | Start the Instant Replay rolling buffer on `<monitor>`. |
| `gooba-ctl replay save\|stop\|status` | Save a replay clip, stop replay, or query buffer status. |
| `gooba-ctl game-mode [toggle\|on\|off]` | Toggle or explicitly set Game Mode. |

### 8. Telemetry, Tasks, Weather & Calendar

| Command | Description |
| :--- | :--- |
| `gooba-ctl usage` | Sample live CPU, per-core usage, RAM, swap, and GPU telemetry. |
| `gooba-ctl tasks list` | List running processes sorted by resource usage. |
| `gooba-ctl tasks end <pid> <start> --yes` | Terminate a process matching both PID and start ticks (protects Gooba Shell itself). |
| `gooba-ctl weather` | Fetch and return the current weather forecast. |
| `gooba-ctl calendar list` | Show saved custom calendar events. |
| `gooba-ctl calendar set <YYYY-MM-DD> "<label>"` | Add or update a calendar event. |
| `gooba-ctl calendar clear <YYYY-MM-DD>` | Remove a calendar event. |

### 9. Session, Lock Screen, Greeter & Special Workspaces

| Command | Description |
| :--- | :--- |
| `gooba-ctl lock` | Trigger the Slime Mascot lock screen (`isle-lock`). |
| `gooba-ctl locked true\|false` | Update backend lock state (used by `isle-lock` or for debugging). |
| `gooba-ctl power <suspend\|hibernate\|reboot\|poweroff\|logout> --yes` | Execute a confirmed power or logout action. |
| `gooba-ctl greeter status` | Inspect the active system `greetd` greeter, backup state, and pending updates. |
| `gooba-ctl greeter enable --yes` / `disable` | Enable Gooba Login Greeter (triggers `pkexec`) or restore the previous greeter. |
| `gooba-ctl specials list\|toggle <name>\|move <name>\|restore <name> <addr>` | List or manage Hyprland special workspaces. |

### 10. Notifications, Apps, Dock, Social, Shortcuts, Notes, Security & Updates

| Command | Description |
| :--- | :--- |
| `gooba-ctl notify "<summary>" "[body]" [--app NAME] [--icon ICON] [--silent] [--sound-file PATH]` | Send a test notification directly to Gooba Shell's UI and history. |
| `gooba-ctl chime [sound-file]` | Play the shell notification chime (respects DND and volume settings). |
| `gooba-ctl apps list` / `apps launch <browser\|fileExplorer\|terminal\|notepad>` | List desktop entries or launch a configured default app role. |
| `gooba-ctl dock on\|off\|toggle\|status` | Show, hide, toggle, or inspect the floating bottom app dock. |
| `gooba-ctl dock pin <app-id>` | Pin or unpin an application on the dock. |
| `gooba-ctl social <service>` | Focus or launch a social service window. |
| `gooba-ctl shortcuts list` / `shortcuts set <id> "<combo>"` | Inspect or update managed Hyprland keybindings. |
| `gooba-ctl notes list` / `notes open <path>` | Inspect notepad tabs/drafts or open a specific note file. |
| `gooba-ctl security status\|start <kind> [--path DIR]\|cancel` | Inspect or control local security scans. |
| `gooba-ctl updates status\|check\|install <tag>` | Check GitHub releases or install an update. |

---

## Debugging Cookbook

### Watch live backend → UI traffic while interacting with the shell
```bash
gooba-ctl events
```
Filter to specific message types (e.g., errors, notifications, or setting acknowledgements):
```bash
gooba-ctl events --filter error,notice,settingResult,layoutChanged,debugNotify
```

### Trace a single command end-to-end
Use `--trace` (`-t`) to print the raw JSON request, round-trip latency in milliseconds, and every emitted event:
```bash
gooba-ctl config set bar.maxTrayIcons 4 --trace
```

### Test corner notifications and chime audio
```bash
gooba-ctl notify "Keyboard layout" "LATAM" --icon input-keyboard
gooba-ctl chime
```

### Inspect dynamic palette or telemetry with `jq`
```bash
gooba-ctl palette --json | jq '.palette.accent'
gooba-ctl usage --json | jq '.usage | {cpu, memory, gpus}'
gooba-ctl state state --json | jq '.state.monitors[] | {name, focused}'
```

### Inspect logs without hunting for paths
```bash
gooba-ctl logs quickshell -f       # Tail live Quickshell UI log
gooba-ctl logs greeter -n 100      # Inspect latest Gooba Login Greeter log
gooba-ctl logs greeter-prev        # Inspect previous greeter boot log
gooba-ctl logs wallpapers -n 50    # Inspect live video wallpaper renderer log
```

### Send any raw backend JSON operation (including async waits)
```bash
gooba-ctl raw '{"op":"weather"}' --wait-ms 5000 --expect-key weather --json
gooba-ctl raw '{"op":"search","value":"256 * 1440"}' --json
```

---

## Control Socket Wire Protocol

The backend listens on `$XDG_RUNTIME_DIR/obsidian-isle/control.sock` (mode `0600`) using newline-delimited JSON:

- **Standard command:** Send `{"op": "<name>", ..., "reply": true}` → receives one line:
  `{"ok": true, "data": { ... }, "events": [ ... ], "durationMs": 4.12}` (or `{"ok": false, "error": "..."}`).
- **Async capture:** Add `"waitMs": 4000` and optionally `"expectKey": "weather"` to hold the reply until the matching asynchronous event arrives or the timeout expires.
- **Live event stream:** Send `{"op": "subscribe", "filter": ["state", "error"], "includeAudioLevels": false}` → receives an initial ack `{"ok": true, "subscribed": true, "filter": [...]}` followed by continuous `{"ts": 1796787000.123, "event": { ... }}` lines until the client disconnects.
