// Quiet Precision tooltip for the taskbar tiles: 12px text on Surface, 1px Border, radius 6, shown after a short hover,
// above the tile. The window title lives only here, never on the bar, so the bar width never changes.
import Quickshell
import QtQuick

Item {
    id: tip
    required property Item target
    property string text: ""
    property bool shown: false
    visible: false
    Timer { id: delay; interval: 500; onTriggered: pop.visible = tip.shown && tip.text !== "" }
    onShownChanged: { if (shown) delay.restart(); else { delay.stop(); pop.visible = false } }
    PopupWindow {
        id: pop
        visible: false
        anchor.item: tip.target
        anchor.rect.x: (tip.target.width - width) / 2
        anchor.rect.y: -height - 6
        implicitWidth: label.implicitWidth + 20
        implicitHeight: 28
        color: "transparent"
        Rectangle {
            anchors.fill: parent
            radius: Theme.qpRadii.r6 || 6
            color: Theme.qpSurface
            border.width: 1
            border.color: Theme.qpBorder
            Text {
                id: label
                anchors.centerIn: parent
                text: tip.text
                font.pixelSize: 12
                font.family: "IBM Plex Sans"
                color: Theme.qpText
            }
        }
    }
}
