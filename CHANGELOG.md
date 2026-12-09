# Changelog

## 0.4.0 — 2026-12-08

### Slime Mascot Lock Screen & `greetd` Login Greeter
- Built an animated **Gooba Slime Mascot** lock screen (`lockscreen/shell.qml`, launched via `isle-lock` with `WlSessionLock` + PAM authentication and `hyprlock` fallback) featuring a blurred copy of your active wallpaper, dynamic wallpaper palette, vsync `FrameAnimation` physics, and a detaching/merging living goo password capsule.
- Added an optional system-wide **Gooba Login Greeter** (`greeter/shell.qml`, `bin/gooba-greeter`, `bin/install-gooba-greeter`) managed directly from **Settings → Gaming & session → Session**, with automatic backup/restore of your previous `greetd` greeter, live keyboard layout switching (click or `Alt+Shift`), and multi-desktop session selection (`Hyprland`, `Hyprland (uwsm-managed)`, `Niri`, `Plasma (Wayland)`, etc.).

### Slime Home, Precision Liquid Usage Graphs & Island Bar Upgrades
- Redesigned **Slime Home** into a balanced 6-column bento layout (`Calendar + Weather`, `Quick Controls`, `Media Hero` with a 37-node shallow-water liquid `SlimeMediaWave`, and `System Telemetry`).
- Upgraded **Usage** graphs (`CPU`, `RAM`, and `GPU`) to a unified **Precision Slime Liquid Tank** style using Fritsch-Carlson monotone cubic curves (peak-accurate with zero overshoot), layered translucent liquid depth, `25% / 50% / 75%` guides, `100 / 50 / 0` micro scale, 1-decimal readouts, and interactive hover scrubbing.
- Added a configurable **System Tray icon limit** (`bar.maxTrayIcons`, default `3`) with a Windows-style chevron and metaball overflow minipanel, and fixed the **Media hover bubble** so moving the pointer inside it keeps it open reliably.

### Notifications, Gooba Files & Gooba Media Fixes
- Fixed corner notification popups not appearing on screen (eliminated Qt Quick `PanelWindow` visibility deadlock with per-screen `Variants` windows), fixed keyboard layout (`activelayout`) change notifications, and upgraded notification chimes to 48 kHz non-blocking `pw-play` audio with wake-in ramp and custom `sound-file` support.
- Added **Copy name**, **Copy path** (`Ctrl+Shift+C` and empty-space *Copy folder path*), and **Copy image** (raw PNG or automatic PNG conversion via Pillow/`ffmpeg` to `wl-copy`) to **Gooba Files**.
- Expanded **Gooba Media** to open all image, video, and audio formats (including PNG, WebP, AVIF, HEIF, SVG, TIFF, BMP, GIF, ICO, MKV, MP4, WebM, FLAC, Opus, etc.) with magic-byte/MIME detection and automatic decode fallback for exotic or mismatched-extension images.

## 0.3.0 — 2026-12-07

### Slime Theme & Liquid Metaball Redesign
- Added a **Shell theme** selector in **Settings → Personalization → Appearance** with live switching between the new **Slime** theme and the **Legacy** layout — both dynamically derived from your active wallpaper's color palette.
- Built custom vector metaball primitives (`SlimeMeniscus`, `SlimeWorkspaces`, `SlimeToggle`, `SlimeNavRail`) with multi-layer wallpaper-accent glow borders and glass highlights.
- Kept the **Slime Island bar persistent** across every panel (`Home`, `Processes`, `Usage`, `Wallpapers`, `Notifications`, `Session`, `Search`, `Audio`, `Calendar`, `Weather`, `Specials`, `Devices`), melting every panel smoothly out of the island via concave metaball meniscus curves.
- Moved the **Wallpaper Selector** directly into the Slime Island (with `All / Live / Static` filters, video badges, and live extracted palette dots), redesigned the **Usage** panel with glowing spline area waveforms and a liquid wave RAM meter, redesigned **Game Overlay (`Super+G`)** with 5 glowing squircle action tiles and a live `REC` status bar, and redesigned the integrated **Notepad** with inline tab pills and glowing glass framing.
- Added **nearest-edge corner metaball notifications** (top corners drop from the top edge, bottom corners rise from the bottom edge), **metaball workspace switching**, **hover Mini Media Bubble**, and a **Slime hover-dome Dock**.

### Gooba Files & Desktop Portal Integration
- Implemented user-level **XDG Desktop Portal (`FileChooser` v4)** and **`org.freedesktop.FileManager1`** D-Bus services so browsers and desktop apps open **Gooba Files** for downloads, file imports, folder uploads (single, multi-folder, and recursive folder upload), and *Open in File Explorer*.
- Added **Properties** dialog (`Alt+Return`), **Disks** sidebar with Btrfs-subvolume-aware space breakdown, **Alt+Tab / Ctrl+Tab** tab cycling, drag-and-drop moving, blank-area right-click **Paste**, and *"Use this for `.ext` files"* persistence inside **Open with…**.

### Personalization, Alerts & Performance
- Added a **Logo** picker in **Settings → Personalization → Appearance** (built-in icons + custom PNG/SVG/WebP import) and configurable **Resource usage threshold alerts** (CPU, RAM, GPU, Disk + cooldown) in **Settings → Notifications**.
- Streamlined Settings and Notifications UI (click-to-activate cards, animated switches, hover tooltips).
- **GPU & Disk optimizations:** Tightened `SlimeMeniscus` to minimal bounding-box GPU textures (up to ~39× smaller VRAM/uploads), unmapped the idle notification Wayland surface, gated hidden canvas repaints, fixed live-theme `FileView` paths in Gooba Files & Gooba Media, optimized `service.py` Hyprland IPC & media polling, capped wallpaper log rotation at 256 KiB, and auto-pruned old update rollback backups.

## 0.2.0 — 2026-12-01

- Add an update panel with daily checks, release notes and explicit installation.
- Validate update archives and checksums, retain backups, and atomically replace the app.
- Add compatible release archive and checksum generation.
- Remember file-opening applications by file type and serialize preference writes.
- Fix bookmark context actions to use the selected folder.
- Include the installation wrapper and documentation in release archives.

## Initial source import

- Import the existing Gooba Shell source into a standalone repository.
- Add an installation entry point with dependency checks and optional package installation.
- Document local components, deployment boundaries, and Git version management.
