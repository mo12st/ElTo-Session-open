// System page: the Windows settings catalogue's Cheap tier, integrated into ElTo Control. One data file (settings-map.json) lists the groups and
// the real KDE settings modules (kcmshell6) behind them. No daemon, no new state. `kcmshell6 --list` runs once: a row whose module is
// not installed is greyed with a note instead of failing, and a module that fails shows its error text on the row's group.
import Quickshell
import Quickshell.Io
import QtQuick

Item {
    id: page
    anchors.fill: parent

    property string lastError: ""
    property var groups: []
    property var available: ({})
    property bool listed: false
    readonly property string lang: I18n.lang

    FileView {
        path: Quickshell.shellPath("settings-map.json")
        blockLoading: true
        onLoaded: { try { page.groups = JSON.parse(text()).groups } catch (e) { console.log("ELTOCONTROL settings-map parse error " + e) } }
    }
    Process {
        command: ["kcmshell6", "--list"]
        running: true
        stdout: StdioCollector {
            onStreamFinished: {
                var a = {}, lines = text.split("\n")
                for (var i = 0; i < lines.length; i++) { var m = lines[i].trim().split(/\s+/)[0]; if (m !== "") a[m] = true }
                page.available = a; page.listed = true
                console.log("ELTOSETTINGS modules listed: " + Object.keys(a).length)
            }
        }
        onExited: code => { if (code !== 0) page.listed = true }
    }
    Process {
        id: run
        stderr: StdioCollector { onStreamFinished: { if (text.trim() !== "") page.lastError = text.trim().split("\n").slice(-2).join(" ") } }
    }
    function open(mod) { page.lastError = ""; run.command = ["kcmshell6", mod]; run.running = true }
    function tr(o) { return o[page.lang] !== undefined ? o[page.lang] : o["en"] }

    Flickable {
        anchors { fill: parent; leftMargin: 28; rightMargin: 28 }
        contentHeight: col.implicitHeight + 24
        clip: true
        Column {
            id: col
            width: parent.width
            spacing: 6
            Repeater {
                model: page.groups
                delegate: Column {
                    id: grp
                    required property var modelData
                    width: col.width
                    spacing: 6
                    Text {
                        topPadding: 10
                        text: page.tr(grp.modelData.label)
                        color: Theme.textMuted; font.family: Theme.sans; font.pixelSize: 12; font.weight: Font.DemiBold
                    }
                    Repeater {
                        model: grp.modelData.items
                        delegate: Rectangle {
                            id: row
                            required property var modelData
                            readonly property bool ok: !page.listed || page.available[modelData.module] === true
                            width: grp.width; height: 52; radius: Theme.radiusCard; color: Theme.surfaceAlt
                            opacity: ok ? 1 : 0.55
                            Column {
                                anchors { left: parent.left; leftMargin: 18; right: btn.left; rightMargin: 12; verticalCenter: parent.verticalCenter }
                                spacing: 2
                                Text { width: parent.width; elide: Text.ElideRight; text: page.tr(row.modelData.label); color: Theme.text; font.family: Theme.sans; font.pixelSize: 14 }
                                Text { width: parent.width; elide: Text.ElideRight; text: row.ok ? page.tr(row.modelData.desc) : I18n.t("notInstalled"); color: Theme.textMuted; font.family: Theme.sans; font.pixelSize: 11 }
                            }
                            Rectangle {
                                id: btn
                                anchors { right: parent.right; rightMargin: 12; verticalCenter: parent.verticalCenter }
                                width: 84; height: 30; radius: Theme.pillR(30); color: ma.containsMouse && row.ok ? Theme.selection : Theme.divider
                                Text { anchors.centerIn: parent; text: I18n.t("open"); color: Theme.text; font.family: Theme.sans; font.pixelSize: 13 }
                                MouseArea { id: ma; anchors.fill: parent; hoverEnabled: true; enabled: row.ok; cursorShape: Qt.PointingHandCursor; onClicked: page.open(row.modelData.module) }
                            }
                        }
                    }
                }
            }
            Text {
                visible: page.lastError !== ""
                width: parent.width; wrapMode: Text.WordWrap
                text: page.lastError
                color: Theme.accent; font.family: Theme.sans; font.pixelSize: 12
            }
        }
    }
}
