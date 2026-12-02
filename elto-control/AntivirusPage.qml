// Virus protection: ClamAV (GPL-2.0, Arch extra), on demand only. No clamd and no background scanning by default,
// because the signature database needs about a gigabyte of RAM while loaded (too heavy to keep running on an old PC).
// Scan Downloads runs clamscan as you; infected files move to ~/.local/share/elto/quarantine. Updating signatures asks for the admin password.
import Quickshell
import Quickshell.Io
import QtQuick

Item {
    id: page
    anchors.fill: parent
    readonly property string qdir: Quickshell.env("HOME") + "/.local/share/elto/quarantine"
    property bool installed: false
    property string dbInfo: ""
    property bool scanning: false
    property string result: ""
    property var quarantined: []
    property string err: ""
    function refresh() { st.running = false; st.running = true; ql.running = false; ql.running = true }
    Process {
        id: st
        command: ["sh", "-c", "command -v clamscan >/dev/null && echo INST; ls -l --time-style=long-iso /var/lib/clamav/*.c[vl]d 2>/dev/null | awk '{print $6, $8}' | sed 's#/var/lib/clamav/##'"]
        running: true
        stdout: StdioCollector { onStreamFinished: { page.installed = text.indexOf("INST") >= 0; page.dbInfo = text.replace("INST\n", "").trim() } }
    }
    Process {
        id: ql
        command: ["sh", "-c", "mkdir -p \"" + page.qdir + "\"; ls -1 \"" + page.qdir + "\""]
        running: true
        stdout: StdioCollector { onStreamFinished: page.quarantined = text.split("\n").filter(function (l) { return l !== "" }) }
    }
    Process {
        id: scan
        stdout: StdioCollector { onStreamFinished: page.result = text.trim().split("\n").slice(-12).join("\n") }
        stderr: StdioCollector { onStreamFinished: if (text.trim() !== "") page.err = text.trim().split("\n").slice(-2).join(" ") }
        onExited: { page.scanning = false; page.refresh() }
    }
    Process {
        id: upd
        stdout: StdioCollector { onStreamFinished: page.result = text.trim().split("\n").slice(-6).join("\n") }
        stderr: StdioCollector { onStreamFinished: if (text.trim() !== "") page.err = text.trim().split("\n").slice(-2).join(" ") }
        onExited: { page.scanning = false; page.refresh() }
    }
    Process { id: del; onExited: page.refresh() }
    function scanDir(dir) {
        page.err = ""; page.result = ""; page.scanning = true
        scan.command = ["sh", "-c", "mkdir -p \"" + qdir + "\"; clamscan -r --infected --move=\"" + qdir + "\" \"" + dir + "\" 2>&1"]
        scan.running = true
    }
    function updateDb() {
        page.err = ""; page.result = ""; page.scanning = true
        upd.command = ["sh", "-c", "pkexec /usr/lib/elto/elto-priv-clamav-update 2>&1 || sudo -n /usr/lib/elto/elto-priv-clamav-update 2>&1"]
        upd.running = true
    }
    Flickable {
        anchors { fill: parent; leftMargin: 28; rightMargin: 28 }
        contentHeight: col.implicitHeight + 24; clip: true
        Column {
            id: col; width: parent.width; spacing: 10
            Text { visible: !page.installed; width: parent.width; wrapMode: Text.WordWrap; text: "ClamAV is not installed on this system."; color: Theme.textMuted; font.family: Theme.sans; font.pixelSize: 14 }
            ElRow {
                visible: page.installed
                title: "ClamAV, on demand"; subtitle: page.dbInfo !== "" ? "Signatures: " + page.dbInfo.split("\n")[0] : "No signatures yet. Update them first."
                PillBtn { label: "Update signatures"; icon: "refresh-cw"; enabledBtn: !page.scanning; onClicked: page.updateDb() }
            }
            Row {
                visible: page.installed; spacing: 10
                PillBtn { label: page.scanning ? "Working..." : "Scan Downloads"; icon: "shield-check"; primary: true; enabledBtn: !page.scanning; onClicked: page.scanDir(Quickshell.env("HOME") + "/Downloads") }
                PillBtn { label: "Scan home folder"; icon: "shield-check"; enabledBtn: !page.scanning; onClicked: page.scanDir(Quickshell.env("HOME")) }
            }
            Text { visible: page.err !== ""; width: parent.width; wrapMode: Text.WordWrap; text: page.err; color: Theme.textMuted; font.family: Theme.sans; font.pixelSize: 13 }
            Text { visible: page.result !== ""; width: parent.width; wrapMode: Text.WrapAnywhere; text: page.result; color: Theme.text; font.family: "monospace"; font.pixelSize: 12 }
            Text { text: "Quarantine"; color: Theme.text; font.family: Theme.sans; font.pixelSize: 16 }
            Text { visible: page.quarantined.length === 0; text: "Nothing in quarantine."; color: Theme.textMuted; font.family: Theme.sans; font.pixelSize: 13 }
            Repeater {
                model: page.quarantined
                ElRow {
                    required property string modelData
                    width: col.width; title: modelData
                    PillBtn { label: "Delete"; icon: "x"; onClicked: { del.command = ["rm", "-f", "--", page.qdir + "/" + modelData]; del.running = true } }
                }
            }
        }
    }
}
