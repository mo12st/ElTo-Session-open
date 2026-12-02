import QtQuick
import calamares.slideshow

Presentation {
    id: presentation
    function nextSlide() { presentation.goToNextSlide() }
    Rectangle { x: -2000; y: -2000; width: 6000; height: 6000; color: "#f6f1e4"; z: -1 }
    Timer { interval: 7000; running: true; repeat: true; onTriggered: nextSlide() }

    component Card: Slide {
        property string title: ""
        property string body: ""
        property string arTitle: ""
        property string arBody: ""
        Rectangle {
            anchors.fill: parent
            gradient: Gradient {
                GradientStop { position: 0.0; color: "#f6f1e4" }
                GradientStop { position: 1.0; color: "#e4eddc" }
            }
        }
        Rectangle { anchors.bottom: parent.bottom; width: parent.width; height: 6; color: "#4c7860" }
        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            y: 96
            width: parent.width - 100
            horizontalAlignment: Text.AlignHCenter
            wrapMode: Text.WordWrap
            color: "#283a32"
            font.family: "Noto Serif"
            font.pixelSize: 28
            text: title
        }
        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            y: 140
            width: parent.width - 100
            horizontalAlignment: Text.AlignHCenter
            wrapMode: Text.WordWrap
            color: "#283a32"
            font.pixelSize: 22
            text: arTitle
        }
        Rectangle { anchors.horizontalCenter: parent.horizontalCenter; y: 182; width: 48; height: 2; color: "#a05040" }
        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            y: 200
            width: parent.width - 120
            horizontalAlignment: Text.AlignHCenter
            wrapMode: Text.WordWrap
            lineHeight: 1.25
            color: "#4c7860"
            font.pixelSize: 16
            text: body
        }
        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            y: 280
            width: parent.width - 120
            horizontalAlignment: Text.AlignHCenter
            wrapMode: Text.WordWrap
            lineHeight: 1.3
            color: "#4c7860"
            font.pixelSize: 16
            text: arBody
        }
    }

    Card { title: "Installing ElTo"; arTitle: "تسطيب ElTo"; body: "ElTo is a desktop shaped like a small world: calm paper, soft color and a shell built around a few quiet ideas."; arBody: "ديسكتوب ElTo معمول زي عالم صغير: ورق هادي، ألوان مريحة، وشِل مبني على أفكار بسيطة وهادية." }
    Card { title: "Make it yours"; arTitle: "خليه على ذوقك"; body: "Wallpapers, themes, dock and motion live in the Worlds store, one click away in the dock."; arBody: "الخلفيات والثيمات والدوك والحركة موجودين في متجر Worlds، على بُعد كليكة واحدة في الدوك." }
    Card { title: "Your files, in plain folders"; arTitle: "ملفاتك، في مجلدات عادية"; body: "Trail, the ElTo file manager, keeps your files in plain folders you can sort, group and search."; arBody: "Trail، مدير ملفات ElTo، بيخلّي ملفاتك في مجلدات عادية تقدر ترتّبها وتجمّعها وتدوّر فيها." }
}
