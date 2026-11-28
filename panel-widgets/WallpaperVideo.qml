// Looping, muted video wallpaper. Loaded only for video files; pauses when `paused` is true.
import QtQuick
import QtMultimedia

Item {
    id: root
    property string path: ""
    property bool paused: false
    visible: player.playbackState !== MediaPlayer.StoppedState && video.hasVideo !== false
    MediaPlayer {
        id: player
        source: root.path
        loops: MediaPlayer.Infinite
        videoOutput: video
        audioOutput: null
        Component.onCompleted: if (!root.paused) play()
    }
    VideoOutput {
        id: video
        anchors.fill: parent
        fillMode: VideoOutput.PreserveAspectCrop
    }
    onPausedChanged: paused ? player.pause() : player.play()
}
