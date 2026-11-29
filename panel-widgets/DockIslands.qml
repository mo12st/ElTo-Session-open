// Taskbar style 2, "Floating Islands": the same contents as the ribbon, split into three rounded panels
// floating along the top edge, the way the second concept draws it. Left island: the ElTo snail and the
// workspace dots. Middle island: one button per open window, then the clock. Right island: the readouts.
// Draws the model in Dock.qml and nothing else; CONCEPT until VM-verified.
import Quickshell
import Quickshell.Wayland
import Quickshell.Widgets
import QtQuick

PanelWindow {
    id: win
    required property var dock
    readonly property var dk: Theme.dockT
    // no single bar here: the mask is the three islands, and nothing reads a bar alias
    readonly property string style: "floating-islands"
    readonly property int islandHeight: 32
    readonly property int gap: 10
    readonly property int margin: 8
    // with the notch always shown the middle island leaves the centre and sits against the right island
    readonly property int band: Theme.notchBand

    WlrLayershell.layer: WlrLayer.Top
    WlrLayershell.namespace: "elto-dock"
    exclusionMode: ExclusionMode.Ignore
    anchors { left: true; right: true; top: true }
    implicitHeight: win.islandHeight + win.margin * 2
    color: "transparent"
    mask: Region { regions: [ Region { item: leftIsland }, Region { item: midIsland }, Region { item: rightIsland } ] }
    visible: win.dock.style === win.style

    component Island: Rectangle {
        height: win.islandHeight
        radius: height / 2
        color: Theme.surface
        border.width: 1
        border.color: Theme.divider
        y: win.margin
    }

    Island {
        id: leftIsland
        x: win.margin
        width: leftRow.implicitWidth + 20
        Row {
            id: leftRow
            anchors.centerIn: parent
            spacing: 8
            DockLogo { dock: win.dock; size: 18; anchors.verticalCenter: parent.verticalCenter }
            DockDots { dock: win.dock; anchors.verticalCenter: parent.verticalCenter }
        }
    }

    Island {
        id: midIsland
        x: win.band > 0 ? rightIsland.x - width - 4 : (win.width - width) / 2
        width: midRow.implicitWidth + 22
        Row {
            id: midRow
            anchors.centerIn: parent
            spacing: 8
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
            Clock {
                textColor: Theme.text
                pixelSize: 11
                format: "HH:mm"
                anchors.verticalCenter: parent.verticalCenter
            }
        }
    }

    Island {
        id: rightIsland
        anchors.right: parent.right
        anchors.rightMargin: win.margin
        width: sys.implicitWidth + 20
        DockSystemArea {
            id: sys
            textSize: 11
            trayStyle: "compact"
            clockStyle: "none"
            clockPosition: "end"
            anchors.centerIn: parent
        }
    }
}
