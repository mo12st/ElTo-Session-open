// Slider row of the quick-settings drawer: round icon button (click = mute) and a track that follows Theme tokens.
import QtQuick

Item {
    id: root
    property string icon: ""
    property string iconDir: "lucide"
    property real value: 0
    property bool usable: true
    property bool soon: false
    signal moved(real v)
    signal iconClicked()
    height: 30
    opacity: soon ? 0.45 : 1

    Rectangle {
        id: btn
        width: 30; height: 30; radius: 15
        color: Qt.rgba(Theme.surfaceAlt.r, Theme.surfaceAlt.g, Theme.surfaceAlt.b, 0.55)
        LIcon { anchors.centerIn: parent; dir: root.iconDir; name: root.icon; size: 16; tint: Theme.barPillText }
        MouseArea { anchors.fill: parent; enabled: !root.soon; onClicked: root.iconClicked() }
    }
    Item {
        id: track
        x: 40; width: parent.width - 40; height: parent.height
        Rectangle { y: (height - 8) / 2; width: parent.width; height: 8; radius: 4; color: Theme.surfaceAlt }
        Rectangle { y: (parent.height - 8) / 2; width: parent.width * Math.max(0, Math.min(1, root.value)); height: 8; radius: 4; color: Theme.barPillText }
        Rectangle {
            x: parent.width * Math.max(0, Math.min(1, root.value)) - width / 2
            y: (parent.height - height) / 2
            width: 14; height: 14; radius: 7
            color: root.usable ? Theme.text : Theme.disabled
        }
        MouseArea {
            anchors.fill: parent
            enabled: root.usable && !root.soon
            onPressed: m => root.moved(Math.max(0, Math.min(1, m.x / width)))
            onPositionChanged: m => { if (pressed) root.moved(Math.max(0, Math.min(1, m.x / width))) }
        }
    }
}
