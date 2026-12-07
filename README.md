# gooba shell

An Arch Linux / Hyprland shell built around one expanding island. The bar becomes Home, search, settings, and system panels. Quickshell renders the UI; a Python service owns configuration, desktop commands, and persistent per-monitor Gooba Wallpapers renderers.

**Version 0.1.0 — implementation ready for target-machine testing.** The backend, process lifecycle, and Qt UI were tested here. A real Hyprland compositor, desktop D-Bus integrations, native wallpaper rendering, and RX 9070 XT performance were not available in the build environment. Do not interpret the included UI screenshots as evidence of a live Arch session.

## Install on your existing Arch / Hyprland desktop

See [repository setup and component inventory](docs/REPOSITORY.md) for GitHub,
version management, dependencies, and the existing desktop's deployment boundary.
The new checkout is independent of the active installation. An existing
installation is refused; do not uninstall your working desktop to set up Git.

On a fresh installation, clone or extract the source, then run **as your normal desktop user**:

```bash
cd gooba-shell
./install.sh --check
./install.sh --dependencies --integrate
~/.local/bin/isle
```

The dependency script performs an Arch system update and installs the listed packages. Wallpapers use Qt Multimedia with its FFmpeg backend; mpvpaper is no longer required. The script does not enable system services.

The installer copies the project to `~/.config/gooba-shell/app`, installs executable links, backs up files it replaces, and appends one marked integration block to your existing Hyprland config. It detects an existing `hyprland.lua`; otherwise it targets an existing `hyprland.conf`. Both generated integration files are available. **Your existing window rules, monitor setup, applications, and other dotfiles are preserved.**

If you prefer to add the integration yourself, run `python3 install.py` without `--integrate` and follow the printed source line. Reload Hyprland to apply the integration and start Isle in the current session. The launcher uses Quickshell's no-duplicate option, so config reloads will not open extra copies.

Before using Isle as your shell, disable the autostart entries of your previous bar, notification daemon, wallpaper renderer, and idle manager. Keep your existing Polkit/authentication agent and desktop portal. Isle provides its own notification server and starts one swayidle instance. Competing services are not killed by the installer.

Network controls require NetworkManager; Bluetooth controls require the BlueZ service and an adapter; audio requires PipeWire/WirePlumber. Existing connections are not migrated between network managers. No battery or laptop-brightness control is fabricated when that hardware is absent.

## Interaction

- Tap **Super**: open/collapse Home. **Super+Space** is an alternate toggle.
- **Super+Ctrl+I**: settings. **Super+L**: lock through Isle's wallpaper-aware wrapper.
- **Print / PrtSc** or **Super+Shift+S**: select a screenshot region; Escape cancels. Saves a PNG to your Pictures/Screenshots folder and copies it to the clipboard when `wl-copy` is available. The selection uses the current accent. `bin/isle-screenshot --full` captures all displays.
- Type while Home is open: the same surface becomes search, preserving the first character.
- **Up / Down / Enter**: select and activate search results.
- **Escape**: return to Home, then collapse. Clicking outside also collapses.
- Use the right icon rail for Home, task manager, wallpaper, settings, notifications, and session controls.
- The calendar opens from the clock or date card. Device controls open from the Home controls card.

Super modifier-only bindings follow Hyprland's documented release-binding pattern. Verify with your existing shortcuts and input-inhibited games; the alternate shortcut remains available. Native file pickers and tray application's own menus use platform popups.

## Configuration

Settings persist in `~/.config/gooba-shell/settings.json` (XDG paths are honored). Settings writes are validated and atomically replaced; the previous valid configuration becomes `settings.backup.json`. Restart after manual file edits. GUI changes apply immediately.

