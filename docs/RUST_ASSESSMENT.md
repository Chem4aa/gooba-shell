# Rust assessment — Gooba Shell, 2026-11-07

**Recommendation: keep QML/Quickshell and Python for now. Consider a small Rust helper only after live profiling identifies a persistent bottleneck. A full rewrite is not justified by the measurements available.**

## What actually runs where

The service layer contains 35 Python modules / 2,869 lines; the UI directory contains
46 QML files / 2,524 lines at this assessment. Counts exclude tests, tools, standalone
file-manager QML, entrypoints, and generated data. Python owns configuration, process
lifecycle, GIO integration, polling and JSON messages. Quickshell/Qt owns rendering,
input and layer-shell surfaces. mpvpaper/libmpv owns video decoding/playback, ffmpeg
extracts cached posters, and Pillow handles images. A Python-to-Rust port would not
replace most of this native work.

Qt Quick already renders through a native scene graph, potentially on its own render
thread ([Qt documentation](https://doc.qt.io/qt-6/qtquick-visualcanvas-scenegraph.html)).
The abrupt wallpaper change came from stopping one player before presenting its
replacement, not from evidence of Python saturation. The added transition addresses
that lifecycle issue directly. Language choice would not automatically fix it.

## Measurements and limits

Reproduce with `python3 tools/benchmark_migration.py`; raw results are in
[rust-benchmark.json](rust-benchmark.json). Python 3.14.9, 15 runs per warm workload:

| Workload | Median | Maximum |
|---|---:|---:|
| Discover 175 installed apps, warm metadata cache | 4.967 ms | 5.638 ms |
| Enumerate 1,000 local small files through GIO | 11.811 ms | 12.344 ms |
| JSON-encode that complete listing | 0.640 ms | 0.810 ms |
| Sample 1,000 synthetic `/proc` entries | 8.006 ms | 8.519 ms |

The first application scan took 96.392 ms (Python metadata cache cold; OS caches were
not flushed). An unchanged folder response was 266 bytes instead of 297,260 bytes,
showing that the existing incremental-response optimization already removes most IPC
traffic for that case. Filesystem reads still happen to detect changes reliably.

These are isolated filesystem microbenchmarks, not live desktop performance results.
They do not measure your games, GPU power, Wayland frame pacing, service idle CPU/RSS,
remote GIO mounts, huge directories, or actual application process counts. No Rust
implementation was benchmarked, so no speedup or RAM saving is claimed. The maximum
column is the maximum of 15 samples, not a tail-latency guarantee.

## Options

| Option | Potential benefit | Cost / risk | Recommendation |
|---|---|---|---|
| Keep Python + QML | Fast iteration; mature current integration and regression coverage | Interpreter overhead; polling/subprocess costs remain | Best current tradeoff |
| One Rust JSON-lines helper | Lower allocation/runtime overhead in a proven hotspot; bounded worker ownership | Another build artifact and IPC protocol; packaging and failure recovery | Pilot only after profiling |
| Rewrite all Python services in Rust | Stronger static checking and native service startup/runtime | Rebuild GIO/device/config/persistence/process behavior; memory-safe Rust alone does not prevent logic bugs or races | Not currently justified |
| Replace QML/Quickshell too | Full control over a new shell stack | Reimplement layer-shell, tray, notifications, focus, clipboard, text editing, UI accessibility and existing visuals | Highest risk, least evidence of benefit |

## Where a future Rust pilot could make sense

1. **Process telemetry**, if real workloads show frequent sampling using meaningful CPU.
   It is bounded, has PID-reuse and permission safeguards, and already has tests. Keep
   its JSON schema, including start-time identity, unchanged.
2. **File indexing or very large searches**, if profiling demonstrates CPU work rather
   than slow storage. Current ordinary directory listing is already modest. Preserve
   GIO handling of mounts, trash and application associations; do not replace it with
   local-only filesystem code.
3. **Long-running device listeners**, if polling and subprocess creation dominate.
   Switching to event-driven D-Bus can help in Python too; compare that simpler change
   against a Rust helper before crediting any gain to Rust.

Keep visual transitions, layouts and theme state in QML. CXX-Qt can expose Rust-backed
QObjects to QML ([upstream project](https://github.com/KDAB/cxx-qt)), but that is an
integration option, not a drop-in Quickshell backend replacement. An external helper
using the existing JSON-lines boundary is a smaller first experiment than introducing
an in-process Qt/Rust bridge and its build/ABI dependencies.

## Decision gate before migrating

Capture representative idle, search, large-folder, gaming and wallpaper-switch traces
on the live desktop: service and Quickshell CPU/RSS, process spawn counts, IPC volume,
and frame timing. Identify the portion attributable to our Python code. Improve event
handling/caching first where appropriate. If a hot path remains, build one helper with
protocol parity, cancellation and failure tests, compare end-to-end measurements on
the same workload, and keep the existing implementation as a fallback until parity is
proven. No full migration or new Rust runtime dependency has been introduced here.
