import QtQuick
import calamares.slideshow

Presentation {
    id: presentation
    function nextSlide() { presentation.goToNextSlide() }
    Timer { interval: 7000; running: true; repeat: true; onTriggered: nextSlide() }

    component Card: Slide {
        property string title: ""
        property string body: ""
        property bool showLogo: false
        Rectangle {
            anchors.fill: parent
            gradient: Gradient {
                GradientStop { position: 0.0; color: "#f6f1e4" }
                GradientStop { position: 1.0; color: "#e4eddc" }
            }
        }
        Rectangle { anchors.bottom: parent.bottom; width: parent.width; height: 6; color: "#4c7860" }
        Image {
            visible: showLogo
            source: "logo.png"
            height: 120
            fillMode: Image.PreserveAspectFit
            anchors.horizontalCenter: parent.horizontalCenter
            y: 36
        }
        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            y: showLogo ? 176 : 96
            width: parent.width - 100
            horizontalAlignment: Text.AlignHCenter
            wrapMode: Text.WordWrap
            color: "#283a32"
            font.family: "Noto Serif"
            font.pixelSize: 28
            text: title
        }
        Rectangle { anchors.horizontalCenter: parent.horizontalCenter; y: showLogo ? 226 : 146; width: 48; height: 2; color: "#a05040" }
        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            y: showLogo ? 246 : 166
            width: parent.width - 120
            horizontalAlignment: Text.AlignHCenter
            wrapMode: Text.WordWrap
            lineHeight: 1.25
            color: "#4c7860"
            font.pixelSize: 16
            text: body
        }
    }

    Card { showLogo: true; title: "Installing ElTo"; body: "ElTo is a desktop shaped like a small world: calm paper, soft color and a shell built around a few quiet ideas." }
    Card { title: "Make it yours"; body: "Wallpapers, themes, dock and motion live in the Worlds store, one click away in the dock." }
    Card { title: "Your files, in plain folders"; body: "Trail, the ElTo file manager, keeps your files in plain folders you can sort, group and search." }
}