- **Island:** all four edges; start/center/end alignment; offset; margin; floating/edge-attached mode; bar length/thickness; dashboard dimensions; monitor selection; auto-hide; fullscreen hiding.
- **Appearance:** wallpaper/manual palette; manual hex accent; dark/light/time-based automatic mode; opacity; radii; fonts; border; animation duration; reduced motion.
- **Bar:** fixed length or automatic content sizing, with the same behavior along the vertical axis for side bars. Content sizing follows visible modules and tray items, caps at the screen size, and supports optional Session and Settings modules. The fixed length control is enabled only in fixed mode.
- **Modules:** independently enable, disable, reorder bar/Home modules; set Home card spans; reorder the panel rail. Arrow controls and size presets are used instead of freeform drag-and-drop.
- **Search:** installed applications, open windows, shell actions, arithmetic, result limit. App launches use desktop files via Gio; calculator input is parsed without `eval`.
- **Wallpaper:** per-monitor images/videos; fit modes; decoding preference; rendering preset; fullscreen/coverage/battery policies; resume delay; palette source monitor.
- **Notifications:** independent top-right popup by default; selectable monitor, corner presets, custom percentage positions and edge margin; app icon and sender image when provided; quiet optional chime with volume, DND and app silence support; history and actions. Browser notifications can show sender avatars only when the browser supplies them.
- **Devices:** audio volume/mute, microphone mute, input/output selection, Wi-Fi connections, Bluetooth scan/pair/connect/disconnect, brightness where supported.
- **Tasks:** live processes with name, PID, CPU (100% = one core), RAM, filtering and sorting. End your own processes with confirmation; the shell and its ancestors are protected. Layout editing stays under Settings → Dashboard.
- **Session:** lock/display-off/suspend idle timers and explicit confirmed power actions. Session replaces Settings in the default bar; Settings can be enabled again in the bar module editor.
- **Advanced:** JSON export/import, defaults reset, dependency and player diagnostics.

Placement changes and imported positions require **Keep** within 20 seconds or revert. If necessary, run `islectl placement-revert` from a terminal. An unavailable configured monitor falls back to the first connected display. Settings → Island offers one-monitor or all-monitor bars. Super opens Home on the active monitor only; clicking a bar opens its panel on that monitor. Clicking outside the dashboard on any monitor collapses it. Wallpaper players remain independent on every configured monitor.

Window placement can be Overlay or Reserve. Reserve holds the collapsed bar’s thickness and edge margin; expanding Home does not resize tiled windows. Auto-hide releases the reserved strip. Appearance has independent shell animation duration and application-window animation duration controls (lower is faster).

Settings → Bar includes scrolling media titles and an optional CAVA soundwave driven by the current PipeWire output. One audio capture serves every monitor. Tray icons open their supplied menus on left or right click; icons without menus activate their application. Middle-click retains the application’s secondary action.

The initial palette mode is **wallpaper**. Choose a wallpaper in the UI to derive its colors; before selection, lavender is the fallback. Videos use a cached first-frame poster. Palette extraction runs once per selected source, not every frame. Automatic dark/light mode follows local time (light 07:00–18:59). This release does not bundle a video, external wallpaper, or the generated design-reference artwork.

Optional generated theme includes live under `~/.config/gooba-shell/cache/theme/`: `kitty.conf` and `gtk-colors.css`. You can include/import those from applications you want to theme. App reload behavior varies; Isle never overwrites application configs automatically.

## Fullscreen wallpaper policy

The default is to pause videos on the affected monitor when a visible client is truly fullscreen. Hyprland's maximized mode is treated separately. Optional coverage detection also catches a single borderless window that geometrically covers the output, including scaled and rotated outputs.

The controller sends `pause=true` through mpv IPC and then **SIGSTOP to its owned process group**, so decoding/rendering work in that process stops. It resumes via SIGCONT and `pause=false`, with a one-second debounce by default. A wallpaper is not launched when the monitor is already fullscreen, locked, or off. Other monitors keep playing unless their own policy also pauses them.

Compositor events wake the policy immediately. A three-second fallback poll reconciles missed events and output changes. Slow settings/color operations run separately from this loop. If compositor state becomes unreadable, playback fails closed to frozen rather than assuming it is safe to resume.

The bundled lock wrapper informs the controller before invoking hyprlock and resumes policy afterward. For other lock entry points, invoke `isle-lock` or send `islectl locked true` / `islectl locked false` around the lock lifecycle. A parent-death signal prevents an owned player remaining orphaned and frozen if the shell is killed. Normal shutdown also continues then terminates stopped children.

`auto-safe` hardware decoding is the default. Inspect the wallpaper log to confirm the codec actually uses hardware decoding on your machine. Playback presets control blending duration and whether the outgoing video keeps decoding during the blend; they **do not transcode, reduce resolution, or claim to limit source FPS**. For a strict budget, use a sensibly encoded 1080p/1440p 24–30 FPS loop and measure it. Avoid a 4K/120 FPS source unless measurements justify it.

**Under 10% active GPU usage is a goal, not a measured guarantee.** Frozen playback aims to remove ongoing wallpaper decoding/rendering work, but compositor work, allocated video memory, and other processes remain. See [performance.md](docs/performance.md) for measurement steps.

## Validation and current boundaries

Run backend and interaction tests:

