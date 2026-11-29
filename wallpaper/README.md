# ElTo default wallpaper (original, UNVERIFIED)

`elto-default.svg` is generated from `palette/elto-palette.json` by `python3 wallpaper/wallpaper.py`. Original artwork, no third-party assets. Edit the palette and rerun to recolor.

Set it in KDE: System Settings > Wallpaper > Add Image, or `plasma-apply-wallpaperimage wallpaper/elto-default.svg`.

## Animated wallpapers (L0, UNVERIFIED)

Put a `.gif`, `.apng` or `.webp` (animated) or a `.mp4`, `.webm`, `.mkv`, `.mov` in `~/.config/elto/wallpapers/` and set `options.wallpaper` to its file name (or use `ELTO_WALLPAPER=/full/path`). Images play with Qt's AnimatedImage; video needs `qt6-multimedia` with the ffmpeg backend, and without it the static wallpaper stays and the log says `ELTOWALL QtMultimedia unavailable`. Playback pauses on battery. It does not pause when a window covers it (no cheap signal for that in this session). Test clip, no artwork: `ffmpeg -f lavfi -i testsrc=duration=5:size=640x360:rate=15 t.gif` (or `t.mp4`).

### Wallpaper Engine scene/web (optional, partial, L0)

Not shipped and not required. If you install `linux-wallpaperengine` yourself (AUR, GPL-3.0) and own Wallpaper Engine on Steam (its `assets` folder is needed), put the project folder (with `project.json`, type scene or web) in `~/.config/elto/wallpapers/` and set `options.wallpaper` to the folder name. `Wallpaper.qml` then runs `elto-worlds/elto-wallpaper-engine run <folder> <output>`, hides its own window while the engine runs, and shows the static wallpaper again if it exits. Scene and web support in the engine is partial. Never started by theme content; world files never install these folders. Muted by default; `options.wallpaperAudio: true` plays sound. `ELTO_WE_FPS` (default 30), `ELTO_WE_ASSETS` sets the assets path. Pauses (stops the engine) on battery.

### Audio (L0)

Videos are muted by default. Set `options.wallpaperAudio` to `true` in `~/.config/elto/theme.json` to hear the video's own track and, if a file with the same name and `.mp3` exists next to it (for example `Rain.mp4` and `Rain.mp3`), that mp3 looping alongside. A Wallpaper Engine video folder with an mp3 inside gets it installed as `<folder>.mp3`. The same option unmutes the optional engine for scene/web wallpapers. Audio pauses on battery with the video.
