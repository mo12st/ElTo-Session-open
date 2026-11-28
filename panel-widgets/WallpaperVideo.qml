// Looping, muted video wallpaper. Loaded only for video files; pauses when `paused` is true.
import QtQuick
import QtMultimedia

Item {
    id: root
    property string path: ""
    property bool paused: false
    // Shown only while the file actually decodes; on a decode error the static wallpaper underneath stays.
    visible: player.error === MediaPlayer.NoError
          && (player.mediaStatus === MediaPlayer.LoadedMedia || player.mediaStatus === MediaPlayer.BufferedMedia
              || player.mediaStatus === MediaPlayer.BufferingMedia || player.mediaStatus === MediaPlayer.StalledMedia)
    MediaPlayer {
        id: player
        source: root.path
        loops: MediaPlayer.Infinite
        videoOutput: video
        audioOutput: null
        onErrorOccurred: function(error, errorString) { console.log("ELTOWALL video error: " + errorString + " source=" + root.path) }
        // path arrives after creation (Loader.onLoaded), so start playback when the file has loaded, not on completion
        onMediaStatusChanged: if (mediaStatus === MediaPlayer.LoadedMedia && !root.paused) play()
    }
    VideoOutput {
        id: video
        anchors.fill: parent
        fillMode: VideoOutput.PreserveAspectCrop
    }
    onPausedChanged: paused ? player.pause() : player.play()
}
