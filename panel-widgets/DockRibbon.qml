// Taskbar style 1, "Paper Ribbon": a thin full-width strip along the top edge, the way the first concept
// draws it. Left: the ElTo snail (launcher), one button per open window, then the workspace dots. Right:
// the readouts and the clock. Flat paper surface, one hairline under it, no radius and no floating margin.
// Draws the model in Dock.qml and nothing else; CONCEPT until VM-verified.
import Quickshell
import Quickshell.Wayland
import Quickshell.Widgets
import QtQuick

PanelWindow {
    id: win
    required property var dock
    readonly property var dk: Theme.dockT
    readonly property alias bar: bar
    readonly property string style: "paper-ribbon"
    readonly property int ribbonHeight: 30

    WlrLayershell.layer: WlrLayer.Top
    WlrLayershell.namespace: "elto-dock"
    exclusionMode: ExclusionMode.Ignore
    anchors { left: true; right: true; top: true }
    implicitHeight: win.ribbonHeight
    color: "transparent"
    // with the notch always shown the ribbon is two paper segments around the notch band; never draws under it
    readonly property int band: Theme.notchBand
    mask: Region { item: paperL; regions: [ Region { item: paperR } ] }
    visible: win.dock.style === win.style

    Item {
        id: bar
        width: parent.width
        height: win.ribbonHeight

        Rectangle {
            id: paperL
            x: 0
            width: win.band > 0 ? (bar.width - win.band) / 2 : bar.width
            height: win.ribbonHeight
            color: Theme.surface
            Rectangle {
                anchors { left: parent.left; right: parent.right; bottom: parent.bottom }
                height: 1
                color: Theme.divider
            }
        }
        Rectangle {
            id: paperR
            x: (bar.width + win.band) / 2
            width: win.band > 0 ? (bar.width - win.band) / 2 : 0
            height: win.ribbonHeight
            color: Theme.surface
            visible: win.band > 0
            Rectangle {
                anchors { left: parent.left; right: parent.right; bottom: parent.bottom }
                height: 1
                color: Theme.divider
            }
        }

        Item {
            id: leftClip
            width: paperL.width
            height: parent.height
            clip: true
        Row {
            id: leftRow
            x: 10
            spacing: 10
            anchors.verticalCenter: parent.verticalCenter

            DockLogo { dock: win.dock; size: 18; anchors.verticalCenter: parent.verticalCenter }

            Repeater {
                model: win.dock.wl ? win.dock.wl.model : null
                Rectangle {
                    id: chip
                    required property string uuid
                    required property string title
                    required property string appid
                    required property bool isActive
                    width: chipLabel.implicitWidth + 18
                    height: 20
                    radius: 10
                    anchors.verticalCenter: parent.verticalCenter
                    color: isActive ? Theme.selection : (chipHit.containsMouse ? Theme.surfaceAlt : "transparent")
                    Behavior on color { ColorAnimation { duration: Theme.ms(140) } }
                    Text {
                        id: chipLabel
                        anchors.centerIn: parent
                        text: chip.title !== "" ? chip.title : chip.appid
                        color: Theme.text
                        font.family: Theme.sans
                        font.pixelSize: 11
                        renderType: Text.NativeRendering
                    }
                    MouseArea {
                        id: chipHit
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: win.dock.wl.activate(chip.uuid)
                    }
                }
            }

            DockDots { dock: win.dock; anchors.verticalCenter: parent.verticalCenter }
        }
        }

        DockSystemArea {
            id: sys
            textSize: 11
            trayStyle: "compact"
            clockStyle: "text"
            clockPosition: "end"
            anchors { right: parent.right; rightMargin: 12; verticalCenter: parent.verticalCenter }
        }
    }
}
