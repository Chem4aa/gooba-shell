# Target-machine acceptance

Run after installing in a real Arch/Hyprland session. These checks cannot be replaced by the offscreen UI tests.

- `hyprctl configerrors` shows no errors from the integration file. Both new Lua and legacy integration files are generated, but only source the one matching your active configuration.
- Start `isle`; no Quickshell import/type errors. Confirm `islectl doctor` connects.
- Tap Super to expand/collapse. Existing Super combinations do not open Home accidentally. Test Super+Space as an alternate. Change conflicting existing bindings if needed.
- Type a multi-character app name from Home: the first character is retained; launch opens the actual app. Search and focus a real window. Calculate `(12+3)/5` and copy its result.
- Escape and outside click collapse correctly, returning keyboard focus to the application beneath.
- Move to each edge; expand inward without clipping. Test the position-revert timeout, monitor selection, monitor removal, fractional scaling, auto-hide, and a small screen.
- Add/remove/reorder cards and bar modules; restart and verify persistence. Import/export your config; invalid data should be rejected without losing the previous file.
- Select a static wallpaper and two differently colored videos. Verify palette changes once per wallpaper, remains stable while video plays, and can be overridden manually.
- Verify video appears above the poster and below windows. A broken source should leave a usable static fallback and an error message.
- Exercise true fullscreen, maximized, borderless coverage, active workspace changes, special workspaces, two monitors, DPMS, lock, and normal shell shutdown. Check frozen/resume state with `islectl doctor`.
- Play media through MPRIS. Verify track data, play/pause, track skipping, and seek where the player exposes duration/position.
- Verify output/input selection, microphone mute, Wi-Fi, existing Bluetooth connections, and available brightness controls. Unsupported hardware should not show invented readings.
- Send a notification with `notify-send`; verify attached banner, history, action, DND, and dismissal. Ensure no competing notification daemon owns the D-Bus name.
- Test system tray left/right click against your actual tray applications.
- Lock and unlock; test idle timers with short values. Confirm power actions require confirmation.
- Run the GPU measurements in performance.md. Record source dimensions/FPS/codec, monitor setup, GPU driver/Mesa, Quickshell, Hyprland, and mpvpaper versions along with results.

If a check fails, keep your previous shell available and attach the terminal error plus `islectl doctor` output when reporting it. The installer does not delete or replace unrelated desktop configuration.
