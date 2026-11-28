// Desktop wallpaper: one background-layer window per screen. The file name comes from Theme (options.wallpaper).
// ~/.config/elto/wallpapers/<name> wins when it exists, otherwise the shipped wallpapers/<name> shows.
// ELTO_WALLPAPER (full path) still overrides, for testing.
// Animated: a .gif/.apng/.webp plays through AnimatedImage, a .mp4/.webm/.mkv/.mov through WallpaperVideo.qml
// (QtMultimedia, loaded on demand). The static images stay underneath as the fallback. Both pause on battery.
import Quickshell
import Quickshell.Wayland
import Quickshell.Services.UPower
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
        readonly property bool isAnim: /\.(gif|apng|webp)$/i.test(userPath)
        readonly property bool isVideo: /\.(mp4|webm|mkv|mov)$/i.test(userPath)
        readonly property bool paused: UPower.onBattery
        onPausedChanged: console.log("ELTOWALL paused=" + paused + " (onBattery)")
        Component.onCompleted: console.log("ELTOWALL start onBattery=" + UPower.onBattery + " file=" + userPath)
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
            source: Quickshell.env("ELTO_WALLPAPER") ? "" : "file://" + Quickshell.env("HOME") + "/.config/elto/wallpapers/" + Theme.wallpaper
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
            onLoaded: { item.path = "file://" + userPath; item.paused = Qt.binding(function() { return win.paused }) }
        }
    }
}