```bash
python3 -m unittest discover -s tests -v
```

Qt rendering/interaction tests additionally need `PySide6` (`python-pyside6` on Arch). To render the actual UI components with clearly identified sample data:

```bash
python3 tests/render_ui.py /tmp/isle-ui-check
```

The build environment ran 39 tests: 38 passed; one Unix-socket integration test was skipped because that environment prohibits Unix-domain server sockets. Fifteen Qt UI views were rendered and inspected, including four-edge placement. The real shell's Quickshell/Wayland layer handling and desktop services still require the target-machine checks in [acceptance.md](docs/acceptance.md).

This is a custom shell inspired by Noctalia's settings breadth, not a Noctalia fork or drop-in plugin host. Current boundaries:

- Video and static-image wallpapers; no Wallpaper Engine scene/web project interpreter.
- No backdrop blur shader, wallpaper playlist scheduler, weather provider, third-party widget plugin API, or per-application notification rules yet.
- Notification history lasts for the shell session; it is not written to disk. Rich HTML, inline notification replies, and image attachments are not implemented.
- Wi-Fi uses basic password/saved-profile connection; enterprise enrollment and captive portals still use your existing tools. Bluetooth PIN/confirmation pairing may require an external BlueZ agent. Audio-device selection and already-paired Bluetooth connections are provided in the shell.
- Brightness uses brightnessctl backlight devices; external DDC/CI monitor brightness is not included.
- Card reordering/resizing uses controls and column presets, not freeform drag-and-drop. Side bars use upright compact text with scrolling when modules exceed available length.
- Session lock is delegated to hyprlock, not reimplemented in QML. Existing authentication agents and portals remain necessary.

## Troubleshooting / uninstall

```bash
~/.local/bin/islectl doctor
~/.local/bin/islectl panel settings
~/.local/bin/islectl placement-revert
```

Diagnostics list missing commands and owned player states. Player logs are in `~/.config/gooba-shell/cache/wallpaper-<output>.log`; a failed player falls back to its poster and retries after 30 seconds. Shell messages also appear in the terminal where `isle` was started. Run `hyprctl configerrors` after adding your integration file.

Uninstall using the installed or extracted installer:

```bash
python3 ~/.config/gooba-shell/app/install.py --uninstall
```

Stop Isle first. The uninstaller removes its marked integration block, preserves later unrelated Hyprland edits, and restores replaced files. Your Isle settings and wallpaper sources are retained. Re-enable your prior shell's autostart entries and reload Hyprland.

## Source map

`ui/` contains reusable Qt Quick components. `shell.qml` supplies Quickshell windows, notification service, tray, and backend bridge. `backend/core.py` contains validated settings and pure policies. `backend/wallpaper.py` owns player lifecycle. `backend/service.py` implements service orchestration and desktop actions. `bin/` contains launch/control/lock/measurement tools. `install.py` owns backups and integration.

See [sources.md](docs/sources.md) for the upstream APIs used.

## Default applications and sound

Settings → Default apps selects installed applications for Super+W (browser), Super+E (file explorer), Super+T (terminal), and Super+N (notepad). Initial choices are Helium, Thunar, kitty, and KWrite. These are Isle shortcut defaults; changing them does not alter unrelated MIME associations. The shortcuts work even while the shell is stopped.

The volume bar button opens Sound, with separate output and input device lists, default selection, volume and mute controls. The network button opens Devices for Wi-Fi and Bluetooth. Both panels also have their own Settings entries.

## Frozen screenshots, annotations, and wallpaper library

Print and Super+Shift+S capture a still frame before showing the region selector. Every monitor displays that frame while you select, and the saved image is cropped from the same frame. Escape cancels and removes the temporary snapshot; selecting across monitors and negative monitor coordinates is supported. Region captures use one pixel per logical desktop pixel. Full captures retain grim’s default scaling.

Click a screenshot notification (or its Annotate button) to open the shell’s annotation window. Pen, arrows, rectangles, text, colors and undo are available. Save copy & copy exports a separate PNG next to the original and copies it to the clipboard. Notification history can reopen the editor during the same shell session.

Wallpapers opens a separate themed gallery window, defaulting to ~/Videos/wallpapers. Set another folder in the picker or Wallpaper settings. Image and video thumbnails are cached; video previews are representative still frames. Apply to a chosen monitor or every monitor. Unreadable files report an error without blocking other choices.

The Gooba-inspired logo is an original rounded vector mark, using the current accent in the shell. The reusable SVG is assets/obsidian-isle-logo.svg.

