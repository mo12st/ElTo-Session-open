// One picker cell: a still thumbnail (sourceSize bounded, async), ring for the current one, hover ring, badge for animated/video.
import QtQuick
import Quickshell

Item {
    id: root
    property string name: ""
    property string dir: ""
    property bool current: false
    property bool focusRing: false
    property bool animated: false
    signal picked()
    signal hovered()
    width: 206; height: 100

    Rectangle {
        anchors.fill: parent; radius: 12; color: Theme.surfaceAlt; clip: true
        Image {
            anchors.fill: parent
            // animated and video files are not decoded here (no videos in the grid, battery): a plain tile stands in
            source: root.animated ? "" : "file://" + root.dir + "/" + root.name
            fillMode: Image.PreserveAspectCrop
            sourceSize.width: 440; sourceSize.height: 212
            asynchronous: true
            cache: false
        }
        Text { visible: root.animated; anchors.centerIn: parent; text: root.name; color: Theme.textMuted; font.family: Theme.sans; font.pixelSize: 11; width: parent.width - 20; elide: Text.ElideMiddle; horizontalAlignment: Text.AlignHCenter }
    }
    Rectangle {
        anchors.fill: parent; radius: 12; color: "transparent"
        border.width: root.current ? 2.5 : (ma.containsMouse || root.focusRing) ? 2 : 1
        border.color: root.current ? "#67d3ff" : (ma.containsMouse || root.focusRing) ? Qt.rgba(0.40, 0.83, 1, 0.5) : Qt.rgba(1, 1, 1, 0.08)
    }
    Rectangle {
        visible: root.current
        x: parent.width - 28; y: 6; width: 22; height: 22; radius: 11; color: "#67d3ff"
        Text { anchors.centerIn: parent; text: "✓"; color: Theme.surface; font.pixelSize: 13; font.bold: true }
    }
    Rectangle {
        visible: root.animated
        x: 6; y: 6; width: 52; height: 18; radius: 9; color: Qt.rgba(0, 0, 0, 0.55)
        Text { anchors.centerIn: parent; text: "animated"; color: "#ffffff"; font.family: Theme.sans; font.pixelSize: 10 }
    }
    MouseArea {
        id: ma; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
        onClicked: root.picked()
        onEntered: root.hovered()
    }
}
