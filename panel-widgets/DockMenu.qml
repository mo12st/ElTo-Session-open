// Shared right-click menu for the dock variants: "Open <App>", the app's own desktop-entry
// actions (New Window and friends, at most three) when it declares any, a hairline, then
// Pin/Unpin. One component so every variant's menu looks and behaves the same; the variant
// feeds it win.menu ({ x, id, pinned }), positions it above its bar or pill, and puts it in
// the input mask. The item list comes from Dock.qml's menuItems(), which resolves the desktop
// entry behind the clicked id. Clicking an item acts and closes; Pin/Unpin reads the live pin
// state, not the state captured when the menu opened.
import Quickshell
import QtQuick

Rectangle {
    id: menuBox
    required property var dock
    property var menu: null          // { x, id, pinned }, owned by the variant window
    property real windowWidth: 0     // the variant's window width, for edge clamping
    property real anchorY: 0         // window-space y of the bar/pill top the menu floats from
    property real anchorHeight: 0    // its height, used when the dock sits on the top edge
    property string edge: "bottom"
    signal closeRequested()

    visible: menu !== null
    onMenuChanged: console.log("ELTODOCK menu " + (menu ? (menu.id + " items=" + items.length + " x=" + x + " y=" + y + " w=" + width + " h=" + height) : "closed"))
    readonly property var items: menu ? dock.menuItems(menu.id) : []
    readonly property int rowWidth: 210   // fixed: a width taken from the rows themselves is circular and collapsed the menu to 10x10
    width: rowWidth + 10
    height: col.implicitHeight + 10
    radius: 12
    x: menu ? Math.max(4, Math.min(windowWidth - width - 4, menu.x - width / 2)) : 0
    y: edge === "bottom" ? anchorY - height - 8 : anchorY + anchorHeight + 8
    color: Theme.surface
    border.width: 1
    border.color: Theme.divider

    Column {
        id: col
        x: 5
        y: 5
        width: menuBox.rowWidth
        Repeater {
            model: menuBox.items
            delegate: Item {
                id: row
                required property var modelData
                readonly property bool isSep: modelData.kind === "sep"
                implicitWidth: menuBox.rowWidth
                implicitHeight: isSep ? 9 : 30
                width: menuBox.rowWidth
                height: implicitHeight
                // separator hairline
                Rectangle {
                    visible: row.isSep
                    anchors { left: parent.left; right: parent.right; verticalCenter: parent.verticalCenter; leftMargin: 8; rightMargin: 8 }
                    height: 1
                    color: Theme.divider
                }
                // hover band
                Rectangle {
                    visible: !row.isSep
                    anchors { fill: parent; leftMargin: 2; rightMargin: 2; topMargin: 2; bottomMargin: 2 }
                    radius: 7
                    color: hit.containsMouse ? Theme.selection : "transparent"
                    Behavior on color { ColorAnimation { duration: Theme.ms(120) } }
                }
                Text {
                    id: label
                    visible: !row.isSep
                    x: 13
                    width: parent.width - 26
                    elide: Text.ElideRight
                    anchors.verticalCenter: parent.verticalCenter
                    text: row.modelData.label
                    color: row.modelData.bold ? Theme.text : Theme.textMuted
                    font.family: Theme.sans
                    font.pixelSize: 13
                    font.weight: row.modelData.bold ? Font.DemiBold : Font.Normal
                    renderType: Text.NativeRendering
                }
                MouseArea {
                    id: hit
                    visible: !row.isSep
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: {
                        var it = row.modelData
                        if (it.kind === "open" && it.entry) it.entry.execute()
                        else if (it.kind === "action" && it.action) it.action.execute()
                        else if (it.kind === "pin") {
                            if (menuBox.dock.isPinned(menuBox.menu.id)) menuBox.dock.unpin(menuBox.menu.id)
                            else menuBox.dock.pin(menuBox.menu.id)
                        }
                        menuBox.closeRequested()
                    }
                }
            }
        }
    }
}
