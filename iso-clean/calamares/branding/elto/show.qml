import QtQuick
import calamares.slideshow

Presentation {
    id: presentation
    function nextSlide() { presentation.goToNextSlide() }
    Timer { interval: 6000; running: true; repeat: true; onTriggered: nextSlide() }
    Slide {
        Rectangle { anchors.fill: parent; color: "#f4f0e5" }
        Image { source: "logo.png"; height: 140; fillMode: Image.PreserveAspectFit; anchors.horizontalCenter: parent.horizontalCenter; y: 40 }
        Text { anchors.horizontalCenter: parent.horizontalCenter; y: 220; color: "#2b4533"; font.pixelSize: 22; text: "Installing ElTo" }
        Text { anchors.horizontalCenter: parent.horizontalCenter; y: 260; width: parent.width - 80; horizontalAlignment: Text.AlignHCenter; wrapMode: Text.WordWrap; color: "#3e6b4f"; font.pixelSize: 15
               text: "ElTo is a desktop shaped like a small world: calm paper, soft color and a shell built around a few quiet ideas." }
    }
    Slide {
        Rectangle { anchors.fill: parent; color: "#f4f0e5" }
        Text { anchors.centerIn: parent; width: parent.width - 80; horizontalAlignment: Text.AlignHCenter; wrapMode: Text.WordWrap; color: "#2b4533"; font.pixelSize: 20
               text: "Make it yours: wallpapers, themes, dock and motion live in the Worlds store, one click away in the dock." }
    }
    Slide {
        Rectangle { anchors.fill: parent; color: "#f4f0e5" }
        Text { anchors.centerIn: parent; width: parent.width - 80; horizontalAlignment: Text.AlignHCenter; wrapMode: Text.WordWrap; color: "#2b4533"; font.pixelSize: 20
               text: "Trail, the ElTo file manager, keeps your files in plain folders you can sort, group and search." }
    }
}
