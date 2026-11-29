// System numbers (CPU, memory, network, disk, uptime) from elto-sysstats.py, one JSON line per second.
// The helper only runs while `enabled` is true, so with no pill and no card nothing runs and nothing is read.
// History for the graphs is a 60 sample ring in memory only. A value the helper could not read stays null and
// the formatters show "n/a".
import Quickshell
import Quickshell.Io
import QtQuick

Item {
    id: root
    property bool enabled: false
    property string helper: Quickshell.env("ELTO_SYSSTATS") || Quickshell.shellPath("elto-sysstats.py")

    property bool ready: false
    property var d: ({})
    property var cpuHist: []
    property var memHist: []
    property var netHist: []
    property var diskHist: []

    function push(arr, v) {
        var a = arr.slice(-59)
        a.push(v === null || v === undefined ? 0 : v)
        return a
    }
    function handle(line) {
        var m
        try { m = JSON.parse(line) } catch (e) { return }
        d = m
        cpuHist = push(cpuHist, m.cpu)
        memHist = push(memHist, m.memPct)
        netHist = push(netHist, m.netDown)
        diskHist = push(diskHist, (m.diskRead || 0) + (m.diskWrite || 0))
        ready = true
    }
    onEnabledChanged: if (!enabled) { ready = false; cpuHist = []; memHist = []; netHist = []; diskHist = [] }

    function pct(v) { return v === null || v === undefined ? "n/a" : Math.round(v) + "%" }
    function rate(b) {
        if (b === null || b === undefined) return "n/a"
        if (b < 1000) return Math.round(b) + " B/s"
        if (b < 1000000) return (b / 1000).toFixed(b < 10000 ? 1 : 0) + " KB/s"
        return (b / 1000000).toFixed(1) + " MB/s"
    }
    function gb(b) { return b === null || b === undefined ? "n/a" : (b / 1073741824).toFixed(1) + " GB" }
    function up(s) {
        if (s === null || s === undefined) return "n/a"
        var m = Math.floor(s / 60), h = Math.floor(m / 60), dd = Math.floor(h / 24)
        if (dd > 0) return dd + "d " + (h % 24) + "h"
        if (h > 0) return h + "h " + (m % 60) + "m"
        return m + "m"
    }

    Process {
        command: ["python3", root.helper]
        running: root.enabled
        stdout: SplitParser { onRead: line => root.handle(line) }
    }
}
