<div align="center">

<img src="assets/obsidian-isle-logo.svg" alt="Gooba Shell Logo" width="84" />

# gooba shell

**A minimalist, liquid-metaball Arch / CachyOS Hyprland desktop shell built around one expanding Slime Island.**

[![Release](https://img.shields.io/badge/version-v0.4.1-899ce6?style=for-the-badge)](https://github.com/Chem4aa/gooba-shell/releases)
[![Hyprland](https://img.shields.io/badge/compositor-Hyprland-58a6ff?style=for-the-badge)](https://hyprland.org)
[![Quickshell](https://img.shields.io/badge/UI-Quickshell%20%2F%20Qt6-74d7a0?style=for-the-badge)](https://quickshell.outfoxxed.me)
[![License](https://img.shields.io/badge/license-MIT-aaa6bb?style=for-the-badge)](LICENSE)

*Wallpaper-reactive palette · Liquid metaball motion · Per-monitor live video wallpapers · Integrated Gooba Files, Gooba Media, Game Overlay & Notepad*

<br />

<img src="docs/media/slime-bar.jpg" alt="Gooba Shell Collapsed Slime Island Bar" width="92%" />

</div>

---

## Visual Tour

### Unified Slime Island & Attached Panels
Every panel melts smoothly out of the persistent top Slime Island via concave **metaball meniscus curves** while dynamically inheriting your active wallpaper's accent, glass, and border palette. Prefer the classic look? Switch instantaneously between **Slime** and **Legacy** anytime in **Settings → Personalization → Appearance**.

<table>
  <tr>
    <td width="50%">
      <img src="docs/media/slime-home.jpg" alt="Slime Island Home Dashboard" />
      <p align="center"><b>Home Dashboard</b> — glowing nav droplet, bento cards, quick controls</p>
    </td>
    <td width="50%">
      <img src="docs/media/slime-wallpaper.jpg" alt="Attached Wallpaper Selector" />
      <p align="center"><b>Attached Wallpaper Picker</b> — All/Live/Static filters & auto-extracted palette</p>
    </td>
  </tr>
  <tr>
    <td width="50%">
      <img src="docs/media/slime-tasks-usage.jpg" alt="Processes and Telemetry Panels" />
      <p align="center"><b>Processes & Live Telemetry</b> — precision Slime liquid tanks with hover scrubbing</p>
    </td>
    <td width="50%">
      <img src="docs/media/slime-utility.jpg" alt="Utility Panels and Game Bar" />
      <p align="center"><b>Game Overlay, Notifications, Calendar & Session</b> — minimal & clutter-free</p>
    </td>
  </tr>
</table>

### Liquid Metaball Motion & Nearest-Edge Notifications

<table>
  <tr>
    <td width="33%" align="center">
      <img src="docs/media/anim-panels.gif" alt="Metaball Secondary Panels Animation" />
      <p><b>Meniscus Panel Morphing</b><br />Every panel melts out of the island</p>
    </td>
    <td width="33%" align="center">
      <img src="docs/media/anim-workspaces.gif" alt="Metaball Workspace Switching Animation" />
      <p><b>Metaball Workspaces</b><br />Elastic liquid bridge on every switch</p>
    </td>
    <td width="33%" align="center">
      <img src="docs/media/slime-corners.jpg" alt="Nearest-Edge Corner Notifications" />
      <p><b>Nearest-Edge Notifications</b><br />Drops from top or rises from bottom</p>
    </td>
  </tr>
</table>

---

## Highlights

| Area | What's Included |
| :--- | :--- |
| **Slime & Legacy Themes** | Instant live switching in Settings; 100% wallpaper-derived dynamic palette across glass fills, luminous borders, metaballs, terminals (`kitty.conf`), GTK (`gtk-colors.css`), and Hyprland borders. |
| **Persistent Slime Island** | Compact floating bar with custom logo picker, metaball workspace dots, CAVA PipeWire soundwave + hover Mini Media Bubble, clock, 3-icon tray with metaball overflow minipanel, and quick status controls. |
| **Slime Lock Screen & Greeter** | Animated Gooba Slime Mascot lock screen (`isle-lock` via `WlSessionLock` + PAM) and optional system `greetd` login greeter (toggleable in Settings → Session with DE picker, live keyboard layout switching, and blurred wallpaper). |
| **Per-Monitor Live Wallpapers** | Hardware-decoded Qt Multimedia video & static image wallpapers per monitor with fullscreen/covered/battery auto-pause, first-frame poster caching, and one-shot palette extraction. |
| **Gooba Files & Desktop Portal** | Dual-pane/tabbed file manager with **Disks** Btrfs-aware breakdown, **Properties** (`Alt+Return`), **Copy name / path / image**, drag-and-drop, `Alt+Tab` tab cycling, *"Use this for `.ext`"* persistence, and full **XDG Desktop Portal (`FileChooser` v4)** + `FileManager1` integration. |
| **Game Overlay (`Super+G`)** | Glowing 5-tile Capture Island (**Screenshot**, **Record**, **Instant Replay**, **Save Clip**, **Game Mode**), live `REC` timer, per-app PipeWire Audio Mixer, and Social quick launcher. |
| **Gooba Media & Notepad** | Wallpaper-themed standalone media player (`gooba-media`) supporting all image, video, and audio formats, plus a rich-text multi-tab **Notepad** with inline image paste/resize, auto-saved drafts, and export. |
| **Precision Telemetry & Alerts** | Peak-accurate monotone Slime liquid tanks for CPU, RAM, and GPU with interactive hover scrubbing, reliable per-screen corner notifications with 48 kHz chimes, and configurable usage threshold alerts. |
| **GPU & Disk Efficiency** | Bounding-box GPU `Canvas` textures (0×0 when hidden), unmapped idle notification layer surface, bounded wallpaper log rotation, and automatic update-backup pruning. |

---

## Quick Install (Arch / CachyOS + Hyprland)

Run as your normal desktop user:

```bash
git clone https://github.com/Chem4aa/gooba-shell.git
cd gooba-shell
./install.sh --check
./install.sh --dependencies --integrate
~/.local/bin/isle
```

> **Note:** The installer installs into `~/.config/gooba-shell/app`, links `~/.local/bin/{isle,islectl,gooba-files,gooba-media,gooba-wallpapers}`, backs up replaced files, and appends a single marked integration block to your existing `hyprland.lua` or `hyprland.conf` without overwriting your monitors, rules, or dotfiles.

Disable competing bar, notification daemon, wallpaper daemon, and idle manager autostart entries before launching `isle`. Keep your existing Polkit agent.

---

## Default Shortcuts

| Shortcut | Action |
| :--- | :--- |
| **`Super`** / **`Super + Space`** | Toggle Slime Island Home (type immediately to search apps, windows, actions & calculator) |
| **`Super + G`** | Toggle Game Overlay (Capture, Instant Replay, Audio Mixer & Social) |
| **`Super + Alt + R`** | Save Instant Replay clip to `~/Videos/Clips` |
| **`Print`** / **`Super + Shift + S`** | Area screenshot to `~/Pictures/Screenshots` + clipboard (`wl-copy`) |
| **`Super + Ctrl + I`** | Open Gooba Shell Settings |
| **`Super + E`** / **`Super + N`** / **`Super + L`** | Gooba Files / Gooba Notepad / Wallpaper-aware Lock (`isle-lock`) |
| **`Esc`** | Return to Home, then collapse island |

---

## Built-in Commands, Terminal Client & Debugging

Every shell function can be triggered, scripted, and debugged from the terminal via **`gooba-ctl`** (or its backwards-compatible alias `islectl`):

```bash
gooba-ctl ping                          # Check daemon status, PID, version & uptime
gooba-ctl status                        # Compact overview of theme, monitors, telemetry & greeter
gooba-ctl doctor                        # Check dependencies, portals & wallpaper renderers
gooba-ctl open settings                 # Open any panel (home, usage, tasks, wallpaper, settings, ...)
gooba-ctl config set appearance.theme slime
gooba-ctl usage --json                  # Sample live CPU/RAM/GPU telemetry as JSON
gooba-ctl notify "Build" "All checks passed"
gooba-ctl events --filter state,error   # Stream live backend->UI events in real time
gooba-ctl logs quickshell -f            # Tail Quickshell, greeter, or wallpaper logs
gooba-ctl placement revert              # Revert pending island placement immediately
```

See the full **[Terminal Client & Live Debugger Guide](docs/CLI_CLIENT.md)** for every subcommand, `--trace` debugging, and the UNIX control socket protocol.

---

## Documentation

- [Terminal Client & Live Debugger (`gooba-ctl`)](docs/CLI_CLIENT.md)
- [Repository Setup & Architecture](docs/REPOSITORY.md)
- [Updates & Release Packaging](docs/UPDATES.md)
- [Instant Replay Guide](docs/INSTANT_REPLAY.md)
- [Gooba Media Player](docs/MEDIA_PLAYER.md)
- [Performance Notes](docs/performance.md)
- [Changelog](CHANGELOG.md)
