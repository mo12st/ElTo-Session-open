// Taskbar style 3, "Bottom Dock-Bar": one floating rounded bar centred on the bottom edge, the way the
// third concept draws it. The ElTo snail tile first, then one icon tile per pinned app and per open
// window, a divider, then the clock and the readouts. The window in use is marked by a bar under its
// tile. Draws the model in Dock.qml and nothing else; CONCEPT until VM-verified.
import Quickshell
import Quickshell.Wayland
import Quickshell.Widgets
import QtQuick

PanelWindow {
    id: win
    required property var dock
    readonly property var dk: Theme.dockT
    readonly property alias bar: bar
    readonly property string style: "bottom-dock"
    readonly property int dockHeight: 50
    readonly property int tileSize: 34

    WlrLayershell.layer: WlrLayer.Top
    WlrLayershell.namespace: "elto-dock"
    exclusionMode: ExclusionMode.Ignore
    anchors { left: true; right: true; bottom: true }
    implicitHeight: win.dockHeight + 24
    color: "transparent"
    mask: Region { item: bar }
    visible: win.dock.style === win.style

    Rectangle {
        id: bar
        width: contentRow.implicitWidth + 28
        height: win.dockHeight
        x: (parent.width - width) / 2
        y: parent.height - height - 12
        radius: height / 2
        color: Theme.surface
        border.width: 1
        border.color: Theme.divider

        Row {
            id: contentRow
            anchors.centerIn: parent
            spacing: 6

            // launcher: the ElTo snail on its own tile. The mint mark needs the dark tile on a light bar,
            // so the tile is the dark one and hover is a ring instead of a fill.
            Rectangle {
                width: win.tileSize; height: win.tileSize
                radius: win.tileSize / 2
                color: logo.needsTile ? logo.tileColor : (logoHit.containsMouse ? Theme.selection : "transparent")
                border.width: logo.needsTile && logoHit.containsMouse ? 2 : 0
                border.color: Theme.accent
                anchors.verticalCenter: parent.verticalCenter
                DockLogo { id: logo; dock: win.dock; size: 20; tile: false; anchors.centerIn: parent }
                MouseArea {
                    id: logoHit
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: if (win.dock.drawer) win.dock.drawer.toggle()
                }
            }

            Rectangle { width: 1; height: 26; color: Theme.divider; anchors.verticalCenter: parent.verticalCenter }

            Repeater {
                model: win.dock.pinnedItems
                Item {
                    id: pin
                    required property var modelData
                    readonly property bool running: win.dock.openApps[modelData.id] === true || win.dock.openApps[modelData.entry.startupClass] === true
                    width: win.tileSize; height: win.tileSize
                    anchors.verticalCenter: parent.verticalCenter
                    Rectangle {
                        anchors.fill: parent
                        radius: width / 2
                        color: Theme.selection
                        opacity: pin.running ? 1 : (pinHit.containsMouse ? 0.6 : 0)
                        Behavior on opacity { NumberAnimation { duration: Theme.ms(140) } }
                    }
                    IconImage {
                        anchors.centerIn: parent
                        implicitSize: 20
                        source: Quickshell.iconPath(pin.modelData.entry.icon, "application-x-executable")
                    }
                    Rectangle {
                        visible: pin.running
                        width: 14; height: 2; radius: 1
                        color: Theme.accent
                        anchors.horizontalCenter: parent.horizontalCenter
                        anchors.bottom: parent.bottom
                        anchors.bottomMargin: -7
                    }
                    MouseArea {
                        id: pinHit
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: pin.modelData.entry.execute()
                    }
                }
            }

            Repeater {
                model: win.dock.wl ? win.dock.wl.model : null
                Item {
                    id: task
                    required property string uuid
                    required property string title
                    required property string appid
                    required property bool isActive
                    width: win.tileSize; height: win.tileSize
                    anchors.verticalCenter: parent.verticalCenter
                    readonly property string appIcon: {
                        var e = win.dock.entryFor(task.appid)
                        return Quickshell.iconPath(e && e.icon ? e.icon : task.appid, "application-x-executable")
                    }
                    Rectangle {
                        anchors.fill: parent
                        radius: width / 2
                        color: task.isActive ? Theme.selection : (taskHit.containsMouse ? Theme.surfaceAlt : "transparent")
                        Behavior on color { ColorAnimation { duration: Theme.ms(150) } }
                    }
                    IconImage { anchors.centerIn: parent; implicitSize: 20; source: task.appIcon }
                    Rectangle {
                        visible: task.isActive
                        width: 14; height: 2; radius: 1
                        color: Theme.accent
                        anchors.horizontalCenter: parent.horizontalCenter
                        anchors.bottom: parent.bottom
                        anchors.bottomMargin: -7
                    }
                    MouseArea {
                        id: taskHit
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: win.dock.wl.activate(task.uuid)
                    }
                }
            }

            Rectangle { width: 1; height: 26; color: Theme.divider; anchors.verticalCenter: parent.verticalCenter }

            DockSystemArea {
                textSize: 12
                trayStyle: "compact"
                clockStyle: "text"
                clockPosition: "end"
                anchors.verticalCenter: parent.verticalCenter
            }
        }
    }
}
