// Quiet Precision panel button: flat, radius 6, hover Surface hover (90 ms), pressed Surface secondary (70 ms), active Surface secondary.
// Keyboard focus ring is the Focus color, 2 px (set when the item gets activeFocus).
import QtQuick

Item {
    id: root
    default property alias content: row.data
    property bool active: false
    property int pad: 6
    property int minW: 0
    signal clicked()
    signal wheeled(int dy)

    implicitHeight: 28
    implicitWidth: Math.max(minW, row.implicitWidth + pad * 2)
    Rectangle {
        anchors.fill: parent
        radius: Theme.qpRadii.r6 || 6
        color: press.pressed ? Theme.qpSurface2 : (hover.hovered || root.active) ? (root.active ? Theme.qpSurface2 : Theme.qpHover) : "transparent"
        border.width: root.activeFocus ? 2 : 0
        border.color: Theme.qpFocus
        Behavior on color { ColorAnimation { duration: press.pressed ? Theme.ms(70) : Theme.ms(90) } }
    }
    Row { id: row; anchors.centerIn: parent; spacing: 4 }
    HoverHandler { id: hover }
    TapHandler { id: press; onTapped: root.clicked() }
    WheelHandler { onWheel: event => root.wheeled(event.angleDelta.y) }
    activeFocusOnTab: true
    Keys.onReturnPressed: root.clicked()
    Keys.onSpacePressed: root.clicked()
}
