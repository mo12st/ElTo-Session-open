# ElTo default wallpaper (original, UNVERIFIED)

`elto-default.svg` is generated from `palette/elto-palette.json` by `python3 wallpaper/wallpaper.py`. Original artwork, no third-party assets. Edit the palette and rerun to recolor.

Set it in KDE: System Settings > Wallpaper > Add Image, or `plasma-apply-wallpaperimage wallpaper/elto-default.svg`.

## Animated wallpapers (L0, UNVERIFIED)

Put a `.gif`, `.apng` or `.webp` (animated) or a `.mp4`, `.webm`, `.mkv`, `.mov` in `~/.config/elto/wallpapers/` and set `options.wallpaper` to its file name (or use `ELTO_WALLPAPER=/full/path`). Images play with Qt's AnimatedImage; video needs `qt6-multimedia` with the ffmpeg backend, and without it the static wallpaper stays and the log says `ELTOWALL QtMultimedia unavailable`. Playback pauses on battery. It does not pause when a window covers it (no cheap signal for that in this session). Test clip, no artwork: `ffmpeg -f lavfi -i testsrc=duration=5:size=640x360:rate=15 t.gif` (or `t.mp4`).
