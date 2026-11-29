// Pill text in the bar's text color, Theme sans, 12.5 px semibold.
import QtQuick

Text {
    property bool onActive: false
    color: onActive ? Theme.surface : Theme.barPillText
    font.family: Theme.sans
    font.pixelSize: 13
    font.weight: Font.DemiBold
    anchors.verticalCenter: parent ? parent.verticalCenter : undefined
}
