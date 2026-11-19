# RX 9070 XT measurement protocol

The project has not been benchmarked on an RX 9070 XT. Measure the wallpaper's incremental cost against a static baseline under the same desktop conditions.

1. Keep the same resolution, refresh rate, monitors, foreground apps, and power profile.
2. Set a static wallpaper; let the system settle. Run:
   `isle-benchmark --seconds 60 --output baseline.csv`
3. Select your intended video. Let it settle, then:
   `isle-benchmark --seconds 60 --output live.csv`
4. Inspect `islectl doctor`: the affected player should have `frozen: false`.
5. Enter true fullscreen in a game. Use another terminal/SSH session to inspect diagnostics without leaving fullscreen. The affected player's `frozen` should be `true`, with a fullscreen reason. On a second monitor, unrelated wallpaper should remain active.
6. Run a gaming sample with the same game scene and compare against a static-wallpaper gaming sample. Whole-GPU utilization during a game cannot isolate wallpaper cost.
7. Exit fullscreen; the player should resume after the configured delay. Repeat with display-off, bundled lock, workspace changes, and monitor disconnect/reconnect.

The measurement script records AMD sysfs busy percentage and VRAM usage once per second, when those counters are exposed. These are **whole-adapter** counters, not per-process attribution; missing counters are labeled unavailable. Compare median and high-percentile values, not one instantaneous peak. A video decoding engine can have different utilization from the graphics engine, and a frozen player can retain allocated VRAM.

For detailed inspection, an AMD GPU monitoring tool that shows per-engine activity can supplement these samples. This project deliberately avoids claiming a percentage based on an untested device.

If playback is expensive:

- Confirm hardware decoding in the player's log; `auto-safe` is a request, not proof of successful hardware decode.
- Try the efficient rendering preset; it changes scaling/interpolation, not video frame rate.
- Use a smaller or lower-FPS source encoded for your supported hardware decoder.
- Enable coverage pause for borderless windows that do not request compositor fullscreen.
- Enable pause-on-battery where appropriate.
- Choose a static wallpaper on secondary monitors during gaming if you want every player idle.

The code uses per-monitor event-driven pausing with a three-second reconciliation fallback. The freeze path requests an mpv pause before SIGSTOP; IPC waits are bounded. SIGCONT precedes any subsequent mpv command or normal shutdown. Fullscreen handling is separate from thumbnail extraction and slower device commands.
