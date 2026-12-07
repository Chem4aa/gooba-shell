# Gooba Media

Open **Gooba Media** from Spotlight or the application launcher, or run `gooba-media [files…]`. In Gooba Files, right-click a supported file, choose **Open with → Gooba Media**. That choice is remembered for the file's MIME type in Gooba Files. System-wide defaults and existing remembered choices are preserved.

The player is a standalone window with the shell's live palette, fonts, rounded cards and controls. It runs only when opened. It shares the installed Qt Multimedia/FFmpeg backend; it does not start an extra transcoding service or scan a media library in the background.

- **Videos:** play/pause, seekable timeline, elapsed/total time, 5-second keyboard seeking, 0.25×–3× speed, volume/mute, fullscreen, and embedded audio/subtitle track selection when available.
- **Music:** playback, seeking, speed, volume, title/artist metadata, optional `cover.jpg`, `cover.png`, `folder.jpg` or `folder.png` artwork beside the track, queue ordering, shuffle and repeat-one/all.
- **Photos:** fit, zoom with scrollbars for panning, rotation, previous/next and timed slideshows. Animated GIFs play; rotation and zoom never modify the original file. Decoded still-image previews are bounded to the viewport/zoom and a 4096-pixel dimension limit to contain memory use.
- **Playlist:** Open multiple files, add files, open a folder, drag and drop local files, move an entry earlier, remove entries or clear the queue. Folder lists are nonrecursive and bounded to 1000 media files / 10000 examined entries. Mixed photo/audio/video queues are supported. A queue lasts for the current window; playback preferences are saved in `~/.config/gooba-shell/media.json`.
- **Shell integration:** MPRIS exposes video/music playback and metadata to the island and media-key clients. Live D-Bus access is required; playback itself does not depend on it. Photos are not advertised as audio/video tracks.

Keyboard: **Ctrl+O** opens files; **Space** toggles playback/slideshow; **Left/Right** seek 5 seconds (previous/next for photos); **M** mutes; **F** toggles fullscreen; **Escape** returns to windowed mode.

Local files are supported; network streams, external subtitle loading, library indexing, equalizers and media editing are outside this initial player. Codec availability depends on Qt Multimedia/FFmpeg and installed image plugins. Unsupported or damaged media produces an error in the window. Audio devices follow Qt's default output; use the shell audio mixer to route the app.

## Validation

Tests cover real generated H.264 video playback, seeking, speed changes and automatic queue advancement, WAV loading/metadata and pause controls, photo/queue behavior, the actual standalone window/bridge, URI handling, preferences, file-manager associations, MPRIS metadata units, installation and packaging. In the restricted development environment, playback tests disable audio output because PipeWire/PulseAudio cannot be reached. Audible output, live MPRIS control and hardware video decoding require the normal desktop session. The installed Quickshell also reports a pre-existing build/runtime Qt version mismatch; rebuild Quickshell against the installed Qt if runtime instability appears.
