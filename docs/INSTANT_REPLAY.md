# Instant Replay clips

Open **Super+G** and enable Instant Replay in the capture strip at the top. Select the monitor before enabling it. Replay keeps compressed recent gameplay in RAM; **Save clip** writes it to `~/Videos/Clips`. **Super+Alt+R** saves without opening the overlay. The shortcut is registered through the existing Hyprland shortcut catalog and can be changed in Settings → Input → Shortcuts after reloading Hyprland. Existing user bindings on that key take precedence.

The buffer starts empty. A save during warmup contains only the available footage; the first two seconds are reserved for encoder startup. Saving keeps the buffer running, allowing subsequent overlapping clips. Turn off replay to release the encoder and discard unsaved footage. The UI reports a saved clip only after the recorder acknowledges completion and the file exists.

Replay is off on shell startup and never starts automatically. Locking the session, losing the capture monitor or losing the compositor stops it. No auto-resume. Regular recording and replay are mutually exclusive to prevent duplicate encoders. Stop replay before restarting or updating the shell.

## Preferences and resource use

Settings → Gaming & session → Game mode also exposes replay preferences. The game overlay offers the same duration, quality and system-audio controls. Preferences persist; changes take effect on the next start.

| Preset | Resolution limit | Maximum FPS | Video bitrate |
| --- | --- | --- | --- |
| Efficient | 1280×720 | 30 | 4 Mbps |
| Balanced (default) | 1920×1080 | 30 | 8 Mbps |
| Smooth | 1920×1080 | 60 | 12 Mbps |

Choose 15, 30, 60, 120 or 300 seconds. These are maximum retained durations; keyframes affect exact clip boundaries. Aspect ratio is preserved. Output is SDR H.264 in MP4; optional system audio is AAC. Microphones are not captured.

Encoding uses GPU Screen Recorder's hardware path with CPU fallback explicitly disabled, variable frame rate, CBR, performance tuning and RAM storage. Saving muxes the existing compressed buffer without an additional encoding pass. The shell has no periodic replay poller; an asynchronous process watcher and one IPC request per save handle control. While off there is no replay encoder, capture worker or polling task. RAM estimates shown in the UI cover compressed payload only: encoder surfaces, audio buffers and process memory add overhead. GPU load, power and game performance still require measurement on the actual machine.

A recent `gpu-screen-recorder` exposing `-ipc` is required (development used its installed 6.1.5 manual). Unsupported encoders, permission errors and recorder startup failures are reported, rather than falling back silently to CPU encoding. The latest recorder log is `$XDG_RUNTIME_DIR/obsidian-isle/replay.log`. Clips are not trimmed or deleted automatically.

## Performance validation

The development environment does not expose `/dev/dri` or an NVIDIA GPU device. **Live replay correctness and GPU performance are not yet certified.** Automated tests validate command construction, lifecycle and IPC handling with controlled doubles, configuration, lock/recording guards, the UI and the benchmark's full decode checks using generated media. Those tests do not establish gaming performance.

In a terminal in the real desktop session, turn off Gooba replay and any other recorder, then run:

```sh
python ~/.config/gooba-shell/app/tools/benchmark_replay.py \
  --monitor DP-1 --audio \
  --output ~/Videos/gooba-replay-benchmark \
  --workload 'Repeatable game benchmark, fixed resolution and settings'
```

Replace `DP-1` with the actual monitor name. This explicitly captures the selected display and its system audio. It tests all three presets, with a 30-second baseline before each, five seconds of warmup, 120 seconds of capture and three successive saves. It writes actual clips and `report.json`. It never starts automatically with the shell.

Keep the workload repeatable and unchanged between each baseline and replay phase. Repeat for an idle desktop, a representative game, and the heaviest game you use; use a different output directory for each run. Compare the game's own average FPS, 1% lows and frame-time plots between replay-off and replay-on runs as well. GPU percentages alone cannot establish smooth gameplay.

The report includes per-device utilization, available encoder counters, VRAM, NVIDIA power when available, recorder CPU/RSS/I/O, save latency, clip duration, codecs and full-file decode results. Unsupported metrics are **null**, never fake zero readings. Baselines and capture samples are retained for inspection. Stop/error paths release the owned encoder. Reports distinguish blocked validation from completed capture tests; even successful capture results require performance review. Saved audio still needs a listening check for synchronization, and footage needs visual inspection for black frames or glitches.
