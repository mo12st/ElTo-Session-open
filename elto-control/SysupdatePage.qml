// Safe Update Center. Full-system updates only (pacman -Syu); there is no "update one package" and no bare -Sy.
// 1) Arch news is read first. Unread news blocks the Update button until the user taps "I read the news".
// 2) Pending list comes from checkupdates (pacman-contrib), which uses a temporary db and never half-syncs.
// 3) Update opens a terminal that runs pkexec pacman -Syu, so the user sees every prompt.
// 4) After an update, leftover config files (.pacnew/.pacsave) are listed with Diff / Keep mine / Use new (backup kept).
// Helper: elto-update (read-only as the user; writes only via pkexec). Status: UNVERIFIED on a real VM until a screenshot says otherwise.
import Quickshell
import Quickshell.Io
import QtQuick

Item {
    id: page
    anchors.fill: parent
    readonly property string helper: "/opt/elto-session/elto-control/elto-update"
    property var pending: []
    property bool checking: true
    property string checkErr: ""
    property var news: ({ ok: true, unread: 0, items: [] })
    property bool newsRead: false
    property var pacnew: []
    property string diffText: ""
    property string diffFile: ""
    property var history: []
    readonly property bool blocked: news.unread > 0 && !newsRead
    function refresh() { pend.running = false; pend.running = true; nw.running = false; nw.running = true; pn.running = false; pn.running = true }
    Component.onCompleted: refresh()
    Process {
        id: pend
        command: [page.helper, "pending"]
        stdout: StdioCollector { onStreamFinished: { page.pending = text.split("\n").filter(function (l) { return l.trim() !== "" }); page.checking = false } }
        stderr: StdioCollector { onStreamFinished: page.checkErr = text.trim() }
    }
    Process {
        id: nw
        command: [page.helper, "news", "6"]
        stdout: StdioCollector { onStreamFinished: { try { page.news = JSON.parse(text) } catch (e) { page.news = ({ ok: false, error: "No answer", unread: 0, items: [] }) } } }
    }
    Process {
        id: pn
        command: [page.helper, "pacnew"]
        stdout: StdioCollector { onStreamFinished: { try { page.pacnew = JSON.parse(text) } catch (e) { page.pacnew = [] } } }
    }
    Process {
        id: hist
        command: ["sh", "-c", "grep -a ' upgraded \\| installed ' /var/log/pacman.log 2>/dev/null | tail -20 | tac"]
        running: true
        stdout: StdioCollector { onStreamFinished: page.history = text.split("\n").filter(function (l) { return l.trim() !== "" }) }
    }
    Process { id: mark; command: [page.helper, "mark"]; onExited: { page.newsRead = true } }
    Process { id: opener }
    Process {
        id: term
        onExited: page.refresh()
    }
    Process {
        id: df
        stdout: StdioCollector { onStreamFinished: page.diffText = text.split("\n").slice(0, 60).join("\n") }
    }
    Process { id: act; onExited: { page.diffText = ""; page.refresh() } }
    function runUpdate() {
        // Full upgrade, interactive, in a terminal. foot first (light), then konsole, then xterm.
        term.command = ["sh", "-c", "C='pkexec /usr/lib/elto/elto-priv-update; echo; echo Done. Press Enter.; read x'; foot -e sh -c \"$C\" || konsole -e sh -c \"$C\" || xterm -e sh -c \"$C\""]
        term.running = true
    }
    function showDiff(f) { page.diffFile = f; df.command = [page.helper, "diff", f]; df.running = true }
    function resolve(verb, f) { act.command = ["pkexec", page.helper, verb, f]; act.running = true }

    Flickable {
        anchors { fill: parent; leftMargin: 28; rightMargin: 28 }
        contentHeight: col.implicitHeight + 24; clip: true
        Column {
            id: col; width: parent.width; spacing: 10

            Text { text: I18n.t("upNews"); color: Theme.text; font.family: Theme.sans; font.pixelSize: 16 }
            Text { visible: !page.news.ok; width: parent.width; wrapMode: Text.WordWrap; text: page.news.error ? page.news.error + I18n.t("upNewsErrTail") : ""; color: Theme.textMuted; font.family: Theme.sans; font.pixelSize: 13 }
            Repeater {
                model: page.news.items
                ElRow {
                    required property var modelData
                    width: col.width
                    title: (modelData.new ? I18n.t("upNewTag") : "") + modelData.title
                    subtitle: modelData.date
                    PillBtn { label: I18n.t("upOpen"); icon: "globe"; onClicked: { opener.command = ["xdg-open", modelData.link]; opener.running = true } }
                }
            }
            ElRow {
                visible: page.news.unread > 0 && !page.newsRead
                title: I18n.t("upUnread", { n: page.news.unread })
                subtitle: I18n.t("upNewsSub")
                PillBtn { label: I18n.t("upReadNews"); icon: "shield-check"; onClicked: mark.running = true }
            }

            ElRow {
                title: page.checking ? I18n.t("upChecking") : (page.pending.length === 0 ? I18n.t("upNone") : I18n.t("upWaiting", { n: page.pending.length }))
                subtitle: page.checkErr !== "" ? page.checkErr : I18n.t("upWholeSub")
                PillBtn { label: I18n.t("upCheckAgain"); icon: "refresh-cw"; onClicked: { page.checking = true; page.refresh() } }
                PillBtn { label: page.blocked ? I18n.t("upReadNewsFirst") : I18n.t("upWhole"); icon: "refresh-cw"; primary: true
                    enabledBtn: !page.blocked && page.pending.length > 0; onClicked: page.runUpdate() }
            }
            Repeater { model: page.pending.slice(0, 15); Text { required property string modelData; text: modelData; color: Theme.textMuted; font.family: Theme.sans; font.pixelSize: 12 } }

            Text { visible: page.pacnew.length > 0; text: I18n.t("upPacnew"); color: Theme.text; font.family: Theme.sans; font.pixelSize: 16 }
            Repeater {
                model: page.pacnew
                ElRow {
                    required property var modelData
                    width: col.width
                    title: modelData.file; subtitle: modelData.kind === "pacnew" ? I18n.t("upPacnewNew") : I18n.t("upPacsaveOld")
                    visible: modelData.kind === "pacnew"
                    PillBtn { label: I18n.t("upDiff"); icon: "search"; onClicked: page.showDiff(modelData.file) }
                    PillBtn { label: I18n.t("upKeepMine"); icon: "shield-check"; onClicked: page.resolve("keep", modelData.file) }
                    PillBtn { label: I18n.t("upUseNew"); icon: "refresh-cw"; onClicked: page.resolve("use", modelData.file) }
                }
            }
            Text { visible: page.diffText !== ""; width: parent.width; wrapMode: Text.WrapAnywhere; text: page.diffText; color: Theme.text; font.family: "monospace"; font.pixelSize: 12 }
            Text { visible: page.diffText !== ""; width: parent.width; wrapMode: Text.WordWrap; text: I18n.t("upUseNewNote"); color: Theme.textMuted; font.family: Theme.sans; font.pixelSize: 12 }

            Text { text: I18n.t("upHistory"); color: Theme.text; font.family: Theme.sans; font.pixelSize: 16 }
            Text { visible: page.history.length === 0; text: I18n.t("upHistEmpty"); color: Theme.textMuted; font.family: Theme.sans; font.pixelSize: 13 }
            Repeater { model: page.history; Text { required property string modelData; width: col.width; elide: Text.ElideRight; text: modelData; color: Theme.textMuted; font.family: Theme.sans; font.pixelSize: 12 } }
        }
    }
}
