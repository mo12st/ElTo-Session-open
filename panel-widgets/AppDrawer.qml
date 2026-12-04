// ElTo app drawer (CONCEPT until approved): a small paper sheet centered on the screen. Opened from the snail in the notch.
// Real installed apps (desktop entries) with their real icons from the icon theme. Look values come from Theme (drawer section).
import Quickshell
import Quickshell.Wayland
import Quickshell.Widgets
import Quickshell.Io
import QtQuick

PanelWindow {
    id: win
    property bool open: false
    property string query: ""
    readonly property var dr: Theme.drawerT
    readonly property bool qp: Theme.qpOn
    property double t0: 0
    property bool perfLogged: false

    function toggle() {
        open = !open
        if (open) { t0 = Date.now(); perfLogged = false }
        if (open) { query = ""; search.text = ""; grid.currentIndex = 0 }
    }
    onOpenChanged: { Sound.play(open ? "drawer-open" : "drawer-close"); if (open) Qt.callLater(() => search.forceActiveFocus()) }
    function launch(e) { e.execute(); open = false }

    anchors { left: true; right: true; top: true; bottom: true }
    exclusionMode: ExclusionMode.Ignore
    color: "transparent"
    visible: true
    // always mapped; empty mask while closed so clicks pass through
    mask: Region { width: win.open ? win.width : 0; height: win.open ? win.height : 0 }
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "elto-drawer"
    WlrLayershell.keyboardFocus: win.open ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.None

    IpcHandler { target: "drawer"; function toggle(): void { win.toggle() } }

    // helper, daemon and developer-tool entries that are not apps a person opens (the live ISO listed ~118
    // entries, among them kcm_* panels, kded6, ksecretd, baloorunner, signon-ui, designer, linguist...)
    readonly property var helperRe: /^(kcm_|org\.kde\.(kded6|ksecretd|kwalletd|kiod6|kwin\.|klipper|baloorunner|knighttimed|knewstuff|plasma|polkit|secretprompter|keditfiletype|kfontinst|kfontview|kcolorschemeeditor|okularApplication_)|org\.freedesktop\.|org\.gnupg|org\.quickshell|signon-ui|assistant|designer|linguist|qdbusviewer|qv4l2|qvidcap|stoken|xgps|lftp|lstopo|foot-server|footclient|ktelnetservice|breezestyleconfig|calamares|.*-geo-handler|trail-computer|elto-welcome-autostart|xdg-desktop-portal)/
    function isHelper(id) { return win.helperRe.test(String(id)) }

    ScriptModel {
        id: filtered
        values: {
            const q = win.query.trim().toLowerCase()
            const all = [...DesktopEntries.applications.values].filter(e => !e.noDisplay && !win.isHelper(e.id))
            const hits = q === "" ? all : all.filter(e => e.name.toLowerCase().includes(q))
            return hits.sort((a, b) => a.name.localeCompare(b.name))
        }
    }

    // flat scrim instead of a shadow: the sheet reads as a layer over the desktop (Quiet Precision has no shadows)
    Rectangle {
        anchors.fill: parent
        color: "#000000"
        opacity: (win.qp && win.open) ? 0.16 : 0
        visible: opacity > 0.001
        Behavior on opacity { NumberAnimation { duration: Theme.ms(140); easing.type: Easing.OutCubic } }
    }

    // click outside the sheet closes it
    MouseArea { anchors.fill: parent; enabled: win.open; onClicked: win.open = false }

    Item {
        id: sheet
        visible: opacity > 0.01
        opacity: win.open ? 1 : 0
        scale: win.qp ? 1 : (win.open ? 1 : 0.96)
        Behavior on opacity { NumberAnimation { duration: win.qp ? Theme.motionMs(win.open ? "launcherOpen" : "launcherClose") : Theme.ms(win.dr.openMs); easing.type: win.open ? Easing.OutCubic : Easing.InCubic } }
        Behavior on scale { NumberAnimation { duration: Theme.ms(win.dr.openMs); easing.type: Easing.OutCubic } }
        onOpacityChanged: if (win.open && opacity >= 0.999 && !win.perfLogged) { win.perfLogged = true; console.log("ELTOPERF launcher open-to-full-opacity ms=" + (Date.now() - win.t0)) }
        width: win.qp ? 600 : win.dr.width; height: win.qp ? 470 : win.dr.height
        x: (win.width - width) / 2
        y: (win.height - height) / 2 - 20

        // one interactive area over shadow, back and front sheets: clicks on the paper never close the drawer
        MouseArea { anchors.fill: parent; anchors.margins: -24 }
        // soft shadow
        Repeater {
            model: win.qp ? 0 : 6
            Rectangle {
                required property int index
                x: front.x - index * 3; y: front.y + 10 - index * 1.5
                width: front.width + index * 6; height: front.height + index * 6
                radius: win.dr.radius + index * 3
                color: Qt.rgba(0, 0, 0, Theme.shadowAlpha / 16)
                rotation: win.dr.tilt
            }
        }
        // second sheet peeking out behind
        Rectangle {
            visible: !win.qp
            x: 8; y: 10; width: parent.width; height: parent.height; radius: win.dr.radius
            rotation: win.dr.backTilt; clip: true; color: Theme.surfaceAlt
            Image { anchors.fill: parent; source: "file://" + Quickshell.shellPath("../textures/paper.png"); fillMode: Image.Tile; opacity: 0.9 }
            border.width: 1; border.color: Theme.divider
        }
        // front sheet
        Rectangle {
            id: front
            anchors.fill: parent; radius: win.qp ? Theme.qpRadii.r12 : win.dr.radius; clip: true; color: Theme.surface
            rotation: win.qp ? 0 : win.dr.tilt
            border.width: 1; border.color: win.qp ? Theme.qpBorder : Theme.divider
            Image { visible: !win.qp; anchors.fill: parent; source: "file://" + Quickshell.shellPath("../textures/paper.png"); fillMode: Image.Tile }

            MouseArea { anchors.fill: parent }   // clicks on the sheet do not reach the close area

            Text {
                id: headerText
                x: win.dr.pad; y: win.qp ? 18 : 12; text: Lang.t("panel.apps", "Apps")
                color: Theme.text; font.family: win.qp ? Theme.sans : Theme.serif; font.weight: win.qp ? Font.DemiBold : Font.Normal; font.pixelSize: win.qp ? 19 : 28; renderType: Text.NativeRendering
            }
            Text {   // how many apps the search left; a bare number needs no translation
                visible: win.qp
                anchors { right: parent.right; rightMargin: win.dr.pad; verticalCenter: headerText.verticalCenter }
                text: filtered.values.length
                color: Theme.textMuted; font.family: Theme.sans; font.pixelSize: 12
            }
            Rectangle { x: win.dr.pad; y: win.qp ? 52 : 52; width: parent.width - win.dr.pad * 2; height: 1; color: Theme.divider }

            Rectangle {
                id: box
                x: win.dr.pad; y: win.qp ? 66 : 60; width: parent.width - win.dr.pad * 2; height: win.qp ? 38 : 36; radius: win.qp ? Theme.qpRadii.r8 : 16
                color: Theme.surfaceAlt
                border.width: win.qp ? 1 : 0; border.color: search.activeFocus ? Theme.qpFocus : Theme.qpBorder
                LIcon { x: 14; anchors.verticalCenter: parent.verticalCenter; name: "search"; size: 16; tint: Theme.textMuted }
                TextInput {
                    id: search
                    anchors.fill: parent; anchors.leftMargin: 40; anchors.rightMargin: 16
                    verticalAlignment: TextInput.AlignVCenter
                    font.family: Theme.sans; font.pixelSize: win.qp ? 14 : 15; color: Theme.text
                    onTextChanged: { win.query = text; grid.currentIndex = 0 }
                    Keys.onEscapePressed: win.open = false
                    Keys.onReturnPressed: { const v = filtered.values; if (v.length > 0) win.launch(v[Math.min(Math.max(0, grid.currentIndex), v.length - 1)]) }
                    Keys.onDownPressed: grid.moveCurrentIndexDown()
                    Keys.onUpPressed: grid.moveCurrentIndexUp()
                    Keys.onLeftPressed: e => { if (text === "") grid.moveCurrentIndexLeft(); else e.accepted = false }
                    Keys.onRightPressed: e => { if (text === "") grid.moveCurrentIndexRight(); else e.accepted = false }
                }
                Text { anchors.fill: search; verticalAlignment: Text.AlignVCenter; text: Lang.t("panel.search_apps", "Search apps"); visible: search.text === ""
                    font.family: Theme.sans; font.pixelSize: 15; color: Theme.disabled }
            }

            GridView {
                id: grid
                x: win.dr.pad; y: win.qp ? 120 : 108; width: parent.width - win.dr.pad * 2; height: parent.height - (win.qp ? 120 : 108) - 36
                clip: true; model: filtered; currentIndex: 0
                cellWidth: width / (win.qp ? 5 : win.dr.cols); cellHeight: win.qp ? 98 : win.dr.cell
                highlightMoveDuration: Theme.ms(120)
                delegate: Item {
                    id: cell
                    required property var modelData
                    required property int index
                    width: grid.cellWidth; height: grid.cellHeight
                    readonly property bool cur: GridView.isCurrentItem
                    Rectangle {
                        anchors.fill: parent; anchors.margins: 3; radius: win.qp ? Theme.qpRadii.r8 : Theme.radiusCard
                        color: cell.cur ? (win.qp ? Theme.qpSurface2 : Theme.selection) : (ma.containsMouse ? Theme.selection : "transparent")
                        border.width: win.qp && cell.cur ? 1 : 0; border.color: Theme.qpFocus
                        Behavior on color { ColorAnimation { duration: Theme.ms(win.qp ? 90 : 120) } }
                    }
                    Rectangle {
                        id: tile
                        width: win.qp ? 48 : win.dr.tile; height: width; radius: win.qp ? Theme.qpRadii.r8 : Theme.radiusCard
                        anchors.horizontalCenter: parent.horizontalCenter; y: win.qp ? 8 : 6
                        color: Theme.surface; border.width: 1; border.color: Theme.divider
                        IconImage {
                            anchors.centerIn: parent; implicitSize: win.qp ? 26 : win.dr.icon
                            source: cell.modelData.icon !== "" && Quickshell.iconPath(cell.modelData.icon, true) !== ""
                                    ? Quickshell.iconPath(cell.modelData.icon, true)
                                    : Quickshell.iconPath("application-x-executable")
                        }
                    }
                    Text {
                        anchors.horizontalCenter: parent.horizontalCenter; y: (win.qp ? 8 : 6) + (win.qp ? 48 : win.dr.tile) + 6
                        width: parent.width - 8; horizontalAlignment: Text.AlignHCenter; elide: Text.ElideRight
                        text: cell.modelData.name; color: Theme.text; font.family: Theme.sans; font.pixelSize: 12
                    }
                    MouseArea {
                        id: ma; anchors.fill: parent; hoverEnabled: true
                        onEntered: grid.currentIndex = cell.index
                        onClicked: win.launch(cell.modelData)
                    }
                }
            }
            Text {   // an empty result used to leave a blank sheet with no explanation
                visible: win.qp && filtered.values.length === 0
                anchors.horizontalCenter: parent.horizontalCenter
                y: grid.y + 56
                text: Lang.t("panel.no_apps", "No apps found")
                color: Theme.textMuted; font.family: Theme.sans; font.pixelSize: 13
            }
            Rectangle { x: win.dr.pad; y: parent.height - 32; width: parent.width - win.dr.pad * 2; height: 1; color: Theme.divider }
            Text { anchors.horizontalCenter: parent.horizontalCenter; y: parent.height - 24; text: Lang.t("panel.drawer_hint", "Enter to open  \u00b7  Esc to close")
                color: Theme.textMuted; font.family: win.qp ? Theme.sans : Theme.serifItalic; font.italic: !win.qp; font.pixelSize: win.qp ? 11 : 12; renderType: Text.NativeRendering }
        }
    }
}
