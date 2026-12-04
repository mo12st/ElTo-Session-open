// Quiet Precision dock ("qp"): one flat full-width bar on the bottom edge (SPEC-taskbar). Solid Surface, one 1 device-pixel top Border line, square corners,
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
    readonly property int dockHeight: 52
    readonly property int tileSize: 40
    readonly property int iconSize: 24          // Lucide / app icon sizes are 16, 20, 24
    readonly property int r8: Theme.qpRadii.r8 || 8
    readonly property int r6: Theme.qpRadii.r6 || 6

    WlrLayershell.layer: WlrLayer.Top
    WlrLayershell.namespace: "elto-dock"
    exclusionMode: ExclusionMode.Normal   // exclusiveZone = bar height: maximized windows stop at the bar
    anchors { left: true; right: true; bottom: true }
    implicitHeight: win.dockHeight
    color: Theme.qpSurface
    visible: win.dock.style === win.style
    // bumped when the window list changes, so pinned tiles re-ask which of their windows are open and focused
    property int rev: 0
    Connections {
        target: win.dock.wl ? win.dock.wl.model : null
        ignoreUnknownSignals: true
        function onCountChanged() { win.rev++ }
        function onDataChanged() { win.rev++ }
        function onRowsInserted() { win.rev++ }
        function onRowsRemoved() { win.rev++ }
    }

    Item {
        id: bar
        anchors.fill: parent

        // the only line: top edge, exactly one device pixel at any scale, on a whole pixel (y 0)
        Rectangle {
            x: 0; y: 0; width: parent.width
            height: 1 / Math.max(1, Screen.devicePixelRatio)
            color: Theme.qpBorder
        }

        // launcher: the ElTo snail on the left edge, tinted with the text token (DockLogo), opens the app drawer.
        // The app group is centered, so a bar with five apps does not read as a nearly empty strip.
        Rectangle {
            id: logoBox
            width: win.tileSize; height: win.tileSize; radius: win.r6
            anchors { left: parent.left; leftMargin: 10; verticalCenter: parent.verticalCenter }
            color: logoPress.pressed ? Theme.qpSurface2
                 : ((logoHit.hovered || (win.dock.drawer && win.dock.drawer.open)) ? Theme.qpHover : "transparent")
            border.width: logoArea.activeFocus ? 1 : 0
            border.color: Theme.qpFocus
            Behavior on color { ColorAnimation { duration: logoPress.pressed ? Theme.ms(70) : Theme.ms(90) } }
            DockLogo { dock: win.dock; size: win.iconSize; anchors.centerIn: parent }
            Rectangle {   // the drawer is open on this tile, same mark a running app gets
                visible: win.dock.drawer ? win.dock.drawer.open : false
                width: 16; height: 2; radius: 1; color: Theme.qpAccent
                anchors { horizontalCenter: parent.horizontalCenter; bottom: parent.bottom; bottomMargin: 4 }
            }
            HoverHandler { id: logoHit; cursorShape: Qt.PointingHandCursor }
            TapHandler { id: logoPress; onTapped: if (win.dock.drawer) win.dock.drawer.toggle() }
            Item { id: logoArea; activeFocusOnTab: true; Keys.onReturnPressed: if (win.dock.drawer) win.dock.drawer.toggle() }
        }

        Row {
            id: contentRow
            anchors { horizontalCenter: parent.horizontalCenter; verticalCenter: parent.verticalCenter }
            spacing: 6

            Repeater {
                model: win.dock.pinnedItems
                Item {
                    id: pin
                    required property var modelData
                    readonly property var wins: { win.rev; return win.dock.windowsForPinned(modelData) }
                    readonly property bool running: wins.length > 0 || win.dock.openApps[modelData.id] === true || win.dock.openApps[modelData.entry.startupClass] === true
                    readonly property bool focused: { for (var i = 0; i < wins.length; i++) if (wins[i].isActive) return true; return false }
                    width: win.tileSize; height: win.tileSize
                    anchors.verticalCenter: parent.verticalCenter
                    Rectangle {
                        anchors.fill: parent; radius: win.r6
                        color: (pinPress.pressed || pin.focused) ? Theme.qpSurface2 : (pinHover.hovered ? Theme.qpHover : "transparent")
                        Behavior on color { ColorAnimation { duration: pinPress.pressed ? Theme.ms(70) : Theme.ms(90) } }
                    }
                    IconImage {
                        anchors.centerIn: parent
                        implicitSize: win.iconSize
                        source: Quickshell.iconPath(pin.modelData.entry.icon, "application-x-executable")
                    }
                    Rectangle {   // running mark
                        visible: pin.running
                        width: pin.focused ? 16 : 6; height: 2; radius: 1; color: Theme.qpAccent
                        anchors { horizontalCenter: parent.horizontalCenter; bottom: parent.bottom; bottomMargin: 4 }
                    }
                    DockQpTip { target: pin; text: pin.modelData.entry.name || ""; shown: pinHover.hovered }
                    HoverHandler { id: pinHover; cursorShape: Qt.PointingHandCursor }
                    TapHandler { id: pinPress; onTapped: win.dock.activateOrLaunch(pin.modelData) }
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
                    // a window that belongs to a pinned slot is shown on that tile, not twice
                    readonly property bool ownedByPin: win.dock.pinnedEntryMatch(win.dock.windowEntry({ appid: task.appid, title: task.title }))
                    visible: !ownedByPin
                    width: ownedByPin ? 0 : win.tileSize; height: win.tileSize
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
                        anchors { horizontalCenter: parent.horizontalCenter; bottom: parent.bottom; bottomMargin: 4 }
                        Behavior on width { NumberAnimation { duration: Theme.ms(120); easing.type: Easing.OutQuad } }
                    }
                    DockQpTip { target: task; text: task.title; shown: taskHover.hovered }
                    HoverHandler { id: taskHover; cursorShape: Qt.PointingHandCursor }
                    TapHandler { onTapped: win.dock.wl.activate(task.uuid) }
                }
            }
        }
    }
}