## gooba shell behavior

The product is now gooba shell. All persistent shell files now live under `~/.config/gooba-shell`: `app/` is both the installed and development tree, `settings.json` stores preferences, `cache/` holds generated themes/previews, and `backups/` retains recovery data. Legacy locations are compatibility symlinks, not duplicate installations. Session sockets remain in XDG_RUNTIME_DIR. The `isle` commands and IPC identifiers remain compatible.

Session → Lock after minutes: **0 disables all automatic locking**, including before suspend. With all three session timers at zero, gooba shell does not run swayidle. Manual Super+L continues to work. Session changes replace the running idle policy immediately; automatic callbacks recheck the saved setting before locking.

Region captures now reuse a preloaded overlay in the running shell and use an uncompressed temporary frame to avoid full-desktop PNG compression. A standalone overlay remains available when the shell is stopped. The temporary frame is removed after capture/cancel.

The island pinches into a rounded drop, moves inward from its configured screen edge, then expands into the menu. Appearance → Animation duration controls its timing; Reduced motion disables the transition.


Game mode is available from Home, Settings → Game mode, Spotlight, or `islectl game-mode`.
It pauses live wallpapers, stops CAVA, quiets notification banners/sounds, disables shell motion,
and reduces closed-dashboard statistics polling to 30 seconds. It saves Hyprland blur/shadow/animation
settings before disabling them and restores their original values when switched off or the backend exits.
It does not alter game processes, clocks, or system power profiles. The setting persists across restarts.

Super+N now opens Gooba Notepad: UTF-8 files up to 1 MiB, a recoverable draft, undo/redo,
Open, New, and Save (Ctrl+S). Enter a destination path to save a copy; existing files require opening
first, and externally changed files are protected from accidental overwrites. Drafts live in `notes/draft.json`.

Gooba's shortcut launcher applies its generated theme to Kitty, Foot and GTK applications.
Kitty starts normally with saved-window-size restoration disabled; terminal window rules keep initial
client fullscreen/maximize requests from overriding Hyprland tiling. Existing application instances may
need reopening to inherit the theme environment. Niri/DMS application settings are not modified.
Application-specific themes (for example Helium's custom browser theme), web page content and apps
that ignore GTK themes retain their own colors; changing the default application cannot force those to match.


Settings now includes Keyboard, Mouse & touchpad, and Windows. Keyboard layouts and variants
come from the installed XKB catalog; primary/secondary layouts and their switching shortcut are
saved alongside key-repeat settings. Pointer controls cover speed, flat/adaptive acceleration,
scroll direction/speed, left-handed buttons, and touchpad behavior. Window controls cover inner
gaps, outer/single-window margins, workspace transition spacing, border thickness, and rounding.
These Hyprland-only preferences apply live and are also generated into `hypr/preferences.lua`
for login/reload. Explicit per-device or later custom rules may override global input preferences.
Every catalog setting has a functional explanation, and Settings search includes these descriptions.

Fastfetch uses the Gooba ASCII mascot in `assets/gooba-ascii.txt` and keeps the compact
system-information card. The editable template is `config/fastfetch.json`; the palette service
writes `cache/theme/fastfetch.json`, linked from `~/.config/fastfetch/config.jsonc`.
The logo and highlights use the exact current accent, while text uses the shell's readable foreground.
Changes appear on the next Fastfetch run. Niri's separate profile remains available.


Fastfetch now chooses one of six rounded, thick-stroke Unicode slime expressions on every run.
`bin/isle-fastfetch-logo` reads the current palette directly; expression files are in `assets/slimes/`.

Click the bar volume icon or the dashboard Audio button for master volume, an output-device dropdown,
per-playback-stream volume/mute, and separate microphone controls. The application mixer requires
`pactl` (Arch: libpulse) and the PipeWire PulseAudio service. Apps without playback streams do not appear.

Super+G toggles the Game bar on the active monitor. Its Audio tab hosts the mixer; Capture offers
region screenshots and monitor recording with optional system audio (never microphone audio).
Recording uses gpu-screen-recorder at 60 fps/H.264 and saves into `~/Videos/Recordings`.
A REC button appears in the compact bar while recording. Stop and save from the Game bar;
a normal shell/backend exit finalizes its recording. Recorder failures keep a neighboring .log file.
Actual GPU capture requires an accessible desktop and the permissions expected by gpu-screen-recorder.

Settings → Dock enables a floating bottom dock, selects its monitor/size/margin, and manages pins.
The initial pins follow default browser/files/terminal/notepad choices. Additional running-window buttons
focus those windows. The dock hides over fullscreen windows and while the island is expanded.

Super+Ctrl+S (or the dashboard workspace icon) opens the special-workspace manager. Show/hide an
overlay workspace, move the focused app into one, or return one of its windows to the active desktop.
Settings → Special workspaces accepts comma-separated names for up to twelve overlays.
Existing Super+D communication, Super+M music, and other special-workspace rules remain unchanged.


Settings → Shortcuts lists the compositor's configured bindings (including media keys, mouse
bindings, window management, and special workspaces). Enter a Hyprland key combination and Apply;
blank disables it, Reset restores it, and collisions are rejected. Action callbacks and release,
mouse, locked, and repeat flags stay attached to their original action. Remaps are saved in
`~/.config/gooba-shell/shortcuts.json` and generated `hypr/shortcuts-overrides.lua`. The main
Hyprland Lua config captures bindings before loading its modules and applies remaps at the end.
The editor reloads Hyprland and restores the previous mapping if reload validation fails.
Keyboard layout changes show a quiet notification. Configure the layout switch under Keyboard.

