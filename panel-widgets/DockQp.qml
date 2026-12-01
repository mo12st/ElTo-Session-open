// Quiet Precision dock ("qp"): one flat bar centred on the bottom edge. Solid Surface, 1 px Border, radius 8,
// no shadow, no blur, no gradient, one accent. Tiles are radius 6 squares: hover Surface hover (90 ms),
// active Surface secondary plus a 2 px accent line under the icon. All colors and radii come from the QP tokens
// in Theme.qml (themes/quiet-precision/tokens.json); nothing here is a literal color. No animation over 150 ms.
// Draws the model in Dock.qml and nothing else. L0 until a VM run: see DOCK-QP.md.
import Quickshell
import Quickshell.Wayland
import Quickshell.Widgets
import QtQuick

PanelWindow {
    id: win
    required property var dock
    readonly property alias bar: bar
    readonly property string style: "qp"
    readonly property int dockHeight: 48
    readonly property int tileSize: 36
    readonly property int iconSize: 20          // Lucide / app icon sizes are 16, 20, 24
    readonly property int r8: Theme.qpRadii.r8 || 8
    readonly property int r6: Theme.qpRadii.r6 || 6

    WlrLayershell.layer: WlrLayer.Top
    WlrLayershell.namespace: "elto-dock"
    exclusionMode: ExclusionMode.Ignore
    anchors { left: true; right: true; bottom: true }
    implicitHeight: win.dockHeight + 16
    color: "transparent"
    mask: Region { item: bar }
    visible: win.dock.style === win.style

    Rectangle {
        id: bar
        width: contentRow.implicitWidth + 16
        height: win.dockHeight
        x: (parent.width - width) / 2
        y: parent.height - height - 8
        radius: win.r8
        color: Theme.qpSurface
        border.width: 1
        border.color: Theme.qpBorder

        Row {
            id: contentRow
            anchors.centerIn: parent
            spacing: 4

            // launcher: the ElTo snail, tinted with the text token (DockLogo), opens the app drawer
            Rectangle {
                width: win.tileSize; height: win.tileSize; radius: win.r6
                anchors.verticalCenter: parent.verticalCenter
                color: logoPress.pressed ? Theme.qpSurface2 : (logoHit.hovered ? Theme.qpHover : "transparent")
                border.width: logoArea.activeFocus ? 2 : 0
                border.color: Theme.qpFocus
                Behavior on color { ColorAnimation { duration: logoPress.pressed ? Theme.ms(70) : Theme.ms(90) } }
                DockLogo { dock: win.dock; size: win.iconSize; anchors.centerIn: parent }
                HoverHandler { id: logoHit }
                TapHandler { id: logoPress; onTapped: if (win.dock.drawer) win.dock.drawer.toggle() }
                Item { id: logoArea; activeFocusOnTab: true; Keys.onReturnPressed: if (win.dock.drawer) win.dock.drawer.toggle() }
            }

            Rectangle { width: 1; height: 24; color: Theme.qpBorder; anchors.verticalCenter: parent.verticalCenter }

            Repeater {
                model: win.dock.pinnedItems
                Item {
                    id: pin
                    required property var modelData
                    readonly property bool running: win.dock.openApps[modelData.id] === true || win.dock.openApps[modelData.entry.startupClass] === true
                    width: win.tileSize; height: win.tileSize
                    anchors.verticalCenter: parent.verticalCenter
                    Rectangle {
                        anchors.fill: parent; radius: win.r6
                        color: pinPress.pressed ? Theme.qpSurface2 : (pinHover.hovered ? Theme.qpHover : "transparent")
                        Behavior on color { ColorAnimation { duration: pinPress.pressed ? Theme.ms(70) : Theme.ms(90) } }
                    }
                    IconImage {
                        anchors.centerIn: parent
                        implicitSize: win.iconSize
                        source: Quickshell.iconPath(pin.modelData.entry.icon, "application-x-executable")
                    }
                    Rectangle {   // running mark
                        visible: pin.running
                        width: 12; height: 2; radius: 1; color: Theme.qpAccent
                        anchors { horizontalCenter: parent.horizontalCenter; bottom: parent.bottom; bottomMargin: 3 }
                    }
                    HoverHandler { id: pinHover; cursorShape: Qt.PointingHandCursor }
                    TapHandler { id: pinPress; onTapped: pin.modelData.entry.execute() }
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
                        anchors.fill: parent; radius: win.r6
                        color: task.isActive ? Theme.qpSurface2 : (taskHover.hovered ? Theme.qpHover : "transparent")
                        Behavior on color { ColorAnimation { duration: Theme.ms(90) } }
                    }
                    IconImage { anchors.centerIn: parent; implicitSize: win.iconSize; source: task.appIcon }
                    Rectangle {   // open window mark; wider for the active one
                        width: task.isActive ? 16 : 6; height: 2; radius: 1; color: Theme.qpAccent
                        anchors { horizontalCenter: parent.horizontalCenter; bottom: parent.bottom; bottomMargin: 3 }
                        Behavior on width { NumberAnimation { duration: Theme.ms(120); easing.type: Easing.OutQuad } }
                    }
                    HoverHandler { id: taskHover; cursorShape: Qt.PointingHandCursor }
                    TapHandler { onTapped: win.dock.wl.activate(task.uuid) }
                }
            }
        }
    }
}
