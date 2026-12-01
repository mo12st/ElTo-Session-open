// Virtual desktops for the taskbar styles, read from KWin over D-Bus by dock-desktops.py.
// KWin publishes them at org.kde.KWin /VirtualDesktopManager (count, current, desktops) and Quickshell
// has no D-Bus property binding, so the helper prints one record per line and this file turns that into
// a model. One long-lived `dock-desktops.py watch` process prints a snapshot per KWin signal (no polling).
// KWin not answering leaves count at 0 and the dots simply do not draw; the watcher is retried every 10 s
// only while it is not running.
import Quickshell
import Quickshell.Io
import QtQuick

Item {
    id: root
    // python3 is already a session dependency: the Themes page runs theme-tool.py the same way
    property string helper: Quickshell.env("ELTO_DESKTOPS") || Quickshell.shellPath("dock-desktops.py")
    property bool enabled: true
    property int retryMs: 10000

    readonly property var names: _names
    readonly property var ids: _ids
    readonly property int count: _names.length
    readonly property int currentIndex: _index
    readonly property string currentName: (_index >= 0 && _index < _names.length) ? _names[_index] : ""

    property var _names: []
    property var _ids: []
    property int _index: -1
    property var _lines: []

    onCountChanged: console.log("ELTODOCKSPACE " + count + " desktops, at " + (_index + 1))

    function switchTo(i) {
        if (i < 0 || i >= _ids.length) return
        sw.command = ["python3", root.helper, "switch", String(i + 1)]
        sw.running = true
    }

    function commit() {
        var names = [], ids = [], current = "", ok = false
        for (var i = 0; i < _lines.length; i++) {
            var p = _lines[i].split(" ")
            if (p[0] === "count") ok = true
            else if (p[0] === "current") current = p.slice(1).join(" ")
            else if (p[0] === "desktop" && p.length >= 4) { ids.push(p[2]); names.push(p.slice(3).join(" ")) }
        }
        _lines = []
        if (!ok) { _names = []; _ids = []; _index = -1; return }
        _names = names
        _ids = ids
        var at = ids.indexOf(current)
        if (at >= 0) _index = at
        else _index = (current !== "" && !isNaN(parseInt(current))) ? parseInt(current) - 1 : -1
    }

    Process {
        id: probe
        running: root.enabled
        command: ["python3", root.helper, "watch"]
        stdout: SplitParser {
            onRead: line => { if (line === "end") root.commit(); else root._lines.push(line) }
        }
        onExited: { root._lines = []; if (root.enabled) retry.restart() }
    }
    Process {
        id: sw
        command: ["python3", root.helper, "switch", "1"]
    }
    // restart the watcher only after it died (KWin not up yet, or restarted)
    Timer { id: retry; interval: root.retryMs; onTriggered: if (root.enabled && !probe.running) probe.running = true }
}
