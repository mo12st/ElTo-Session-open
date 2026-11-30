// One tile of the quick-settings drawer. `soon` tiles are dimmed and do nothing: they are never drawn as working.
import QtQuick

Rectangle {
    id: root
    property string icon: ""
    property string iconDir: "bar"
    property string title: ""
    property string sub: ""
    property bool active: false
    property bool soon: false
    property bool small: false
    signal clicked()

    height: 50
    radius: 12
    opacity: soon ? 0.45 : 1
    color: active ? Theme.barPillText
         : (hover.hovered && !soon) ? Theme.surfaceAlt
         : Qt.rgba(Theme.surfaceAlt.r, Theme.surfaceAlt.g, Theme.surfaceAlt.b, 0.55)
    Behavior on color { ColorAnimation { duration: Theme.ms(120) } }

    Rectangle {
        id: disc
        x: 10
        anchors.verticalCenter: parent.verticalCenter
        width: 30; height: 30; radius: 15
        color: root.active ? Qt.rgba(0, 0, 0, 0.12) : Qt.rgba(Theme.barPillText.r, Theme.barPillText.g, Theme.barPillText.b, 0.12)
        visible: !root.small
        LIcon { anchors.centerIn: parent; dir: root.iconDir; name: root.icon; size: 16; tint: root.active ? Theme.surface : Theme.barPillText }
    }
    LIcon {
        visible: root.small
        anchors.centerIn: parent
        dir: root.iconDir; name: root.icon; size: 20
        tint: root.active ? Theme.surface : Theme.barPillText
    }
    Column {
        visible: !root.small
        x: 48
        width: parent.width - 56
        anchors.verticalCenter: parent.verticalCenter
        Text {
            width: parent.width; elide: Text.ElideRight
            text: root.title
            color: root.active ? Theme.surface : Theme.text
            font.family: Theme.sans; font.pixelSize: 13; font.weight: Font.DemiBold
        }
        Text {
            width: parent.width; elide: Text.ElideRight
            text: root.soon ? Lang.t("drawer.soon", "soon") : root.sub
            visible: text !== ""
            color: root.active ? Theme.surface : Theme.textMuted
            font.family: Theme.sans; font.pixelSize: 11
        }
    }
    HoverHandler { id: hover }
    MouseArea { anchors.fill: parent; enabled: !root.soon; onClicked: root.clicked() }
}
