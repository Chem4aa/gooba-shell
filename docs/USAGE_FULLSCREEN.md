# Usage graphs and fullscreen transitions

Open **Home → Usage graphs**, click the CPU icon in Task Manager, or search **Computer usage** in Spotlight. The panel shows 60 seconds of history, total CPU activity, each logical core, RAM used/available/total, swap, and GPU load, VRAM and temperature where exposed by the Linux driver. Unsupported values are labeled unavailable. Graphs use the current accent color.

Sampling happens once per second while the usage panel is open. Reads come directly from /proc and DRM sysfs, without extra monitoring processes. History is capped at 120 samples and 120 seconds; closed-panel gaps are not drawn as continuous data. CPU requires two samples, so initially shows unavailable. RAM usage uses MemAvailable and excludes reclaimable memory. GPU busy/VRAM metrics currently depend on driver sysfs support (notably AMD); unsupported driver data is not fabricated.

Shutdown and restart confirmations now center the icon, wrapped text and equal-width action buttons as a group.

## Fullscreen mitigation

Gooba now applies `render.send_content_type=false` and `render.cm_auto_hdr=0`, plus a fullscreen-only `no_anim` window rule. This keeps the monitor from automatically switching picture profiles/HDR modes on fullscreen entry and bypasses compositor animations for fullscreen windows. Manual monitor HDR configuration and ordinary window animations remain available.

The [Hyprland config reference](https://wiki.hypr.land/configuring/core/config-options/) explicitly notes that content-type profile autoswitch can cause a black screen. The saved configuration had no override for these automatic switches. This is a likely explanation for a seconds-long physical display blank, not a confirmed diagnosis: live compositor IPC was inaccessible during development. Notification handling does not issue display mode changes, and the wallpaper backend pauses playback in place rather than remapping its surface on fullscreen.

Restart Gooba using Settings → Advanced → Restart shell to load the new service/UI and apply the runtime rules. The same rules are persisted in the Hyprland integration and installer. If YouTube still causes a physical monitor blank, the next step is a live check of monitor HDR/VRR/direct-scanout behavior and the browser compositor; no guarantee of instantaneous hardware switching is made.

Validation: synthetic CPU/memory sampling, bounded history, QML rendering, measured shutdown/restart centering, related shell regressions, and Hyprland config verification. Preview PNGs in this directory use fixture data, not measured machine performance.
