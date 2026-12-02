//@ pragma AppId elto-snapshots

// ElTo Snapshots — Guardian Phase 3 GUI shell (Quickshell).
// One window, no daemon: every action runs `elto-snapshots` (reads) or
// `pkexec elto-snapshots` (changes) and the window exits when closed.
// The view (SnapshotsView.qml) is pure QtQuick; this file is the backend glue.
import Quickshell
import Quickshell.Io
import QtQuick

ShellRoot {
    id: app

    property var strings: ({})
    property string lang: "en"
    function tr(key) {
        var l = app.strings[app.lang] || {}
        var e = app.strings["en"] || {}
        return l[key] !== undefined ? l[key] : (e[key] !== undefined ? e[key] : key)
    }

    FileView {
        path: Quickshell.shellPath("i18n.json")
        blockLoading: true
        watchChanges: true
        onFileChanged: reload()
        onLoaded: { try { app.strings = JSON.parse(text()) } catch (e) { console.log("ELTO-SNAP i18n parse error " + e) } }
    }
    // language follows ElTo Control's setting, same file the shell uses
    FileView {
        path: Quickshell.env("HOME") + "/.config/elto/control.json"
        blockLoading: true
        onLoaded: {
            try {
                var j = JSON.parse(text())
                if (j.language === "ar_EG" || j.language === "ar") app.lang = "ar_EG"
            } catch (e) {}
        }
        onLoadFailed: {}
    }

    FloatingWindow {
        id: win
        title: app.tr("appTitle")
        implicitWidth: 740
        implicitHeight: 560
        minimumSize: Qt.size(560, 440)
        color: "transparent"

        SnapshotsView {
            id: view
            anchors.fill: parent
            tr: app.tr
            onRefreshRequested: app.refresh()
            onCreateRequested: function (desc) { app.createSnapshot(desc) }
            onRollbackRequested: function (num) { app.rollback(num) }
            onRebootRequested: rebootProc.running = true
        }
    }

    function refresh() {
        if (listProc.running) return
        view.busy = true
        view.busyText = tr("busyWorking")
        statusProc.running = true
        listProc.running = true
    }

    function createSnapshot(desc) {
        if (actionProc.running) return
        actionProc.kind = "create"
        actionProc.command = ["pkexec", "/usr/local/bin/elto-snapshots", "create",
                              desc !== "" ? desc : "manual snapshot"]
        actionProc.running = true
        view.busy = true
        view.busyText = tr("busyWorking")
    }

    function rollback(num) {
        if (actionProc.running) return
        actionProc.kind = "rollback"
        actionProc.command = ["pkexec", "/usr/local/bin/elto-snapshots", "rollback", String(num), "--yes"]
        actionProc.running = true
        view.busy = true
        view.busyText = tr("busyWorking")
    }

    Process {
        id: statusProc
        command: ["/usr/local/bin/elto-snapshots", "status", "--kv"]
        stdout: StdioCollector {
            onStreamFinished: {
                var kv = {}
                var lines = this.text.split("\n")
                for (var i = 0; i < lines.length; i++) {
                    var p = lines[i].indexOf("=")
                    if (p > 0) kv[lines[i].slice(0, p)] = lines[i].slice(p + 1).trim()
                }
                if (kv["btrfs"] !== "yes" || kv["config"] !== "yes")
                    view.statusLine = app.tr("statusOff")
                else
                    view.statusLine = (kv["snapshots"] || "0") + " " + app.tr("snapshotsWord")
            }
        }
    }

    Process {
        id: listProc
        command: ["/usr/local/bin/elto-snapshots", "list", "--tsv"]
        stdout: StdioCollector { onStreamFinished: view.applyTsv(this.text, 0) }
        onExited: function (code) { view.busy = false }
    }

    Process {
        id: actionProc
        property string kind: ""
        stderr: StdioCollector { onStreamFinished: actionProc.errText = this.text }
        property string errText: ""
        onExited: function (code) {
            view.busy = false
            if (code === 0) {
                view.notice = ""
                if (kind === "rollback") view.rollbackStaged = true
                app.refresh()
            } else {
                view.notice = errText !== "" ? errText.split("\n")[0] : "exit " + code
            }
        }
    }

    Process {
        id: rebootProc
        command: ["systemctl", "reboot"]
    }

    Component.onCompleted: app.refresh()
}
