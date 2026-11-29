// The workspace dots every one of the four taskbar styles shows: one dot per virtual desktop, the one
// in use filled. It only draws; DockSpaces.qml owns the KWin data and the switching.
import QtQuick

Row {
    id: root
    property var dock: null
    property int dotSize: 5
    spacing: 4

    readonly property var spaces: root.dock ? root.dock.spaces : null
    readonly property int count: spaces ? spaces.count : 0
    readonly property int index: spaces ? spaces.currentIndex : -1

    visible: root.count > 1
    height: root.dotSize

    Repeater {
        model: root.count
        Rectangle {
            required property int index
            width: root.dotSize
            height: root.dotSize
            radius: root.dotSize / 2
            anchors.verticalCenter: parent.verticalCenter
            color: index === root.index ? Theme.accent : Theme.divider
            MouseArea {
                anchors.fill: parent
                anchors.margins: -3
                cursorShape: Qt.PointingHandCursor
                onClicked: if (root.spaces) root.spaces.switchTo(index)
            }
        }
    }
}
