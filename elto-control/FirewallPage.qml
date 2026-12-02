// Firewall: ufw (GPL-3.0-or-later, Arch extra). On/off and the rule list. Reading the on/off state needs no password
// (/etc/ufw/ufw.conf is world readable); changing it asks for the admin password (pkexec, sudo as a fallback when no agent runs).
import Quickshell
import Quickshell.Io
import QtQuick

Item {
    id: page
    anchors.fill: parent
    property bool installed: false
    property bool enabled: false
    property string rules: ""
    property string err: ""
    property bool busy: false
    function refresh() { st.running = false; st.running = true }
    Process {
        id: st
        command: ["sh", "-c", "command -v ufw >/dev/null && echo INST; grep -s '^ENABLED=yes' /etc/ufw/ufw.conf && echo ON; systemctl is-active ufw 2>/dev/null"]
        running: true
        stdout: StdioCollector {
            onStreamFinished: {
                page.installed = text.indexOf("INST") >= 0
                page.enabled = text.indexOf("ENABLED=yes") >= 0
            }
        }
    }
    Process {
        id: act
        stdout: StdioCollector { onStreamFinished: { if (act.mode === "rules") page.rules = text.trim() } }
        stderr: StdioCollector { onStreamFinished: page.err = text.trim().split("\n").slice(-2).join(" ") }
        property string mode: ""
        onExited: { page.busy = false; page.refresh() }
    }
    function root(cmd, mode) {
        page.err = ""; page.busy = true; act.mode = mode
        act.command = ["sh", "-c", "pkexec /usr/lib/elto/elto-priv-firewall " + cmd + " || sudo -n /usr/lib/elto/elto-priv-firewall " + cmd]
        act.running = true
    }
    Column {
        x: 28; y: 4; width: parent.width - 56; spacing: 10
        Text { visible: !page.installed; width: parent.width; wrapMode: Text.WordWrap; text: "The firewall (ufw) is not installed on this system."; color: Theme.textMuted; font.family: Theme.sans; font.pixelSize: 14 }
        ElRow {
            visible: page.installed
            title: "Firewall"; subtitle: page.enabled ? "On: unsolicited incoming connections are blocked" : "Off: nothing is blocked"
            ElToggle {
                id: fwToggle
                checked: page.enabled; enabled: !page.busy
                onToggled: page.root(page.enabled ? "off" : "on", "toggle")
                Component.onCompleted: if (Quickshell.env("ELTO_GEO_DEBUG") === "1") { var p = mapToItem(null, width / 2, height / 2); console.log("GEO fwToggle " + Math.round(p.x) + " " + Math.round(p.y)) }
                Timer { interval: 2500; running: Quickshell.env("ELTO_GEO_DEBUG") === "2" && page.installed && !page.busy; repeat: false; onTriggered: page.root("on", "toggle") }
            }
        }
        Text { visible: page.err !== ""; width: parent.width; wrapMode: Text.WordWrap; text: "Could not change it: " + page.err; color: Theme.textMuted; font.family: Theme.sans; font.pixelSize: 13 }
        Row {
            visible: page.installed; spacing: 10
            PillBtn { label: "Show rules"; icon: "shield-check"; onClicked: page.root("rules", "rules") }
        }
        Text { visible: page.rules !== ""; width: parent.width; wrapMode: Text.WrapAnywhere; text: page.rules; color: Theme.textMuted; font.family: "monospace"; font.pixelSize: 12 }
    }
}
