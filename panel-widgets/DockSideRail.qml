// Taskbar style 4, "Side Rail": a narrow vertical rail down the left edge, the way the fourth concept
// draws it. The ElTo snail tile at the top, then one icon tile per pinned app and per open window, the
// workspace dots, and the clock and battery at the bottom. The window in use is marked by a bar on the
// rail's inner edge. Draws the model in Dock.qml and nothing else; CONCEPT until VM-verified.
import Quickshell
import Quickshell.Wayland
import Quickshell.Widgets
import QtQuick

PanelWindow {
    id: win
    required property var dock
    readonly property var dk: Theme.dockT
    readonly property alias bar: bar
    readonly property string style: "side-rail"
    readonly property int railWidth: 56
    readonly property int tileSize: 36

    WlrLayershell.layer: WlrLayer.Top
    WlrLayershell.namespace: "elto-dock"
    exclusionMode: ExclusionMode.Ignore
    anchors { left: true; top: true; bottom: true }
    implicitWidth: win.railWidth
    implicitHeight: win.screen ? win.screen.height : 800
    color: "transparent"
    mask: Region { item: bar }
    visible: win.dock.style === win.style

    Rectangle {
        id: bar
        width: win.railWidth
        height: parent.height
        color: Theme.surface
        Rectangle {
            anchors { right: parent.right; top: parent.top; bottom: parent.bottom }
            width: 1
            color: Theme.divider
        }

        Column {
            id: topCol
            width: parent.width
            y: 10
            spacing: 6

            Rectangle {
                width: win.tileSize; height: win.tileSize
                radius: width / 2
                anchors.horizontalCenter: parent.horizontalCenter
                color: logo.needsTile ? logo.tileColor : (logoHit.containsMouse ? Theme.selection : "transparent")
                border.width: logo.needsTile && logoHit.containsMouse ? 2 : 0
                border.color: Theme.accent
                DockLogo { id: logo; dock: win.dock; size: 20; tile: false; anchors.centerIn: parent }
                MouseArea {
                    id: logoHit
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: if (win.dock.drawer) win.dock.drawer.toggle()
                }
            }

            Rectangle {
                width: 24; height: 1
                anchors.horizontalCenter: parent.horizontalCenter
                color: Theme.divider
            }

            Repeater {
                model: win.dock.pinnedItems
                Item {
                    id: pin
                    required property var modelData
                    readonly property bool running: win.dock.openApps[modelData.id] === true || win.dock.openApps[modelData.entry.startupClass] === true
                    width: win.tileSize; height: win.tileSize
                    anchors.horizontalCenter: parent.horizontalCenter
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
                        width: 2; height: 16; radius: 1
                        color: Theme.accent
                        anchors.left: parent.left
                        anchors.leftMargin: -6
                        anchors.verticalCenter: parent.verticalCenter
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
                    anchors.horizontalCenter: parent.horizontalCenter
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
                        width: 2; height: 16; radius: 1
                        color: Theme.accent
                        anchors.left: parent.left
                        anchors.leftMargin: -6
                        anchors.verticalCenter: parent.verticalCenter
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

            DockDots {
                dock: win.dock
                dotSize: 4
                anchors.horizontalCenter: parent.horizontalCenter
            }
        }

        Column {
            id: botCol
            width: parent.width
            anchors.bottom: parent.bottom
            anchors.bottomMargin: 10
            spacing: 4

            Clock {
                anchors.horizontalCenter: parent.horizontalCenter
                textColor: Theme.text
                pixelSize: 10
                format: "HH:mm"
            }
            Battery {
                anchors.horizontalCenter: parent.horizontalCenter
                textColor: Theme.textMuted
                pixelSize: 10
            }
        }
    }
}
