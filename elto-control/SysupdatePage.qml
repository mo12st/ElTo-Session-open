// Update and recovery: pending package updates from the local pacman database (`pacman -Qu`, last synced state),
// the latest upgrade history from /var/log/pacman.log, and a button that opens a terminal to run the real update.
// Nothing installs from this window without a terminal and a password prompt.
import Quickshell.Io
import QtQuick

Item {
    id: page
    anchors.fill: parent
    property var pending: []
    property var history: []
    Process {
        command: ["sh", "-c", "pacman -Qu 2>/dev/null | head -200"]
        running: true
        stdout: StdioCollector { onStreamFinished: page.pending = text.split("\n").filter(function (l) { return l.trim() !== "" }) }
    }
    Process {
        command: ["sh", "-c", "grep -a ' upgraded \\| installed ' /var/log/pacman.log 2>/dev/null | tail -30 | tac"]
        running: true
        stdout: StdioCollector { onStreamFinished: page.history = text.split("\n").filter(function (l) { return l.trim() !== "" }) }
    }
    Process { id: term }
    Flickable {
        anchors { fill: parent; leftMargin: 28; rightMargin: 28 }
        contentHeight: col.implicitHeight + 24; clip: true
        Column {
            id: col; width: parent.width; spacing: 10
            ElRow {
                title: page.pending.length === 0 ? "No updates waiting" : page.pending.length + " updates waiting"
                subtitle: "From the last time the package list was synced"
                PillBtn { label: "Update in terminal"; icon: "refresh-cw"; primary: true
                    onClicked: { term.command = ["sh", "-c", "foot -e sh -c 'sudo pacman -Syu; echo; read -p Done' || xterm -e sh -c 'sudo pacman -Syu; read x'"]; term.running = true } }
            }
            Text { visible: page.pending.length > 0; text: "Waiting"; color: Theme.text; font.family: Theme.sans; font.pixelSize: 16 }
            Repeater { model: page.pending.slice(0, 12); Text { required property string modelData; text: modelData; color: Theme.textMuted; font.family: Theme.sans; font.pixelSize: 12 } }
            Text { text: "Update history"; color: Theme.text; font.family: Theme.sans; font.pixelSize: 16 }
            Text { visible: page.history.length === 0; text: "Nothing recorded yet."; color: Theme.textMuted; font.family: Theme.sans; font.pixelSize: 13 }
            Repeater { model: page.history; Text { required property string modelData; width: col.width; elide: Text.ElideRight; text: modelData; color: Theme.textMuted; font.family: Theme.sans; font.pixelSize: 12 } }
        }
    }
}
