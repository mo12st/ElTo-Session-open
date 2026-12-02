// Quiet Precision power menu (concept 04): a modal dialog on a solid dim scrim. Sleep, Restart, Log out, Shut down.
// Pick a row, then press the primary button (two steps, so one click never powers the machine off). Esc or Cancel closes.
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import QtQuick

Scope {
    id: root
    property bool open: false
    property string sel: "restart"
    property int apps: 0
    property string session: ""
    function show() { sel = "restart"; open = true; probe.running = false; probe.running = true }
    function hide() { open = false }
    function toggle() { open ? hide() : show() }
    IpcHandler { target: "powermenu"; function toggle(): void { root.toggle() } }

    readonly property var items: [
        { k: "sleep", tk: "sleep", ic: "moon", t: "Sleep", d: "Keep apps in memory", cmd: ["systemctl", "suspend"] },
        { k: "restart", tk: "restart", ic: "rotate-ccw", t: "Restart", d: "Close everything and restart", cmd: ["systemctl", "reboot"] },
        { k: "logout", tk: "logout", ic: "log-out", t: "Log out", d: "End the session, keep files", cmd: ["sh", "-c", "loginctl terminate-session \"$XDG_SESSION_ID\""] },
        { k: "off", tk: "shutdown", ic: "power", t: "Shut down", d: "Power off the computer", cmd: ["systemctl", "poweroff"], danger: true }
    ]
    function cur() { for (var i = 0; i < items.length; i++) if (items[i].k === sel) return items[i]; return items[1] }

    WindowList { id: wl; enabled: root.open }
    Process { id: run }
    Process {
        id: probe
        command: ["sh", "-c", "ps -o etimes= -C quickshell | sort -n | tail -1"]
        stdout: StdioCollector {
            onStreamFinished: {
                var s = parseInt(text.trim())
                if (isNaN(s)) { root.session = ""; return }
                var h = Math.floor(s / 3600), m = Math.floor((s % 3600) / 60)
                root.session = (h > 0 ? h + "h " : "") + m + "m"
            }
        }
    }

    Variants {
        model: root.open && Quickshell.screens.length > 0 ? [Quickshell.screens[0]] : []
        PanelWindow {
            id: win
            required property var modelData
            screen: modelData
            WlrLayershell.layer: WlrLayer.Overlay
            WlrLayershell.namespace: "elto-powermenu"
            WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive
            exclusionMode: ExclusionMode.Ignore
            anchors { top: true; bottom: true; left: true; right: true }
            color: Qt.rgba(0, 0, 0, Theme.dark ? 0.55 : 0.35)
            property bool shown: false
            Component.onCompleted: { shown = true; dlg.forceActiveFocus() }

            MouseArea { anchors.fill: parent; onClicked: root.hide() }

            FocusScope {
                id: dlg
                anchors.fill: parent
                focus: true
                Keys.onEscapePressed: root.hide()
                Keys.onUpPressed: { var i = root.items.indexOf(root.cur()); root.sel = root.items[(i + 3) % 4].k }
                Keys.onDownPressed: { var i = root.items.indexOf(root.cur()); root.sel = root.items[(i + 1) % 4].k }
                Keys.onReturnPressed: { var c = root.cur(); root.hide(); run.command = c.cmd; run.running = true }

                Rectangle {
                    id: box
                    width: 360
                    height: col.implicitHeight + 32
                    anchors.centerIn: parent
                    opacity: win.shown ? 1 : 0
                    Behavior on opacity { NumberAnimation { duration: Theme.motionMs("menuOpen"); easing.type: Easing.OutCubic } }
                    radius: Theme.qpRadii.r12
                    color: Theme.qpSurface
                    border.width: 1; border.color: Theme.qpBorder
                    MouseArea { anchors.fill: parent }

                    Column {
                        id: col
                        anchors { left: parent.left; right: parent.right; top: parent.top; margins: 16 }
                        spacing: 4
                        Text { text: Lang.t("panel.power", "Power"); font.family: Theme.sans; font.pixelSize: 16; font.weight: Font.DemiBold; color: Theme.qpText }
                        Text {
                            text: Lang.t("panel.apps_open", "{n} apps open", { n: wl.model.count }) + (root.session !== "" ? "  \u00b7  session " + root.session : "")
                            font.family: Theme.sans; font.pixelSize: 12; color: Theme.qpTextSecondary
                        }
                        Item { width: 1; height: 8 }
                        Repeater {
                            model: root.items
                            Rectangle {
                                id: r
                                required property var modelData
                                width: col.width; height: 48
                                radius: Theme.qpRadii.r8
                                readonly property bool on: root.sel === modelData.k
                                color: on ? Theme.qpSurface2 : (rm.containsMouse ? Theme.qpHover : "transparent")
                                border.width: on ? 1 : 0; border.color: Theme.qpBorderStrong
                                Behavior on color { ColorAnimation { duration: Theme.motionMs("buttonHover") } }
                                Rectangle {
                                    id: ib
                                    x: 8; anchors.verticalCenter: parent.verticalCenter
                                    width: 32; height: 32; radius: Theme.qpRadii.r6; color: Theme.qpSurface2
                                    LIcon { anchors.centerIn: parent; name: r.modelData.ic; size: 16; tint: r.modelData.danger ? Theme.qpDanger : Theme.qpText }
                                }
                                Column {
                                    anchors { left: ib.right; leftMargin: 12; verticalCenter: parent.verticalCenter }
                                    spacing: 1
                                    Text { text: Lang.t("panel." + r.modelData.tk, r.modelData.t); font.family: Theme.sans; font.pixelSize: 13; font.weight: Font.DemiBold; color: r.modelData.danger ? Theme.qpDanger : Theme.qpText }
                                    Text { text: Lang.t("panel." + r.modelData.tk + "_d", r.modelData.d); font.family: Theme.sans; font.pixelSize: 12; color: Theme.qpTextSecondary }
                                }
                                MouseArea { id: rm; anchors.fill: parent; hoverEnabled: true; onClicked: root.sel = r.modelData.k }
                            }
                        }
                        Rectangle { width: col.width; height: 1; color: Theme.qpBorder }
                        Item { width: 1; height: 4 }
                        Row {
                            anchors.right: parent.right
                            spacing: 8
                            Rectangle {
                                width: 84; height: 32; radius: Theme.qpRadii.r6
                                color: cm.containsMouse ? Theme.qpHover : "transparent"
                                Text { anchors.centerIn: parent; text: Lang.t("panel.cancel", "Cancel"); font.family: Theme.sans; font.pixelSize: 13; font.weight: Font.DemiBold; color: Theme.qpTextSecondary }
                                MouseArea { id: cm; anchors.fill: parent; hoverEnabled: true; onClicked: root.hide() }
                            }
                            Rectangle {
                                width: 96; height: 32; radius: Theme.qpRadii.r6
                                color: pm.pressed ? Theme.qpAccentHover : (pm.containsMouse ? Theme.qpAccentHover : Theme.qpAccent)
                                Text { anchors.centerIn: parent; text: Lang.t("panel." + root.cur().tk, root.cur().t); font.family: Theme.sans; font.pixelSize: 13; font.weight: Font.DemiBold; color: Theme.dark ? Theme.qpBackground : "#FFFFFF" }
                                MouseArea { id: pm; anchors.fill: parent; hoverEnabled: true; onClicked: { var c = root.cur(); root.hide(); run.command = c.cmd; run.running = true } }
                            }
                        }
                    }
                }
            }
        }
    }
}
