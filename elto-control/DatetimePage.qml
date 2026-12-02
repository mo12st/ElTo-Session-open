// Date and time: shows the clock, time zone and network time state from `timedatectl`; sets the zone and network time with it.
// timedatectl asks polkit for permission; when that is refused the error is shown, nothing is faked.
import Quickshell.Io
import QtQuick

Item {
    id: page
    anchors.fill: parent
    property string zone: ""
    property string now: ""
    property bool ntp: false
    property string err: ""
    property var zones: []
    property string filter: ""
    function refresh() { show.running = false; show.running = true }
    Process {
        id: show
        command: ["timedatectl", "show", "-p", "Timezone", "-p", "NTP", "-p", "TimeUSec"]
        running: true
        stdout: StdioCollector {
            onStreamFinished: {
                var l = text.split("\n")
                for (var i = 0; i < l.length; i++) {
                    var p = l[i].split("=")
                    if (p[0] === "Timezone") page.zone = p[1]
                    else if (p[0] === "NTP") page.ntp = p[1] === "yes"
                    else if (p[0] === "TimeUSec") page.now = l[i].substring(l[i].indexOf("=") + 1)
                }
            }
        }
    }
    Process {
        command: ["timedatectl", "list-timezones", "--no-pager"]
        running: true
        stdout: StdioCollector { onStreamFinished: page.zones = text.split("\n").filter(function (z) { return z !== "" }) }
    }
    Process {
        id: setter
        stderr: StdioCollector { onStreamFinished: page.err = text.trim().split("\n").slice(-1).join(" ") }
        onExited: page.refresh()
    }
    function run(args) { page.err = ""; setter.command = args; setter.running = true }
    readonly property var shown: {
        var f = page.filter.toLowerCase(), out = []
        for (var i = 0; i < zones.length && out.length < 40; i++) if (f === "" ? true : zones[i].toLowerCase().indexOf(f) >= 0) out.push(zones[i])
        return out
    }
    Column {
        x: 28; y: 4; width: parent.width - 56; spacing: 10
        Text { text: I18n.t("langTitle"); color: Theme.text; font.family: Theme.sans; font.pixelSize: 16 }
        Row { spacing: 8
            PillBtn { label: "English"; icon: "globe"; primary: Settings.language !== "ar_EG" && Settings.language !== "ar"; onClicked: Settings.set("language", "en") }
            PillBtn { label: "\u0627\u0644\u0639\u0631\u0628\u064a\u0629 (\u0645\u0635\u0631)"; icon: "globe"; primary: Settings.language === "ar_EG" || Settings.language === "ar"; onClicked: Settings.set("language", "ar_EG") }
        }
        Text { width: parent.width; wrapMode: Text.WordWrap; text: I18n.t("langNote"); color: Theme.textMuted; font.family: Theme.sans; font.pixelSize: 13 }
        ElRow { title: I18n.t("dtCurrent"); subtitle: page.now; Text { text: page.zone; color: Theme.textMuted; font.family: Theme.sans; font.pixelSize: 14 } }
        ElRow {
            title: I18n.t("dtAuto"); subtitle: I18n.t("dtAutoSub")
            ElToggle { checked: page.ntp; onToggled: page.run(["timedatectl", "set-ntp", page.ntp ? "false" : "true"]) }
        }
        Text { visible: page.err !== ""; width: parent.width; wrapMode: Text.WordWrap; text: I18n.t("dtFail") + page.err; color: Theme.textMuted; font.family: Theme.sans; font.pixelSize: 13 }
        Text { text: I18n.t("dtZone"); color: Theme.text; font.family: Theme.sans; font.pixelSize: 16 }
        Rectangle {
            width: parent.width; height: 36; radius: Theme.radiusCard; color: Theme.surface
            border.width: zin.activeFocus ? 2 : 1; border.color: zin.activeFocus ? Theme.focusRing : Theme.borderStrong
            TextInput { id: zin; anchors { fill: parent; leftMargin: 12; rightMargin: 12 } verticalAlignment: TextInput.AlignVCenter; clip: true
                font.family: Theme.sans; font.pixelSize: 13; color: Theme.text; onTextChanged: page.filter = text
                Text { visible: zin.text === ""; anchors.verticalCenter: parent.verticalCenter; text: I18n.t("dtZoneSearch"); color: Theme.textMuted; font: zin.font } }
        }
        Flow {
            width: parent.width; spacing: 6
            Repeater {
                model: page.shown
                Rectangle {
                    required property string modelData
                    height: 30; width: zt.implicitWidth + 22; radius: 15
                    color: modelData === page.zone ? Theme.accent : "transparent"; border.width: modelData === page.zone ? 0 : 1; border.color: Theme.divider
                    Text { id: zt; anchors.centerIn: parent; text: modelData; color: modelData === page.zone ? Theme.surface : Theme.text; font.family: Theme.sans; font.pixelSize: 12 }
                    MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: page.run(["timedatectl", "set-timezone", modelData]) }
                }
            }
        }
    }
}
