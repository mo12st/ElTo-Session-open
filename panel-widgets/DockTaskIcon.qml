// One icon-mode task button: a tile per running app group (Dock.qml windowGroups), the
// Windows/macOS taskbar pattern. Same tile size and indicators as a pinned slot, so running
// and pinned apps read as one row. The app is always running (it has a window), so the
// indicator is unconditional; the active window's tile gets the full halo and a wider bar.
// Hover shows the window title in the variant's tooltip. Thumbnail previews are not possible
// in this shell (KWin has no foreign-toplevel; the window list is the elto-windowlist helper),
// so the title tooltip is the honest stand-in.
import Quickshell
import Quickshell.Widgets
import QtQuick

Item {
    id: tile
    required property var dock
    required property var hostWindow      // the variant window: owns the right-click menu and the tooltip
    required property var group    // { key, entry, appid, title, uuid, isActive, count }
    readonly property var dk: Theme.dockT
    readonly property string appIcon: dock.iconFor(group.appid, group.title)
    readonly property string tipText: group.title !== "" ? group.title
                                      : (group.entry ? String(group.entry.name) : String(group.appid))
    width: dk.tile; height: dk.tile

    // hover halo; the active window keeps it on
    Rectangle {
        anchors.fill: parent
        radius: tile.dock.look.button === "circle" ? width / 2 : (tile.dock.look.button === "rounded" ? 10 : 0)
        color: Theme.selection
        opacity: tile.group.isActive ? 1 : (hit.containsMouse ? 0.6 : 0)
        Behavior on opacity { NumberAnimation { duration: Theme.ms(140) } }
    }
    // running indicators, drawn INSIDE the tile: the bar variant clips its task area at pillHeight,
    // so anything below the tile edge would be cut off there
    Rectangle {
        visible: tile.dock.look.activeIndicator === "dot"
        width: 4; height: 4; radius: 2; color: Theme.accent
        anchors.horizontalCenter: parent.horizontalCenter
        y: tile.dock.look.edge === "bottom" ? parent.height - 7 : 3
    }
    Rectangle {
        visible: tile.dock.look.activeIndicator === "bar"
        width: tile.group.isActive ? 18 : 12; height: 3; radius: 1.5; color: Theme.accent
        anchors.horizontalCenter: parent.horizontalCenter
        y: tile.dock.look.edge === "bottom" ? parent.height - 7 : 4
        Behavior on width { NumberAnimation { duration: Theme.ms(140); easing.type: Easing.OutCubic } }
    }
    // the app's own icon; the generic window glyph only when the icon theme has nothing for it
    LIcon {
        visible: tile.appIcon === ""
        anchors.centerIn: parent
        name: "panel-top"; size: tile.dk.icon; tint: Theme.textMuted
        scale: hit.pressed ? 0.92 : (hit.containsMouse && Theme.motion ? 1.08 : 1)
        Behavior on scale { NumberAnimation { duration: Theme.ms(120); easing.type: Easing.OutCubic } }
    }
    IconImage {
        visible: tile.appIcon !== ""
        anchors.centerIn: parent
        implicitSize: tile.dk.icon
        source: tile.appIcon
        scale: hit.pressed ? 0.92 : (hit.containsMouse && Theme.motion ? 1.08 : 1)
        Behavior on scale { NumberAnimation { duration: Theme.ms(120); easing.type: Easing.OutCubic } }
    }
    // more than one window in the group: a small count, so the tile does not hide windows silently
    Text {
        visible: tile.group.count > 1
        anchors { right: parent.right; rightMargin: 1; top: parent.top; topMargin: 1 }
        text: tile.group.count
        color: Theme.textMuted
        font.family: Theme.sans; font.pixelSize: 9
        renderType: Text.NativeRendering
    }
    MouseArea {
        id: hit
        anchors.fill: parent; hoverEnabled: true; acceptedButtons: Qt.LeftButton | Qt.RightButton
        cursorShape: Qt.PointingHandCursor
        onEntered: tile.hostWindow.tip = { x: tile.mapToItem(null, tile.width / 2, 0).x, text: tile.tipText }
        onExited: if (tile.hostWindow.tip !== null && tile.hostWindow.tip.text === tile.tipText) tile.hostWindow.tip = null
        onClicked: m => {
            if (m.button === Qt.RightButton) {
                var e = tile.group.entry || tile.dock.entryFor(tile.group.appid)
                console.log("ELTODOCK rightclick running " + tile.group.appid + " entry=" + (e ? e.id : "none"))
                if (e) tile.hostWindow.menu = { x: tile.mapToItem(null, tile.width / 2, 0).x, id: e.id, pinned: tile.dock.isPinned(e.id) }
            } else {
                tile.hostWindow.menu = null
                tile.dock.focusOrMinimize(tile.group.uuid, tile.group.isActive)
            }
        }
    }
}
