// The ElTo launcher mark: the user's snail, tinted with the theme's own colour.
// The artwork is assets/elto-logo-mint.png (the transparent PNG he sent, cropped to the shape). Only its
// shape is used: MultiEffect colorizes it with Theme.text, the same token every other icon in the shell is
// tinted with, so the mark follows the theme instead of carrying a colour of its own. No tile behind it.
import QtQuick
import QtQuick.Effects
import Quickshell

Item {
    id: root
    property var dock: null
    property int size: 20

    // the mark is wider than it is tall, 624x446 in the file
    readonly property real markAspect: 1.399
    implicitWidth: Math.round(size * markAspect)
    implicitHeight: size

    Image {
        id: mark
        anchors.fill: parent
        source: "file://" + Quickshell.shellPath("assets/elto-logo-mint.png")
        sourceSize.width: root.implicitWidth * 2
        sourceSize.height: root.size * 2
        fillMode: Image.PreserveAspectFit
        smooth: true
        visible: false
        layer.enabled: true
    }

    MultiEffect {
        anchors.fill: mark
        source: mark
        colorization: 1.0
        colorizationColor: Theme.text
    }

    MouseArea {
        anchors.fill: parent
        cursorShape: Qt.PointingHandCursor
        onClicked: if (root.dock && root.dock.drawer) root.dock.drawer.toggle()
    }
}
