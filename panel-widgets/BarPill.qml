// One outlined pill of the top bar. Colors and height come from Theme (bar tokens), nothing is hard-coded.
import QtQuick

Item {
    id: root
    default property alias content: row.data
    property bool active: false
    property bool clickable: false
    property int pad: 10
    signal clicked()
    signal wheeled(int dy)

    implicitHeight: Theme.barPillHeight
    implicitWidth: row.implicitWidth + pad * 2
    scale: press.pressed ? 0.96 : 1
    Behavior on scale { NumberAnimation { duration: Theme.ms(80) } }

    Rectangle {
        anchors.fill: parent
        radius: height / 2
        border.width: 1.5
        border.color: Theme.barPillBorder
        color: root.active ? Theme.barPillText
             : (hover.hovered && root.clickable) ? Qt.rgba(Theme.surfaceAlt.r, Theme.surfaceAlt.g, Theme.surfaceAlt.b, Theme.barPillFill)
             : Qt.rgba(Theme.surface.r, Theme.surface.g, Theme.surface.b, Theme.barPillFill)
        Behavior on color { ColorAnimation { duration: Theme.ms(120) } }
    }
    Row {
        id: row
        anchors.centerIn: parent
        spacing: 6
    }
    HoverHandler { id: hover }
    MouseArea {
        id: press
        anchors.fill: parent
        enabled: root.clickable
        onClicked: root.clicked()
        onWheel: wheel => root.wheeled(wheel.angleDelta.y)
    }
}
