// Storage: mounted file systems with used/free bars. Read-only, from `df` (no daemon, one read when the page opens).
import Quickshell.Io
import QtQuick

Item {
    id: page
    anchors.fill: parent
    property var disks: []
    property string err: ""
    Process {
        command: ["sh", "-c", "df -P -B1 -x tmpfs -x devtmpfs -x efivarfs -x squashfs -x overlay 2>/dev/null | tail -n +2"]
        running: true
        stdout: StdioCollector {
            onStreamFinished: {
                var out = [], seen = {}, lines = text.split("\n")
                for (var i = 0; i < lines.length; i++) {
                    var f = lines[i].trim().split(/\s+/)
                    if (f.length < 6) continue
                    if (seen[f[0]]) continue
                    seen[f[0]] = true
                    out.push({ dev: f[0], size: Number(f[1]), used: Number(f[2]), free: Number(f[3]), mount: f.slice(5).join(" ") })
                }
                page.disks = out
                if (out.length === 0) page.err = "No file systems were listed."
            }
        }
    }
    function gb(b) { return (b / 1073741824).toFixed(b >= 10737418240 ? 0 : 1) + " GB" }
    Flickable {
        anchors { fill: parent; leftMargin: 28; rightMargin: 28 }
        contentHeight: col.implicitHeight + 24; clip: true
        Column {
            id: col; width: parent.width; spacing: 10
            Text { visible: page.err !== ""; text: page.err; color: Theme.textMuted; font.family: Theme.sans; font.pixelSize: 14 }
            Repeater {
                model: page.disks
                Rectangle {
                    required property var modelData
                    width: col.width; height: 84; radius: Theme.radiusCard; color: Theme.surface; border.width: 1; border.color: Theme.border
                    Text { x: 16; y: 12; text: modelData.mount; color: Theme.text; font.family: Theme.sans; font.pixelSize: 15; font.weight: Font.DemiBold }
                    Text { x: 16; y: 34; text: modelData.dev; color: Theme.textMuted; font.family: Theme.sans; font.pixelSize: 12 }
                    Text { anchors { right: parent.right; rightMargin: 16; top: parent.top; topMargin: 14 } text: page.gb(modelData.used) + " used of " + page.gb(modelData.size) + "  |  " + page.gb(modelData.free) + " free"; color: Theme.textMuted; font.family: Theme.sans; font.pixelSize: 13 }
                    Rectangle { x: 16; y: 58; width: parent.width - 32; height: 8; radius: 4; color: Theme.divider
                        Rectangle { width: parent.width * Math.min(1, modelData.used / Math.max(1, modelData.size)); height: parent.height; radius: 4; color: Theme.accent } }
                }
            }
        }
    }
}