Super now requests keyboard focus as Home opens; the island buffers search characters during
its expansion animation. Search fields take focus once visible. The Game bar is a separate
screen overlay on the active monitor; Escape, Super+G, and clicking outside dismiss it.

Dock settings include icon size, edge margin, internal padding, button spacing, auto-hide,
and hide delay. An auto-hidden dock reveals from its bottom screen edge.

Open Weather using the dashboard cloud icon or Spotlight. Set a city and country under
Settings → Weather, and choose Celsius or Fahrenheit. Weather uses Open-Meteo's current and
five-day forecast APIs (https://open-meteo.com/en/docs), with GeoNames location lookup.
Requests run off the UI thread, cache for 15 minutes, and preserve the last forecast offline.
No automatic location detection is used. The session grid offers Lock, Suspend, Hibernate,
Restart, Shut down, and Log out. Hibernate uses systemctl and reports failures when the host
has no working hibernation setup; Log out exits this Hyprland session.


Notification banners are suppressed while a game is visible on an active workspace, independently
of Game mode. Sound still follows the Sound/volume preferences; DND silences both. Detection uses
the compositor game tag, Steam app classes, and gamescope; non-Steam games can use the `game` tag.
Non-game fullscreen apps keep normal banners. Settings → Notifications → Notification display
selects Main or Active; the chosen output is captured when each notification arrives.

Settings → Shortcuts now waits for Hyprland's applied-mapping acknowledgement after reload and
checks structured config errors, restoring prior mappings if validation fails. Record captures
keys with desktop-shortcut inhibition and saves the combination; Escape cancels. Manual entry
still uses Apply. Wallpaper is assigned to Super+Alt+W. Dropdown controls share IsleCombo's
palette-based surfaces, text, hover/selection colors, and scrolling popup.

Click the Home profile image to choose a PNG/JPEG/WebP portrait. Gooba copies and crops it to
`profile/avatar.png`; the original can be moved afterward. The manual/idle lock launcher generates
`cache/theme/hyprlock.conf` at each lock using that portrait and the current wallpaper palette.
Authentication remains handled by hyprlock/PAM.

Notepad supports recoverable tabs, bold/italic/underline, bulleted and numbered lists, and image
pasting through Ctrl+V or Paste. Use the image selector and width control to resize inline images
while retaining their aspect ratio. Save `.html` to preserve formatting and embed pasted pictures;
`.txt` saves plain text. Each file retains conflict checks. The existing 1 MiB document limit
also applies to embedded-image HTML. Unsaved tabs recover from `notes/session.json`.

Process refreshes retain the task list's scroll offset; changing its search or sort starts at the top.
The Game bar has a top capture strip and a left mixer with a transparent center. Screenshot
annotation has a custom #RRGGBB field and a translucent highlighter alongside the opaque pen.

The standalone Gooba login theme is in `greeter/`; it uses greetd authentication and offers both
Hyprland and Niri. It is NOT activated by the user-level shell installer. Review and install it with:

    sudo python3 ~/.config/gooba-shell/app/greeter/install.py --user gooba

This copies a public snapshot of the avatar and palette, backs up `/etc/greetd/config.toml` as
`/etc/greetd/config.toml.before-gooba`, and selects the Gooba greeter on the next boot. It does not
restart greetd or remove DMS/Niri. Rerun it to update the login avatar/palette. Restore the original:

    sudo python3 ~/.config/gooba-shell/app/greeter/install.py --user gooba --restore

The login UI and compositor config can be validated offline, but a real authentication/session
handoff still needs testing after administrator installation.

### Display settings

Settings → Displays starts with a draggable desktop map. Display rectangles use logical
resolution (including scale and rotation), show output names in their centers, and snap
to adjacent edges. Drag vertically to align different-height displays or enter exact X/Y
coordinates, including negative positions. Select a display for its supported resolution,
aspect ratio, refresh rate, scale, rotation, and enabled state. Aspect ratio chooses a
supported mode rather than stretching the image.

Preview changes temporarily applies the layout. Choose Keep within 20 seconds to persist
it across logins; Revert or the independent timeout restores the previous layout.
Overlapping layouts and disabling every display are rejected. Saved configuration lives
in `~/.config/gooba-shell/displays.json` and `hypr/displays.lua`. Refresh discards unsaved
edits and reads the currently connected monitors.

### Gooba Files

Run `gooba-files [folder or URI]`, choose **Gooba Files** in the launcher, or use
**Super+E** when selected in Settings → Default apps. This is a standalone Qt Quick
window; it shares the shell's live palette, typography, rounded icons and controls.
It does not require the main island process to browse files. Preferences and bookmarks
live in `~/.config/gooba-shell/files.json`.

- Places, mounted volumes, Trash, and removable bookmarks; editable location and breadcrumbs.
- Tabs (Ctrl+T / Ctrl+W), split panes (F3), grid/details views, sorting, hidden files (Ctrl+H).
- Back/forward (Alt+Left/Right), parent (Alt+Up), location (Ctrl+L), recursive filename search (Ctrl+F), refresh (F5).
- Ctrl/Shift multiselection, Ctrl+A, copy/cut/paste, rename (F2), new folder (Ctrl+Shift+N), new empty files.
- Confirmed Trash (Delete), restore from Trash, default-app opening, Open With, terminal here.
- URI drag-and-drop with a copy/move confirmation, including between split panes.
- Image and text previews, file type, size, timestamps, and Unix permissions; F4 toggles the preview.
- ZIP creation and ZIP/TAR extraction into new folders, progress and cancellation.

Operations never overwrite existing destinations. Conflicts stop the operation with a
completion count. Cancellation keeps completed work and any partial destination; it does
not roll back an entire batch. Archive extraction rejects links, special files and paths
outside its new destination; maximum 10 GiB / 100,000 entries. ZIP creation rejects symbolic
links rather than following them. No permanent-delete action is provided.

This is a working initial file manager, not full Dolphin parity. Search matches filenames,
not indexed document content, and reports partial results after 12 seconds / 50,000 scanned
entries / 10,000 matches. Remote locations depend on already available GIO/GVfs mounts;
interactive remote-login dialogs, permission editing, and Dolphin plugins are not implemented.
Image/text previews are local; unsupported types show metadata. Core GIO/GVfs, python-gobject,
Pillow, and wl-clipboard provide the desktop integration. Settings can switch Super+E back
to Thunar at any time without changing another session's file-manager defaults.

### Reliable settings saves

Settings writes merge each changed key with the latest on-disk configuration under a
file lock. The service reloads externally changed settings before commands and during
maintenance. The settings footer reports save acknowledgements and distinguishes a
rejected value from a saved preference whose runtime application failed. Failed runtime
services retry independently; telemetry and wallpaper decoding do not hold the settings
command lock. Slider keyboard changes commit after a short debounce, and unchanged
setting catalogs no longer rebuild the editor after each save.

Gooba Files defaults accept the builtin ID, desktop filename, and desktop-file path
used by older running versions of the Settings panel.

### Profile, app choices, and efficiency

Managed profile pictures retain PNG alpha and use an antialiased circular mask generated
once on import. The dashboard supplies a live palette-colored card background and accent
ring, so transparent pixels follow wallpaper colors without regenerating the picture.
Default-app pickers use desktop categories and MIME capabilities for browser, file-manager,
terminal, and editor roles; the launcher continues to list all applications. Terminal-server
helpers and folder-opening IDEs are excluded from inappropriate default-app lists.

Desktop metadata is cached with modification time, size, inode and change-time invalidation.
Settings reloads skip parsing unchanged files. Gooba Files avoids sending or rebuilding
unchanged directory models, retains only the active grid/list model, and stops polling hidden
panes. Animations, effects and their frame rates are unchanged. In a local 1,000-file check,
unchanged refresh traffic fell from 298,262 bytes to 268 bytes; warm app discovery was about
5–6 ms. These are component measurements, not whole-desktop CPU/GPU benchmarks.

### Translucent Files, zsh and OpenRGB

Gooba Files uses the Appearance opacity setting for its window backdrop. Folder panes,
Places and the inspector remain softly tinted cards; ordinary toolbar/navigation icons
have transparent backgrounds until hovered or focused. Text and icons stay fully opaque.
Reopen existing Files windows after updating their QML.

The local zsh integration sources `app/config/zsh/gooba.zsh` after Oh My Zsh. It preserves
Agnoster's layout while tinting its segments, suggestions and both installed syntax
highlighters. New Hyprland terminals load the colors automatically; existing terminals
can source that file once. Later palette changes are picked up at the next prompt using
zsh's builtin file reader, without launching a process. Other desktop sessions retain
their own themes; `GOOBA_SHELL_THEME=1` explicitly opts in outside Hyprland.

The optional `openrgb/template.json` is a copy of this machine's StarryNight effect and
zone assignments. Palette generation writes `cache/theme/Gooba Shell.json`, linked into
`~/.config/OpenRGB/profiles/Gooba Shell.json`. Select **Gooba Shell** in OpenRGB to load it
with the Effects Plugin installed. Stars use the accent and the background uses the
shell background. Reload the profile after palette changes to update a running effect.
Existing profiles are untouched; no hardware detection or automatic device writes are
performed by the shell. The template is machine-specific: replace its zone assignments
when moving to another computer. OpenRGB's RGBColor packing is documented in its
[controller interface](https://github.com/CalcProgrammer1/OpenRGB/blob/master/RGBController/RGBControllerInterface.h).

Restart the shell service after this code update to enable the new automatic palette
exports. The current palette files have already been generated for this installation.

### Visual appearance library and settings navigation

Settings now has seven groups: Personalization, Desktop, Hardware, Input,
Apps & services, Gaming & session, and System. Each group shows its related pages
as tabs. Every former page remains available; search matches setting names,
descriptions, keys and page names and navigates to a matching page.

Personalization → Appearance provides visual grids of installed icon themes,
cursor packs and font families. Refresh rescans user and system XDG icon paths
and Fontconfig. Icon samples resolve theme inheritance through GTK; cursor previews
are actual first-frame Xcursor images decoded with libXcursor, cached as PNGs;
fonts render their own sample text. This picker currently lists Xcursor-compatible
packs, not Hyprcursor-only packs without an Xcursor fallback.

Selections use the regular acknowledged settings-save path. Application and file
icons update in Gooba's search, dock, notifications, mixer and Files; shell action
icons retain the original rounded design. Shell fonts update live. Standard GTK
icon/font/cursor preferences are applied through GSettings while connected to
Hyprland (these are user-wide toolkit preferences, not edits to other shells).
The compositor cursor is applied with
[`hyprctl setcursor`](https://wiki.hypr.land/Configuring/Using-hyprctl/).
Restart applications that cache their cursor/theme. Cursor size is adjustable below
the picker; default-app launches also receive the selected cursor environment.
Selections persist in settings.json and are reapplied on shell/compositor startup.
Dependencies: existing Python GObject + GTK 3, Pillow, Fontconfig, libXcursor;
GSettings applies the standard toolkit preferences.

### Gaming overlay social panel

Super+G dims the desktop with a 40% black backdrop, keeping capture controls at
the top, the mixer at the left and Social at the right. Clicking outside or Escape
closes the overlay. Discord and Teams cards distinguish an installed client from
a running client and a web fallback. They focus an existing supported client,
launch its desktop entry, or open the official web app. Browser tabs are not
misidentified as signed-in clients. The shell does not embed chats, retrieve friends
or collect credentials; authentication, messaging and calls happen in the service's
own application. No account actions are performed when opening the overlay.

### Gooba packs, liquid surfaces, restart and annotation colors

**Personalization → Appearance → Icons → Gooba Icons** restores the shell's original
rounded glyphs for supported file/application icons. This is a standard SVG icon theme,
generated from `ui/IsleIcon.qml`: folder/home/shell icons use the wallpaper accent and
other glyphs use the foreground color. Adwaita/hicolor provide unmodified third-party
application logos and missing icons. Palette changes regenerate the pack and refresh
Gooba image URLs. The managed theme lives in `share/icons/Gooba`; its toolkit-facing
link is under `~/.local/share/icons/Gooba`.

**Cursors → Gooba Cursors** provides original rounded pointer, hand, text, crosshair,
move, resize, grab, forbidden, help and animated slime-busy shapes. Neutral light/dark
outlines remain readable against either theme. Seven native sizes (16/24/32/48/64/96/128 px)
and standard Xcursor aliases are included. SVG sources are in `assets/cursors`;
`tools/build_cursors.py` rebuilds the compiled pack using rsvg-convert and Pillow.
Neither tool is needed at runtime to use the shipped cursors. The pack stays inside
`app/assets/GoobaCursors`, exposed through a managed user icon-directory link.

**System → Advanced → Restart Gooba Shell** flushes note drafts, gracefully stops the
backend (including owned wallpaper/audio services), then performs a hard Quickshell
reload after backend exit. It leaves independent application windows open. Restart is
disabled during recordings, annotations, pending settings saves, and unconfirmed display
or placement changes. Recording/display guards also exist in the backend.

Game overlay surfaces now expand from droplets, with the mixer and social panel splitting
out from the top. The wallpaper popup blooms from a droplet with squash/stretch. Closing
reverses the motion, and interrupted transitions continue from their current position.
Both obey the shell animation duration, reduced motion and game-mode settings. Specific
[Hyprland rules](https://wiki.hypr.land/configuring/core/rules/window-rules/) prevent
compositor slide animations from overriding these surfaces; other windows retain their
configured animation. Fresh installations include the same rules and both theme links.

Screenshot annotation **Choose color** opens a themed hue/saturation wheel with a
brightness slider and live swatch. No color-code typing is needed. The wheel also supports
keyboard hue/saturation adjustment with arrow keys; brightness uses the normal slider
keyboard controls. Pen and highlighter share the selected color, with highlighter opacity
still applied separately.

When Gooba Icons is selected, Gooba Files renders its original vector glyphs directly
for folders, documents, images, audio, video and executables. Unknown file types use
the Gooba document glyph, rather than inheriting an icon from another theme. Switching
packs updates open views through the saved settings; stale system-icon caches cannot
override Gooba glyphs. Other selected packs continue to use their themed images.


### Wallpaper switching and cursor refinement

Wallpaper Apply/Remove in the picker now uses a temporary, input-transparent surface
on the bottom layer, above the wallpaper and below application windows. It fades to
the current theme background, waits for the compositor-side change, then reveals the
new wallpaper with an eased fade. This is a fade-through-color illusion, not video-frame
crossfading or screen capture. It adds no ongoing video decoding and is hidden when idle.

The UI acknowledges coverage before sending the change, with a bounded fallback if an
output cannot render. The backend checks mpv's `video-out-params` readiness for up to
three seconds; a slow/failed player falls back to its cached still preview. Static
images preload before the reveal. Multiple selected monitors participate in the same
change. A watchdog releases the effect if the service stops responding. Reduced-motion
and game-mode settings bypass the effect. Direct config edits/legacy control messages
without a transition request retain the existing immediate behavior.

Gooba Cursors now has tiny slime expressions, rounder pointer contours and a 12-frame
blinking/squashing busy cursor. Static pointing/text/resize cursors do not wobble. Each
native size is rendered at 4× and downsampled for clean edges; 128px supports larger
scaled pointers. Restart the shell and reselect Gooba Cursors to refresh clients that
cache cursor images. Cursor artwork remains neutral for readability on both themes.

The Rust evaluation, measured workload timings and recommended decision gates are in
[docs/RUST_ASSESSMENT.md](docs/RUST_ASSESSMENT.md). No Rust migration was performed.

## Native wallpaper renderer

[Gooba Wallpapers](docs/WALLPAPERS.md) now owns images and muted looping videos in one persistent scene per monitor. Selection, per-output assignments, palettes and pause policies remain in shell settings. The previous cover-and-switch effect and mpvpaper launcher have been retired.

## Updates

Check for stable releases in Settings → System → Advanced. Automatic daily checking can be disabled. The current updater requires a public repository; private-repository authentication is not implemented. See [release packaging and recovery](docs/UPDATES.md).

## Instant Replay

Enable a rolling GPU replay buffer in Super+G and save recent gameplay with Super+Alt+R. Replay starts off. See [clip controls and GPU performance validation](docs/INSTANT_REPLAY.md).

## Gooba Media

Watch videos, listen to music and browse photos in a standalone window themed by the shell. Launch **Gooba Media**, run `gooba-media`, or choose it through Gooba Files’ **Open with** menu. [Controls and supported features](docs/MEDIA_PLAYER.md).
