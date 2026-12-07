# Changelog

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
