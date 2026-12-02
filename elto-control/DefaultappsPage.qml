// Default apps: for each kind of file, the app that opens it now (xdg-mime) and the installed apps that can replace it.
// Reads .desktop files in /usr/share/applications, ~/.local/share/applications and the Flatpak export folders (those apps are labelled "(Flatpak)"); sets with `xdg-mime default`.
import Quickshell.Io
import QtQuick

Item {
    id: page
    anchors.fill: parent
    readonly property var kinds: [
        { mime: "x-scheme-handler/https", label: "Web browser" },
        { mime: "inode/directory", label: "Folders (file manager)" },
        { mime: "text/plain", label: "Text files" },
        { mime: "image/png", label: "Images" },
        { mime: "video/mp4", label: "Video" },
        { mime: "audio/mpeg", label: "Music" },
        { mime: "application/pdf", label: "PDF documents" }
    ]
    property var current: ({})
    property var options: ({})
    property string err: ""
    function load() {
        var script = ""
        for (var i = 0; i < kinds.length; i++) {
            var m = kinds[i].mime
            script += "echo \"CUR " + m + " $(xdg-mime query default " + m + ")\"; for f in /usr/share/applications/*.desktop $HOME/.local/share/applications/*.desktop /var/lib/flatpak/exports/share/applications/*.desktop $HOME/.local/share/flatpak/exports/share/applications/*.desktop; do [ -f \"$f\" ] && grep -q \"^MimeType=.*" + m + "\" \"$f\" && ! grep -q '^NoDisplay=true' \"$f\" && echo \"OPT " + m + " $(basename $f) $(grep -m1 '^Name=' \"$f\" | cut -d= -f2)$(case \"$f\" in *flatpak/exports*) printf ' (Flatpak)';; esac)\"; done; "
        }
        scan.command = ["sh", "-c", script]
        scan.running = true
    }
    Component.onCompleted: load()
    Process {
        id: scan
        stdout: StdioCollector {
            onStreamFinished: {
                var cur = {}, opt = {}, l = text.split("\n")
                for (var i = 0; i < l.length; i++) {
                    var p = l[i].split(" ")
                    if (p[0] === "CUR") cur[p[1]] = p[2] || ""
                    else if (p[0] === "OPT") { if (!opt[p[1]]) opt[p[1]] = []; opt[p[1]].push({ id: p[2], name: p.slice(3).join(" ") }) }
                }
                page.current = cur; page.options = opt
            }
        }
    }
    Process {
        id: setter
        stderr: StdioCollector { onStreamFinished: page.err = text.trim() }
        onExited: page.load()
    }
    Flickable {
        anchors { fill: parent; leftMargin: 28; rightMargin: 28 }
        contentHeight: col.implicitHeight + 24; clip: true
        Column {
            id: col; width: parent.width; spacing: 10
            Text { visible: page.err !== ""; width: parent.width; wrapMode: Text.WordWrap; text: page.err; color: Theme.textMuted; font.family: Theme.sans; font.pixelSize: 13 }
            Repeater {
                model: page.kinds
                Rectangle {
                    id: kcard
                    required property var modelData
                    readonly property var opts: page.options[modelData.mime] || []
                    width: col.width; height: 40 + (opts.length > 0 ? 40 : 28); radius: Theme.radiusCard; color: Theme.surface; border.width: 1; border.color: Theme.border
                    Text { x: 16; y: 10; text: modelData.label; color: Theme.text; font.family: Theme.sans; font.pixelSize: 14; font.weight: Font.DemiBold }
                    Text { anchors { right: parent.right; rightMargin: 16; top: parent.top; topMargin: 11 } text: page.current[modelData.mime] || "not set"; color: Theme.textMuted; font.family: Theme.sans; font.pixelSize: 12 }
                    Flow {
                        x: 16; y: 40; width: parent.width - 32; spacing: 6
                        Text { visible: kcard.opts.length === 0; text: "No installed app declares this type."; color: Theme.textMuted; font.family: Theme.sans; font.pixelSize: 12 }
                        Repeater {
                            model: kcard.opts
                            Rectangle {
                                required property var modelData
                                readonly property bool cur: modelData.id === page.current[kcard.modelData.mime]
                                height: 28; width: nt.implicitWidth + 20; radius: 14
                                color: cur ? Theme.accent : "transparent"; border.width: cur ? 0 : 1; border.color: Theme.divider
                                Text { id: nt; anchors.centerIn: parent; text: modelData.name; color: cur ? Theme.surface : Theme.text; font.family: Theme.sans; font.pixelSize: 12 }
                                MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                                    onClicked: { page.err = ""; setter.command = ["xdg-mime", "default", modelData.id, kcard.modelData.mime]; setter.running = true } }
                            }
                        }
                    }
                }
            }
        }
    }
}
