// Looping, muted video wallpaper. Loaded only for video files; pauses when `paused` is true.
import QtQuick
import QtMultimedia

Item {
    id: root
    property string path: ""
    property bool paused: false
    property bool audio: false          // options.wallpaperAudio; default muted
    property string audioPath: ""       // optional sibling <name>.mp3 played alongside the video
    // Shown only while the file actually decodes; on a decode error the static wallpaper underneath stays.
    visible: player.error === MediaPlayer.NoError
          && (player.mediaStatus === MediaPlayer.LoadedMedia || player.mediaStatus === MediaPlayer.BufferedMedia
              || player.mediaStatus === MediaPlayer.BufferingMedia || player.mediaStatus === MediaPlayer.StalledMedia)
    MediaPlayer {
        id: player
        source: root.path
        loops: MediaPlayer.Infinite
        videoOutput: video
        audioOutput: AudioOutput { muted: !root.audio }
        onErrorOccurred: function(error, errorString) { console.log("ELTOWALL video error: " + errorString + " source=" + root.path) }
        // path arrives after creation (Loader.onLoaded), so start playback when the file has loaded, not on completion
        onMediaStatusChanged: if (mediaStatus === MediaPlayer.LoadedMedia && !root.paused) play()
    }
    MediaPlayer {
        id: extra
        source: root.audio ? root.audioPath : ""   // not even loaded while muted
        loops: MediaPlayer.Infinite
        audioOutput: AudioOutput { muted: !root.audio }
        onErrorOccurred: function(error, errorString) { console.log("ELTOWALL audio file not played: " + errorString) }
        onMediaStatusChanged: if (mediaStatus === MediaPlayer.LoadedMedia && !root.paused) play()
    }
    VideoOutput {
        id: video
        anchors.fill: parent
        fillMode: VideoOutput.PreserveAspectCrop
    }
    onPausedChanged: {
        if (paused) { player.pause(); extra.pause() } else { player.play(); if (extra.mediaStatus === MediaPlayer.LoadedMedia) extra.play() }
    }
}
