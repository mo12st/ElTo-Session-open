// Backup: rsync snapshots to an external disk (rsync, GPL-3.0-or-later, Arch core). The work is done by backup/elto-backup;
// this page only shows its status and runs its commands. Schedule = a systemd user timer. No new daemon. Not encrypted.
import Quickshell
import Quickshell.Io
import QtQuick

Item {
    id: page
    anchors.fill: parent
    readonly property string tool: Quickshell.shellPath("backup/elto-backup")
    property var st: ({})
    property var disks: []
    property var snaps: []
    property string msg: ""
    property bool busy: false
    function refresh() { statusP.running = false; statusP.running = true; diskP.running = false; diskP.running = true; listP.running = false; listP.running = true }
    function run(args, label) { if (page.busy) return; page.busy = true; page.msg = label + "..."; act.command = [page.tool].concat(args); act.running = true }
    Process {
        id: statusP; command: [page.tool, "status"]; running: true
        stdout: StdioCollector { onStreamFinished: { var o = {}; text.split("\n").forEach(function (l) { var i = l.indexOf("="); if (i > 0) o[l.slice(0, i)] = l.slice(i + 1) }); page.st = o } }
    }
    Process {
        id: diskP; command: [page.tool, "disks"]; running: true
        stdout: StdioCollector { onStreamFinished: page.disks = text.split("\n").filter(function (l) { return l.trim() !== "" }).map(function (l) { var f = l.trim().split(/\s+/); return { path: f[0], size: f[2], free: f[3] } }) }
    }
    Process {
        id: listP; command: [page.tool, "list"]; running: true
        stdout: StdioCollector { onStreamFinished: page.snaps = text.split("\n").filter(function (l) { return l.indexOf("|") > 0 }).reverse() }
    }
    Process {
        id: act
        stdout: StdioCollector { onStreamFinished: page.msg = text.trim().split("\n").slice(-1)[0] }
        onExited: { page.busy = false; page.refresh() }
    }
    Flickable {
        anchors { fill: parent; leftMargin: 28; rightMargin: 28 }
        contentHeight: col.implicitHeight + 24; clip: true
        Column {
            id: col; width: parent.width; spacing: 10
            ElRow {
                title: page.st.disk === "connected" ? "Backup disk connected" : (page.st.dest ? "Backup disk not connected" : "No backup disk chosen")
                subtitle: page.st.dest ? (page.st.dest + (page.st.free ? "  \u00b7  " + page.st.free + " free" : "")) : "Plug in an external disk, then choose it below"
            }
            Text { visible: page.st.tool === "missing"; text: "rsync is not installed."; color: Theme.textMuted; font.family: Theme.sans; font.pixelSize: 13 }
            Text { text: "Choose a disk"; color: Theme.text; font.family: Theme.sans; font.pixelSize: 16 }
            Text { visible: page.disks.length === 0; text: "No external disk is mounted."; color: Theme.textMuted; font.family: Theme.sans; font.pixelSize: 13 }
            Repeater {
                model: page.disks
                ElRow {
                    required property var modelData
                    title: modelData.path; subtitle: modelData.size + " total, " + modelData.free + " free"
                    PillBtn { label: "Use this disk"; icon: "shield-check"; onClicked: page.run(["prepare", modelData.path], "Setting up") }
                }
            }
            ElRow {
                title: "Automatic backup"; subtitle: "Runs " + (page.st.schedule || "daily") + " in the background when the disk is connected; keeps the last " + (page.st.keep || "7")
                ElToggle { checked: page.st.timer === "enabled"; enabled: !page.busy && !!page.st.dest; onToggled: page.run(["timer", page.st.timer === "enabled" ? "off" : "on"], "Updating schedule") }
            }
            Row {
                spacing: 10
                PillBtn { label: "Back up now"; icon: "refresh-cw"; primary: true; onClicked: page.run(["run"], "Backing up") }
                PillBtn { label: "Test restore"; icon: "shield-check"; onClicked: page.run(["restore-test"], "Testing restore") }
                PillBtn { label: page.st.schedule === "weekly" ? "Make it daily" : "Make it weekly"; icon: "refresh-cw"; onClicked: page.run(["set", page.st.keep || "7", page.st.schedule === "weekly" ? "daily" : "weekly"], "Saving") }
            }
            Text { visible: page.msg !== ""; width: parent.width; wrapMode: Text.WordWrap; text: page.msg; color: Theme.textMuted; font.family: Theme.sans; font.pixelSize: 13 }
            Text { text: "Backups (newest first)"; color: Theme.text; font.family: Theme.sans; font.pixelSize: 16 }
            Text { visible: page.snaps.length === 0; text: "Nothing backed up yet."; color: Theme.textMuted; font.family: Theme.sans; font.pixelSize: 13 }
            Repeater { model: page.snaps.slice(0, 15); Text { required property string modelData; text: modelData.replace("|", "   "); color: Theme.textMuted; font.family: "monospace"; font.pixelSize: 12 } }
            Text { width: parent.width; wrapMode: Text.WordWrap; text: "Not encrypted. Files are copied to the disk as they are. To get a file back, open the snapshot folder on the disk in the file manager, or run: elto-backup restore SNAPSHOT PATH FOLDER."; color: Theme.textMuted; font.family: Theme.sans; font.pixelSize: 12 }
        }
    }
}
