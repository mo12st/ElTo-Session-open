// Wallpaper picker (Step 6). Lists the images in ~/.config/elto/wallpapers and writes only options.wallpaper (a file name).
// Opens with `quickshell ipc call wallpaper toggle` or the Choose wallpaper button in ElTo Control. Esc, an outside click,
// or applying a wallpaper closes it. Nothing in the folder is ever run, files are only displayed.
// Not here: wallpaper packs, downloads, per-monitor wallpapers, wallpaper-driven colors.
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import QtQuick

Scope {
    id: root
    property bool open: false
    function toggle() { open = !open }
    readonly property string dir: Quickshell.env("HOME") + "/.config/elto/wallpapers"
    property int filter: 0            // 0 all, 1 still, 2 animated
    property bool searching: false
    property string query: ""
    property string hoverName: ""
    property int kbIndex: -1
    onOpenChanged: { filter = 0; searching = false; query = ""; hoverName = ""; kbIndex = -1; if (open) refresh() }

    IpcHandler { target: "wallpaper"; function toggle(): void { root.toggle() } }

    function isAnim(n) { return /\.(gif|mp4|webm|mkv|mov)$/i.test(n) }
    function okName(n) { return n !== "" && !/[\/\\]/.test(n) && n.indexOf("..") !== 0 }
    function apply(n) {
        if (!okName(n)) return
        UserTheme.set("options", "wallpaper", n)
        root.open = false
    }
    Process { id: opener }
    function openFolder() { opener.command = ["xdg-open", root.dir]; opener.running = false; opener.running = true }

    // the folder is listed with find (names only, never run); the Qt.labs folder model showed 0 files in the VM
    property var names: []
    Process {
        id: lister
        command: ["find", root.dir, "-maxdepth", "1", "-type", "f", "-printf", "%f\\n"]
        stdout: StdioCollector {
            onStreamFinished: {
                var out = [], ls = text.split("\n")
                for (var i = 0; i < ls.length; i++)
                    if (/\.(jpe?g|png|webp|gif|mp4|webm)$/i.test(ls[i]) && ls[i].charAt(0) !== ".") out.push(ls[i])
                out.sort()
                root.names = out
                root.rebuild()
            }
        }
    }
    function refresh() { lister.running = false; lister.running = true }

    // filtered view of the folder model, rebuilt when the model, the filter or the search changes
    property var items: []
    function rebuild() {
        console.log("ELTOPICK rebuild names=" + root.names.length)
        var out = [], q = root.query.toLowerCase()
        for (var i = 0; i < root.names.length; i++) {
            var n = root.names[i]
            if (!okName(n)) continue
            var a = isAnim(n)
            if (root.filter === 1 && a) continue
            if (root.filter === 2 && !a) continue
            if (q !== "" && n.toLowerCase().indexOf(q) < 0) continue
            out.push({ name: n, anim: a })
        }
        root.items = out
    }
    onFilterChanged: rebuild()
    onQueryChanged: rebuild()

    Variants {
        model: root.open && Quickshell.screens.length > 0 ? [Quickshell.screens[0]] : []
        PanelWindow {
            id: win
            required property var modelData
            screen: modelData
            WlrLayershell.layer: WlrLayer.Overlay
            WlrLayershell.namespace: "elto-wallpaper-picker"
            WlrLayershell.keyboardFocus: WlrKeyboardFocus.OnDemand
            exclusionMode: ExclusionMode.Ignore
            anchors { top: true; bottom: true; left: true; right: true }
            color: "transparent"
            property bool shown: false
            Component.onCompleted: shown = true

            MouseArea { anchors.fill: parent; onClicked: root.open = false }

            FocusScope {
                id: fs
                anchors.fill: parent
                focus: true
                Keys.onEscapePressed: { if (root.searching) { root.searching = false; root.query = "" } else root.open = false }
                Keys.onPressed: event => {
                    var n = root.items.length
                    if (n === 0) return
                    if (event.key === Qt.Key_Right) root.kbIndex = Math.min(n - 1, root.kbIndex + 1)
                    else if (event.key === Qt.Key_Left) root.kbIndex = Math.max(0, root.kbIndex - 1)
                    else if (event.key === Qt.Key_Down) root.kbIndex = Math.min(n - 1, root.kbIndex < 0 ? 0 : root.kbIndex + 4)
                    else if (event.key === Qt.Key_Up) root.kbIndex = Math.max(0, root.kbIndex - 4)
                    else if ((event.key === Qt.Key_Return || event.key === Qt.Key_Enter) && root.kbIndex >= 0 && !root.searching) { root.apply(root.items[root.kbIndex].name); return }
                    else return
                    grid.positionViewAtIndex(root.kbIndex, GridView.Contain)
                    root.hoverName = root.items[root.kbIndex].name
                    event.accepted = true
                }

                Rectangle {
                    id: card
                    width: 900
                    height: 12 + 18 + gridBox.height + 12 + tools.height + 8 + 22 + 10 + 20 + 14
                    x: (parent.width - width) / 2
                    y: (Theme.topBarOn ? Theme.barPillHeight + 8 + 6 : Theme.qpOn ? Theme.panelHeight + 8 : 12) - (win.shown ? 0 : 14)
                    opacity: win.shown ? 1 : 0
                    Behavior on y { NumberAnimation { duration: Theme.ms(160); easing.type: Easing.OutCubic } }
                    Behavior on opacity { NumberAnimation { duration: Theme.ms(160) } }
                    radius: 22
                    color: Qt.rgba(Theme.surface.r, Theme.surface.g, Theme.surface.b, 0.93)
                    border.width: 2
                    border.color: Theme.barPillBorder
                    MouseArea { anchors.fill: parent }

                    // 7: grab handle, drag down to close
                    Rectangle {
                        id: handle
                        width: 52; height: 5; radius: 3; color: Theme.textMuted; opacity: 0.6
                        anchors.horizontalCenter: parent.horizontalCenter; y: 12
                        MouseArea {
                            anchors.fill: parent; anchors.margins: -10
                            property real y0: 0
                            onPressed: mouse => y0 = mouse.y
                            onPositionChanged: mouse => { if (mouse.y - y0 > 30) root.open = false }
                            onClicked: root.open = false
                        }
                    }

                    // 2: grid, 4 columns
                    Item {
                        id: gridBox
                        x: 22; y: 30
                        width: parent.width - 44
                        height: root.items.length === 0 ? 120 : Math.min(3 * 110 - 10, Math.ceil(root.items.length / 4) * 110 - 10)
                        GridView {
                            id: grid
                            visible: root.items.length > 0
                            anchors.fill: parent
                            clip: true
                            cellWidth: 216; cellHeight: 110
                            model: root.items
                            boundsBehavior: Flickable.StopAtBounds
                            delegate: WallpaperThumb {
                                required property var modelData
                                required property int index
                                name: modelData.name
                                dir: root.dir
                                animated: modelData.anim
                                current: Theme.wallpaper === modelData.name
                                focusRing: root.kbIndex === index
                                onPicked: root.apply(modelData.name)
                                onHovered: root.hoverName = modelData.name
                            }
                        }
                        Column {
                            visible: root.items.length === 0
                            anchors.centerIn: parent
                            spacing: 6
                            Text { anchors.horizontalCenter: parent.horizontalCenter; text: root.names.length === 0 ? Lang.t("picker.empty", "Put images in ~/.config/elto/wallpapers") : Lang.t("picker.nomatch", "Nothing matches"); color: Theme.textMuted; font.family: Theme.sans; font.pixelSize: 14 }
                        }
                    }

                    // 3, 4, 5: tools
                    Row {
                        id: tools
                        anchors.horizontalCenter: parent.horizontalCenter
                        y: 30 + gridBox.height + 12
                        height: 30
                        spacing: 34
                        Repeater {
                            model: [{ k: "filter", ic: "filter", dir: "bar" }, { k: "folder", ic: "folder", dir: "lucide" }, { k: "search", ic: "search", dir: "lucide" }]
                            Item {
                                required property var modelData
                                width: 30; height: 30
                                Rectangle { anchors.fill: parent; radius: 15; color: tm.containsMouse ? Qt.rgba(0.40, 0.83, 1, 0.14) : "transparent" }
                                LIcon { anchors.centerIn: parent; dir: modelData.dir; name: modelData.ic; size: 22; tint: "#67d3ff" }
                                Text { visible: modelData.k === "filter" && root.filter !== 0; x: 22; y: 0; text: root.filter === 1 ? "S" : "A"; color: "#67d3ff"; font.family: Theme.sans; font.pixelSize: 10; font.bold: true }
                                MouseArea {
                                    id: tm; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                                    onClicked: {
                                        if (modelData.k === "filter") root.filter = (root.filter + 1) % 3
                                        else if (modelData.k === "folder") root.openFolder()
                                        else { root.searching = !root.searching; if (!root.searching) root.query = ""; else search.forceActiveFocus() }
                                    }
                                }
                            }
                        }
                    }
                    Rectangle {
                        visible: root.searching
                        anchors.right: parent.right; anchors.rightMargin: 24
                        y: tools.y; width: 220; height: 30; radius: 15
                        color: Theme.surfaceAlt; border.width: 1; border.color: "#67d3ff"
                        TextInput {
                            id: search
                            anchors.fill: parent; anchors.leftMargin: 12; anchors.rightMargin: 12
                            verticalAlignment: TextInput.AlignVCenter
                            color: Theme.text; font.family: Theme.sans; font.pixelSize: 13
                            clip: true
                            onTextChanged: root.query = text
                            Keys.onEscapePressed: { root.searching = false; root.query = ""; fs.forceActiveFocus() }
                        }
                    }

                    // 6: file name, hovered else current
                    Text {
                        x: 0; width: parent.width
                        y: tools.y + 30 + 8
                        horizontalAlignment: Text.AlignHCenter
                        elide: Text.ElideMiddle
                        text: root.hoverName !== "" ? root.hoverName : Theme.wallpaper
                        color: "#67d3ff"; font.family: Theme.sans; font.pixelSize: 14
                    }
                    Text {
                        x: 0; width: parent.width
                        y: tools.y + 30 + 8 + 22 + 10
                        horizontalAlignment: Text.AlignHCenter
                        text: Lang.t("picker.hint", "Wheel scrolls, click applies, Esc closes.")
                        color: Theme.textMuted; font.family: Theme.sans; font.pixelSize: 12
                    }
                }
            }
        }
    }
}
