# Windows cursor packs

Gooba's appearance picker imports recognized Windows `.cur` and animated `.ani` packs placed in `~/.local/share/icons/<pack>/` (or `$XDG_DATA_HOME/icons/<pack>/`) and `~/.icons/<pack>/`. Open Settings → Appearance → Cursors to scan and preview them. Select the imported theme normally; no separate background process is needed.

`Seed_cursor_SnooAh` is installed as **Seed cursor SnooAh**. All 13 supplied roles are converted, with 4-frame normal/selection animations and 6-frame busy/progress animations. The original 32-pixel artwork and Windows files are retained; larger cursor sizes use resampling rather than extra source detail.

Conversion adds `cursors/`, `index.theme` (only when absent), and `.gooba-windows-cursors.json` beside the originals. Existing native themes without Gooba's import marker are never overwritten. The manifest caches source fingerprints; unchanged files are not regenerated. Source images, transparency, hotspots, ANI sequence ordering and frame delays are retained. Native output includes 16, 24, 32, 48, 64, 96 and 128-pixel sizes, standard Linux cursor aliases and Adwaita inheritance for missing roles.

Supported file names include Normal_select, Help_selection, Working_in_background, Busy, Precision_select, Text_select, Handwriting, Unavailable, Vertical_resize, Horizontal_resize, Diagonal_resize1/2, Move, Alternate_select and Link_selection. Spaces, hyphens and underscores are interchangeable; common names such as arrow, pointer and wait also work. Animated files take precedence when both formats exist for a role. Raw bitmap ANI variants and arbitrary unnamed role sets are not imported; they need conversion or renaming first.

Manual conversion, with errors printed directly:

```sh
python3 ~/.config/gooba-shell/app/tools/import_windows_cursors.py ~/.local/share/icons/Seed_cursor_SnooAh
```

Format references: [Pillow image formats](https://pillow.readthedocs.io/en/stable/handbook/image-file-formats.html) and [SDL's Windows animated cursor implementation](https://github.com/libsdl-org/SDL/blob/main/src/video/windows/SDL_windowsmouse.c). Tests cover animation sequences and timing, hotspots, transparent DIB/PNG cursor payloads, malformed files, native-theme preservation, repeat-import caching and picker previews.
