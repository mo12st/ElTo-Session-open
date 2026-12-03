// Desktop widgets: a small stack of flat cards on the desktop layer, top left under the panel.
// Built in: clock (on by default), calendar, note. Each is switched in Control > Personalization > Widgets
// (options.widgetClock / widgetCalendar / widgetNote / widgetPlugins in the user theme overlay).
// Plugins: a folder ~/.config/elto/plugins/<id>/ with plugin.json {"name","file","height"} and the QML file it names.
// A plugin is the user's own code, read from their own home only; nothing is downloaded or fetched here.
// Cost: one clock tick per minute while a widget is shown; the plugin scan is one shell run when plugins are switched on.
// Dates follow the shell language: Arabic day and month names in Arabic mode, Western digits, layout never flips.
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import QtQuick
import "hijri.js" as Hijri

Scope {
    id: root

    readonly property bool clockOn: Theme.optionsT.widgetClock !== "off"
    readonly property bool calOn: Theme.optionsT.widgetCalendar === "on"
    readonly property bool noteOn: Theme.optionsT.widgetNote === "on"
    readonly property bool plugOn: Theme.optionsT.widgetPlugins === "on"
    property var plugins: []
    readonly property bool any: clockOn || calOn || noteOn || (plugOn && plugins.length > 0)

    SystemClock { id: clk; precision: SystemClock.Minutes }

    // plugin scan: one line per plugin, "<dir><TAB><plugin.json on one line>"
    Process {
        id: scan
        property var found: []
        command: ["sh", "-c", "for f in \"$HOME\"/.config/elto/plugins/*/plugin.json; do [ -f \"$f\" ] || continue; printf '%s\\t' \"$(dirname \"$f\")\"; tr -d '\\n' < \"$f\"; echo; done"]
        running: root.plugOn
        onRunningChanged: if (running) found = []
        stdout: SplitParser {
            onRead: line => {
                var i = line.indexOf("\t")
                if (i < 1) return
                try {
                    var m = JSON.parse(line.slice(i + 1))
                    var f = String(m.file || "widget.qml")
                    if (!/^[A-Za-z0-9_.-]+\.qml$/.test(f)) return
                    var h = Math.max(60, Math.min(400, Number(m.height) || 120))
                    scan.found = scan.found.concat([{ dir: line.slice(0, i), name: String(m.name || ""), file: f, h: h }])
                } catch (e) { }
            }
        }
        onExited: root.plugins = scan.found
    }

    function longDate(d) {
        if (!Lang.on) return Qt.formatDateTime(d, "dddd, d MMMM")
        return Lang.arDays[d.getDay()] + "، " + d.getDate() + " " + Lang.arMonths[d.getMonth()]
    }

    Variants {
        model: root.any ? Quickshell.screens : []
        PanelWindow {
            id: win
            required property var modelData
            screen: modelData
            WlrLayershell.layer: WlrLayer.Bottom
            WlrLayershell.namespace: "elto-widgets"
            exclusionMode: ExclusionMode.Ignore
            anchors { top: true; left: true }
            margins { top: Theme.qpOn ? Theme.panelHeight + 16 : 16; left: 16 }
            implicitWidth: 300
            implicitHeight: Math.max(1, col.height)
            color: "transparent"
            mask: Region { item: col }

            Column {
                id: col
                width: 300
                spacing: 12

                // ---- clock
                Rectangle {
                    visible: root.clockOn
                    width: parent.width; height: visible ? 128 : 0
                    radius: Theme.radiusCard; color: Theme.surface
                    border.width: 1; border.color: Theme.divider
                    Text {
                        x: 20; y: 12
                        text: Qt.formatDateTime(clk.date, "HH:mm")
                        color: Theme.text; font.family: Theme.sans; font.pixelSize: 56; font.weight: Font.Light
                    }
                    Text {
                        x: 22; y: 82
                        text: root.longDate(clk.date)
                        color: Theme.text; font.family: Theme.sans; font.pixelSize: 15
                    }
                    Text {
                        x: 22; y: 104
                        text: Hijri.format(clk.date, Lang.on)
                        color: Theme.textMuted; font.family: Theme.sans; font.pixelSize: 12
                    }
                    Rectangle { x: 0; y: 0; width: 3; height: parent.height; color: Theme.accent; radius: 1 }
                }

                // ---- calendar: the Egyptian week starts on Saturday
                Rectangle {
                    id: cal
                    visible: root.calOn
                    width: parent.width; height: visible ? 36 + 22 + Math.ceil((first + days) / 7) * 30 + 16 : 0
                    radius: Theme.radiusCard; color: Theme.surface
                    border.width: 1; border.color: Theme.divider
                    readonly property date now: clk.date
                    readonly property int first: (new Date(now.getFullYear(), now.getMonth(), 1).getDay() + 1) % 7
                    readonly property int days: new Date(now.getFullYear(), now.getMonth() + 1, 0).getDate()
                    readonly property var heads: Lang.on ? ["س", "ح", "ن", "ث", "ر", "خ", "ج"] : ["S", "S", "M", "T", "W", "T", "F"]
                    Text {
                        x: 20; y: 12
                        text: (Lang.on ? Lang.arMonths[cal.now.getMonth()] : Qt.formatDateTime(cal.now, "MMMM")) + " " + cal.now.getFullYear()
                        color: Theme.text; font.family: Theme.sans; font.pixelSize: 15; font.weight: Font.Medium
                    }
                    Grid {
                        x: 12; y: 40
                        columns: 7
                        Repeater {
                            model: 7
                            Item {
                                required property int index
                                width: 39; height: 22
                                Text { anchors.centerIn: parent; text: cal.heads[index]; color: Theme.textMuted; font.family: Theme.sans; font.pixelSize: 11 }
                            }
                        }
                        Repeater {
                            model: 42
                            Item {
                                id: cell
                                required property int index
                                readonly property int day: index - cal.first + 1
                                readonly property bool valid: day >= 1 && day <= cal.days
                                readonly property bool today: valid && day === cal.now.getDate()
                                width: 39; height: 30
                                Rectangle { anchors.centerIn: parent; width: 26; height: 26; radius: 13; color: Theme.accent; visible: cell.today }
                                Text {
                                    anchors.centerIn: parent; visible: cell.valid
                                    text: cell.day
                                    color: cell.today ? Theme.surface : Theme.text
                                    font.family: Theme.sans; font.pixelSize: 13
                                }
                            }
                        }
                    }
                }

                // ---- note: plain text from ~/.config/elto/note.txt (edit it in any editor)
                Rectangle {
                    visible: root.noteOn
                    width: parent.width; height: visible ? Math.max(84, noteText.height + 40) : 0
                    radius: Theme.radiusCard; color: Theme.surface
                    border.width: 1; border.color: Theme.divider
                    FileView {
                        id: noteFile
                        path: Quickshell.env("HOME") + "/.config/elto/note.txt"
                        watchChanges: true
                        onFileChanged: reload()
                    }
                    Text {
                        x: 20; y: 12
                        text: Lang.t("widgets.note", "Note")
                        color: Theme.textMuted; font.family: Theme.sans; font.pixelSize: 11; font.capitalization: Font.AllUppercase
                    }
                    Text {
                        id: noteText
                        x: 20; y: 30; width: parent.width - 40
                        wrapMode: Text.Wrap; maximumLineCount: 8; elide: Text.ElideRight
                        text: noteFile.loaded && noteFile.text().trim() !== "" ? noteFile.text().trim() : Lang.t("widgets.noteHint", "Write in ~/.config/elto/note.txt")
                        color: noteFile.loaded && noteFile.text().trim() !== "" ? Theme.text : Theme.textMuted
                        font.family: Theme.sans; font.pixelSize: 14
                    }
                }

                // ---- plugins
                Repeater {
                    model: root.plugOn ? root.plugins : []
                    Rectangle {
                        id: pbox
                        required property var modelData
                        width: col.width; height: modelData.h
                        radius: Theme.radiusCard; color: Theme.surface
                        border.width: 1; border.color: Theme.divider
                        clip: true
                        Loader { anchors.fill: parent; source: "file://" + pbox.modelData.dir + "/" + pbox.modelData.file }
                    }
                }
            }
        }
    }
}
