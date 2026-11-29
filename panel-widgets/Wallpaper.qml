// Desktop wallpaper: one background-layer window per screen. The file name comes from Theme (options.wallpaper).
// ~/.config/elto/wallpapers/<name> wins when it exists, otherwise the shipped wallpapers/<name> shows.
// ELTO_WALLPAPER (full path) still overrides, for testing.
// Animated: a .gif/.webp plays through AnimatedImage, a .mp4/.webm/.mkv/.mov through WallpaperVideo.qml
// (QtMultimedia, loaded on demand). The static images stay underneath as the fallback. Both pause on battery and while a window is fullscreen.
// Engine (optional, partial): a wallpaper name with no file extension is a Wallpaper Engine scene/web project
// folder. It is handed to elto-worlds/elto-wallpaper-engine, which runs the user-installed linux-wallpaperengine
// on this output. Layer order: both draw on the Background layer and Wayland leaves same-layer order undefined,
// so this window hides itself while the engine runs and shows again if it exits (not installed, error, battery).
import Quickshell
import Quickshell.Wayland
import Quickshell.Services.UPower
import Quickshell.Io
import QtQuick

Variants {
    model: Quickshell.screens
    PanelWindow {
        id: win
        required property var modelData
        screen: modelData
        WlrLayershell.layer: WlrLayer.Background
        exclusionMode: ExclusionMode.Ignore
        anchors { left: true; right: true; top: true; bottom: true }
        color: Theme.surface
        readonly property string userPath: Quickshell.env("ELTO_WALLPAPER") ? Quickshell.env("ELTO_WALLPAPER")
            : Quickshell.env("HOME") + "/.config/elto/wallpapers/" + Theme.wallpaper
        // APNG is not listed: Arch qt6-imageformats has no APNG plugin, so an .apng would only show its first frame.
        readonly property bool isAnim: /\.(gif|webp)$/i.test(userPath)
        readonly property bool isVideo: /\.(mp4|webm|mkv|mov)$/i.test(userPath)
        // Pause on battery, and while any window is fullscreen (fullscreen only, not maximized).
        WindowList { id: wlw }
        readonly property bool paused: UPower.onBattery || wlw.fullscreenActive
        onPausedChanged: console.log("ELTOWALL paused=" + paused + " (onBattery=" + UPower.onBattery + " fullscreen=" + wlw.fullscreenActive + ")")
        Component.onCompleted: console.log("ELTOWALL start onBattery=" + UPower.onBattery + " file=" + userPath)
        readonly property bool isEngine: !Quickshell.env("ELTO_WALLPAPER") && Theme.wallpaper !== ""
            && !/\.[A-Za-z0-9]+$/.test(Theme.wallpaper) && !/[\/]/.test(Theme.wallpaper)
        visible: !(isEngine && engine.running)
        Process {
            id: engine
            running: isEngine && !paused
            command: ["sh", Quickshell.shellPath("../elto-worlds/elto-wallpaper-engine"), "run", Theme.wallpaper, modelData.name].concat(Theme.wallpaperAudio ? ["audio"] : [])
            stderr: SplitParser { onRead: data => console.log("ELTOWALL engine: " + data) }
            onExited: code => console.log("ELTOWALL engine exited " + code + ", static wallpaper shown")
        }
        Image {
            anchors.fill: parent
            source: Quickshell.env("ELTO_WALLPAPER") ? "file://" + Quickshell.env("ELTO_WALLPAPER")
                  : "file://" + Quickshell.shellPath("../wallpapers/" + Theme.wallpaper)
            fillMode: Image.PreserveAspectCrop
            sourceSize.width: 1920
            sourceSize.height: 1200
            asynchronous: true
        }
        Image {
            anchors.fill: parent
            visible: status === Image.Ready
            source: (Quickshell.env("ELTO_WALLPAPER") || isAnim || isVideo) ? "" : "file://" + Quickshell.env("HOME") + "/.config/elto/wallpapers/" + Theme.wallpaper   // animated/video files are not decoded as still images (no "Unsupported image format" spam)
            fillMode: Image.PreserveAspectCrop
            sourceSize.width: 1920
            sourceSize.height: 1200
            asynchronous: true
        }
        AnimatedImage {
            anchors.fill: parent
            visible: status === Image.Ready
            source: isAnim ? "file://" + userPath : ""
            fillMode: Image.PreserveAspectCrop
            sourceSize.width: 1920
            sourceSize.height: 1200
            asynchronous: true
            playing: !win.paused   // win.: AnimatedImage has its own 'paused', which would shadow ours
        }
        // QtMultimedia lives only in WallpaperVideo.qml, so its absence leaves the static image, never breaks the shell.
        Loader {
            anchors.fill: parent
            active: isVideo
            source: Qt.resolvedUrl("WallpaperVideo.qml")
            onStatusChanged: if (status === Loader.Error) console.log("ELTOWALL QtMultimedia unavailable, video wallpaper off")
            onLoaded: { item.path = "file://" + userPath; item.paused = Qt.binding(function() { return win.paused })
                item.audio = Qt.binding(function() { return Theme.wallpaperAudio })
                item.audioPath = "file://" + userPath.replace(/\.[^.\/]+$/, ".mp3") }
        }
    }
}
