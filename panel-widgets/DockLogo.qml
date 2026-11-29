// The ElTo launcher mark: the original snail, drawn from the repo's own logo file
// (elto-core/identity/elto-logo.png, transparent, 360x272). No tile and no tint: that file is the
// artwork, and recolouring the launcher mark per world is not a mechanism the shell has.
import Quickshell
import QtQuick

Item {
    id: root
    property var dock: null
    property int size: 20
    // the logo is wider than it is tall
    implicitWidth: Math.round(size * 1.32)
    implicitHeight: size

    Image {
        anchors.centerIn: parent
        source: "file://" + Quickshell.shellPath("../elto-core/identity/elto-logo.png")
        sourceSize.width: root.implicitWidth * 2
        sourceSize.height: root.size * 2
        width: root.implicitWidth
        height: root.size
        fillMode: Image.PreserveAspectFit
        smooth: true
    }
    MouseArea {
        anchors.fill: parent
        cursorShape: Qt.PointingHandCursor
        onClicked: if (root.dock && root.dock.drawer) root.dock.drawer.toggle()
    }
}
