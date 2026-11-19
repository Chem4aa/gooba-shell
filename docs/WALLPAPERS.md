# Gooba Wallpapers

Gooba Shell now has a dedicated wallpaper backend. It does not launch mpvpaper or use an opaque cover to disguise switching players. Python supervises one persistent Quickshell/Qt Multimedia renderer per assigned monitor. Images and muted, looping videos share two layers in the same scene.

## Use

Restart the shell from **Settings → Advanced → Restart shell** after installing this update. Existing wallpaper assignments, the wallpaper gallery, apply-to-all, crop/fit/stretch, wallpaper colors, and playback policy settings carry over. No settings reset or wallpaper import is needed.

Choose a wallpaper in the gallery as usual. The old scene remains visible while the next image loads or the next video produces a frame. The incoming layer then fades over the old one; the outgoing decoder is released after the fade. Multiple requests during a fade are coalesced to the latest selection. Failed video playback uses its cached preview. If an incoming image and its fallback cannot load, the current scene stays visible.

The existing appearance animation duration controls the transition: efficient uses 1.5×, balanced 3×, quality 4×, capped at 1800 ms. Efficient pauses the outgoing video during the fade; other presets keep both playing. Reduced motion disables the blend. These presets do not change source resolution or FPS. Two decoders can be active briefly during a video-to-video transition.

Fullscreen, display power, lock, battery, covered-window and game-mode policies remain in the shell supervisor. Pause commands pause playback rather than suspending the entire renderer. A renderer starting while paused shows the cached preview and starts playback on resume. Static images need no continuous updates once rendered. Wallpaper colors continue to come from cached representative frames, not continuous video sampling.

## Dependencies and hardware decoding

Required: `quickshell`, `qt6-multimedia`, `qt6-multimedia-ffmpeg`, and `ffmpeg` (preview extraction). The dependency installer includes these. Existing mpv/mpvpaper packages are not uninstalled, but Gooba no longer invokes them.

Both saved automatic decoding choices (`auto` and legacy `auto-safe`) use Qt's automatic decoder selection. `vaapi` requests VAAPI and `no` disables hardware decoding. Changing this setting restarts renderers because Qt selects its decoder backend at process startup. Actual acceleration depends on the codec, GPU and drivers; inspect logs rather than assuming it works.

Rendering uses [Qt VideoOutput](https://doc.qt.io/qt-6/qml-qtmultimedia-videooutput.html). Decoder choices use the documented [Qt FFmpeg environment controls](https://doc.qt.io/qt-6/advanced-ffmpeg-configuration.html); these are private Qt configuration interfaces and should be rechecked after Qt upgrades. No AudioOutput is attached, so wallpaper audio cannot enter the desktop audio graph.

## Architecture and diagnostics

- `backend/wallpaper.py`: monitor lifecycle, atomic control files, pause/resume delays, cached posters, crash backoff, process ownership and status.
- `bin/gooba-wallpapers`: renderer launcher and parent-death protection.
- `wallpapers/shell.qml`: input-transparent, keyboard-unfocused Wayland background layer and control-file watcher.
- `wallpapers/WallpaperScene.qml`: first-frame gate, two-slot blend, latest-request queue and resource release.
- `wallpapers/WallpaperSlot.qml`: still image, muted looping MediaPlayer, first-frame detection and timeout fallback.

Controls live in the shell runtime directory as `wallpaper-<monitor hash>.json`; logs are in `~/.config/gooba-shell/cache/wallpaper-<monitor hash>.log`. Each request includes generation, local file URLs, media type, fit, pause and duration. The renderer acknowledges the generation only after its transition finishes. The supervisor ignores stale replies. Status exposes `backend`, `ready`, `frozen`, `reasons`, `fallback` and `error`. No global process killing is used. Disconnecting a monitor terminates only its owned renderer; a crashed renderer retries after 30 seconds while the shell shows the still fallback.

The launcher is a private rendering entry point, not a second settings store. To automate selections, use the shell's existing API, for example:

```sh
islectl json '{"op":"wallpaper","monitor":"*","value":"/absolute/path/wallpaper.mp4"}'
```

## Validation and limits

Automated tests exercise real image blending with pixel checks, decoding a generated video through Qt/FFmpeg, first-frame readiness, pause/resume, bad-video fallback, outgoing-slot cleanup, rapid selections, atomic controls, monitor isolation, crash backoff and process termination. The Qt software scenegraph used for headless tests does not capture VideoOutput pixels, so decoder readiness and image compositing are tested separately.

Live Wayland layer ordering, GPU acceleration, power usage and perceived smoothness on physical monitors still need a desktop check. The installed Quickshell currently reports that it was built against Qt 6.11.2 while the installed Qt is 6.12.0; rebuilding/updating Quickshell to match Qt is recommended before diagnosing runtime crashes. This update does not rebuild system packages.

Video wallpapers are local video files; Wallpaper Engine scene/web projects are not supported.
