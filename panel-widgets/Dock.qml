// ElTo dock (CONCEPT until approved). Logic only: pinned apps (from the theme overlay), running windows,
// pin/unpin, launching, and which variant draws it. The variant comes from options.dock and is resolved
// through DockStyle.qml: island draws DockWindow.qml, bar draws DockBar.qml, anything unknown or still a
// concept falls back to island. Each *Blur.qml file is the same variant plus a compositor blur request.
// See DOCK-VARIANTS.md.
import Quickshell
import Quickshell.Io
import QtQuick

Scope {
    id: root
    readonly property var dk: Theme.dockT
    // icon folder for the pinned glyphs: "lucide" (white line glyphs, tinted) or a vendored multi-colour set
    // under icons/. glyphTint false draws the files as they are. Both are theme keys, so a swap is one line.
    readonly property string glyphDir: root.dk.glyphDir || "lucide"
    readonly property bool glyphTint: root.dk.glyphTint !== false

    // ---- per-world dock identity. Every token below is optional in the theme; a world that omits them draws
    // exactly what the shell drew before they existed. An unknown value falls back to the default, never to a
    // broken dock, the same way an unknown options.dock falls back to island.
    function pick(v, list, def) { return list.indexOf(v) >= 0 ? v : def }
    // launcher logo: an absolute path, or a path relative to the shell root (icons/launcher/aero.svg)
    function logoSource() {
        var p = root.look.launcherLogo
        if (!p) return ""
        return p.charAt(0) === "/" ? "file://" + p : "file://" + Quickshell.shellPath("../" + p)
    }
    function num(v, def) { return (typeof v === "number" && v > 0) ? Math.round(v) : def }
    readonly property var look: {
        var d = root.dk
        return {
            material: root.pick(d.dockMaterial, ["paper", "flat", "glass", "gloss", "bevel"], "paper"),
            radius: root.num(d.dockRadius, d.radius),
            height: root.num(d.dockHeight, d.height),
            button: root.pick(d.dockButton, ["circle", "rounded", "square"], "circle"),
            launcherMark: root.pick(d.launcherMark, ["none", "dot", "label", "button", "logo"], "none"),
            launcherLabel: typeof d.launcherLabel === "string" ? d.launcherLabel : "ElTo",
            launcherLogo: typeof d.launcherLogo === "string" ? d.launcherLogo : "",
            launcherLogoSize: Math.min(40, root.num(d.launcherLogoSize, 22)),
            clockStyle: root.pick(d.clockStyle, ["text", "pill", "none"], "text"),
            clockPosition: root.pick(d.clockPosition, ["end", "start"], "end"),
            // quiet: Settings and clock, no readouts - for worlds that want a calm dock
            trayStyle: root.pick(d.trayStyle, ["text", "compact", "quiet", "none"], "text"),
            activeIndicator: root.pick(d.activeIndicator, ["pill", "dot", "bar", "none"], "pill"),
            // icon: Windows/macOS-style task buttons. One icon tile per running app (grouped, no text),
            // pinned and running merge onto the pinned tile, a click focuses instead of relaunching,
            // hover shows a title tooltip. pill|button|label keep the older text tasks.
            taskStyle: root.pick(d.taskStyle, ["pill", "button", "label", "icon"], "pill"),
            edge: root.pick(d.edge, ["bottom", "top"], "bottom")
        }
    }
    property string activeApp: ""
    // set by elto-shell so the launcher button can open the app drawer, the same way Notch takes one
    property var drawer: null
    property var openApps: ({})
    property bool blurBroken: false

    // Pinned ids are reverse-DNS on some distros (org.mozilla.firefox) and plain on others (firefox), so an exact
    // byId miss falls back to the last segment of the id, then to the app name. Without this a pinned app that is
    // installed still drops out of the dock and its slot disappears.
    function pinnedEntry(id) {
        var e = DesktopEntries.byId(id)
        if (e) return e
        var short = String(id).toLowerCase().split(".").pop()
        var vals = DesktopEntries.applications.values
        for (var i = 0; i < vals.length; i++) {
            var vid = String(vals[i].id || "").toLowerCase()
            if (vid === short || vid === short + ".desktop" || vid.split(".").pop() === short) return vals[i]
        }
        for (var j = 0; j < vals.length; j++) {
            if (String(vals[j].name || "").toLowerCase() === short) return vals[j]
        }
        return null
    }

    // ---- pinned apps: ids of desktop entries, kept in dock.pinned of the user theme. Entries that are not installed are skipped.
    readonly property var pinnedItems: {
        var n = DesktopEntries.applications.values.length   // re-evaluate when entries finish loading
        var out = []
        var ids = root.dk.pinned || []
        for (var i = 0; i < ids.length; i++) {
            var e = root.pinnedEntry(ids[i])
            if (e) out.push({ id: ids[i], entry: e, glyph: (root.dk.glyphs || {})[ids[i]] || "" })
        }
        return out
    }
    function isPinned(id) { return (root.dk.pinned || []).indexOf(id) >= 0 }
    function pin(id) { if (!isPinned(id)) UserTheme.set("dock", "pinned", (root.dk.pinned || []).concat([id])) }
    function unpin(id) { UserTheme.set("dock", "pinned", (root.dk.pinned || []).filter(x => x !== id)) }
    // one resolver for app ids, shared with the taskbar pills (AppIcons.qml): a window reports an id that is
    // not always the desktop entry id, so an exact lookup misses Trail and friends
    function entryFor(appid) { return AppIcons.entryFor(appid) || DesktopEntries.heuristicLookup(appid) }
    // the icon a window button should draw for an app id; "" means the caller draws its generic glyph
    function iconFor(appid, title) { return AppIcons.iconFor(appid, title) }

    // ---- window <-> app matching for the icon task style and focus-or-launch.
    // entry behind a window, with the title fallback AppIcons keeps for Quickshell-hosted ElTo apps
    function windowEntry(w) {
        var e = AppIcons.entryFor(w.appid)
        if (!e && AppIcons.looksDefault(w.appid)) e = AppIcons.entryForTitle(w.title)
        return e
    }
    function sameEntry(a, b) {
        if (!a || !b) return false
        return AppIcons.normalize(String(a.id)).replace(/\.desktop$/, "") === AppIcons.normalize(String(b.id)).replace(/\.desktop$/, "")
    }
    function pinnedEntryMatch(e) {
        var items = root.pinnedItems
        for (var i = 0; i < items.length; i++) if (root.sameEntry(items[i].entry, e)) return true
        return false
    }
    // every open window that belongs to one pinned slot (raw id/StartupWMClass first, resolved entry after)
    function windowsForPinned(item) {
        var out = []
        if (!root.wl) return out
        var pid = AppIcons.normalize(item.id)
        var pclass = AppIcons.normalize(item.entry.startupClass)
        for (var i = 0; i < root.wl.model.count; i++) {
            var w = root.wl.model.get(i)
            var aid = AppIcons.normalize(w.appid)
            if ((pid !== "" && aid === pid) || (pclass !== "" && aid === pclass)) { out.push(w); continue }
            var e = root.windowEntry(w)
            if (e && root.sameEntry(e, item.entry)) out.push(w)
        }
        return out
    }
    // Windows/macOS taskbar behaviour: clicking a window's button focuses it; clicking the
    // button of the window that already has focus minimizes it (needs the windowlist helper's
    // "minimize" command; on an older helper the line is ignored and the click is a no-op).
    function focusOrMinimize(uuid, isActive) {
        if (isActive) { console.log("ELTODOCK minimize " + uuid); root.wl.minimize(uuid) }
        else root.wl.activate(uuid)
    }
    // Windows/macOS pinned-tile behaviour: running -> focus the window (minimize when it already
    // has focus), otherwise launch
    function activateOrLaunch(item) {
        var ws = root.windowsForPinned(item)
        if (ws.length > 0) {
            var target = ws[0]
            for (var i = 0; i < ws.length; i++) if (ws[i].isActive) { target = ws[i]; break }
            console.log("ELTODOCK focus pinned " + item.id + " (" + ws.length + " window(s))")
            root.focusOrMinimize(target.uuid, target.isActive)
        } else {
            item.entry.execute()
        }
    }
    // right-click menu model for a clicked app id: "Open <name>", the desktop entry's own
    // actions (New Window and friends, at most three), a separator, then Pin/Unpin. The id is
    // the pinned id for a pinned slot, or the resolved desktop entry id for a running app.
    function menuItems(id) {
        var items = []
        var e = root.pinnedEntry(id)
        if (e) {
            items.push({ kind: "open", label: "Open " + String(e.name), bold: true, entry: e, action: null })
            var acts = e.actions || []
            var n = 0
            for (var i = 0; i < acts.length && n < 3; i++) {
                var label = String(acts[i].name || "")
                if (label === "") continue
                items.push({ kind: "action", label: label, bold: false, entry: null, action: acts[i] })
                n++
            }
        }
        items.push({ kind: "sep", label: "", bold: false, entry: null, action: null })
        items.push({ kind: "pin", label: root.isPinned(id) ? "Unpin from taskbar" : "Pin to taskbar", bold: false, entry: null, action: null })
        return items
    }
    // one group per running app whose app is NOT pinned (pinned apps surface on their own tile).
    // Rebuilt in refresh() so bindings re-evaluate whenever the window list changes.
    property var windowGroups: []
    function computeWindowGroups() {
        var out = []
        if (!root.wl) return out
        for (var i = 0; i < root.wl.model.count; i++) {
            var w = root.wl.model.get(i)
            var e = root.windowEntry(w)
            if (e && root.pinnedEntryMatch(e)) continue
            var key = e ? String(e.id) : String(w.appid || w.title || "?")
            var g = null
            for (var j = 0; j < out.length; j++) if (out[j].key === key) { g = out[j]; break }
            if (g === null) {
                g = { key: key, entry: e, appid: w.appid, title: w.title, uuid: w.uuid, isActive: false, count: 0 }
                out.push(g)
            }
            g.count++
            if (w.isActive) { g.isActive = true; g.uuid = w.uuid; g.title = w.title }
            if (g.title === "" && w.title !== "") g.title = w.title
        }
        return out
    }

    WindowList { id: wl; Component.onCompleted: root.wl = wl }
    property var wl: null
    // virtual desktops, for the workspace dots the taskbar styles draw
    DockSpaces { id: spacesModel; Component.onCompleted: root.spaces = spacesModel }
    property var spaces: null
    function refresh() {
        var o = {}, act = ""
        for (var i = 0; i < wl.model.count; i++) {
            var w = wl.model.get(i)
            o[w.appid] = true
            if (w.isActive) act = w.appid
        }
        root.openApps = o; root.activeApp = act
        root.windowGroups = root.computeWindowGroups()
    }
    Connections { target: wl.model; function onCountChanged() { root.refresh() } function onDataChanged() { root.refresh() } }

    // ---- variant: options.dock resolved through the registry, so an unknown or still-concept id always
    // lands on island and the session always has a dock.
    // With Quiet Precision on and no dock chosen in the user theme (the shipped soft-paper default of "island" does not count), the QP dock is the default.
    readonly property string style: (Theme.qpOn && !(Theme.user.options && Theme.user.options.dock)) ? "qp" : DockStyle.resolve(Theme.dockStyle)
    // one log line per resolution, so the dock smoke test can prove which variant was chosen
    Component.onCompleted: { console.log("ELTODOCK variant " + root.style); console.log("ELTODOCK taskbar " + root.taskbarMode) }
    onStyleChanged: console.log("ELTODOCK variant " + root.style)
    // taskbar switch: hidden means no window at all (no paper, no input region, no exclusion zone); the style is kept
    readonly property string taskbarMode: DockStyle.resolveMode(Theme.taskbarMode)
    // The taskbar backend (taskbar/elto-taskbar-backend) writes "waybar" here while Waybar runs; then this dock stays hidden.
    // A missing file or any other value shows the dock, so a failed Waybar never leaves the desktop without a taskbar.
    property string backendState: ""
    FileView {
        id: backendFile
        path: (Quickshell.env("XDG_RUNTIME_DIR") || "/tmp") + "/elto-waybar/active"
        watchChanges: true
        printErrors: false
        onFileChanged: reload()
        onLoaded: root.backendState = text().trim()
        onLoadFailed: root.backendState = ""
    }
    // the file may not exist yet when the shell starts (a watch on a missing file never fires), so poll it every 2 s as well
    Timer { interval: 2000; running: true; repeat: true; onTriggered: backendFile.reload() }
    readonly property bool waybarActive: root.backendState === "waybar"
    onWaybarActiveChanged: console.log("ELTODOCK backend waybar=" + root.waybarActive)
    readonly property bool taskbarShown: root.taskbarMode === "show" && !root.waybarActive
    onTaskbarModeChanged: console.log("ELTODOCK taskbar " + root.taskbarMode)

    Variants {
        model: Quickshell.screens
        Loader {
            id: ld
            required property var modelData
            active: root.taskbarShown
            function load() {
                var blurred = root.dk.blur && !root.blurBroken ? DockStyle.blurFor(root.style) : ""
                ld.setSource(blurred !== "" ? blurred : DockStyle.windowFor(root.style), { dock: root, screen: ld.modelData })
            }
            Component.onCompleted: load()
            Connections { target: Theme; function onDockTChanged() { ld.load() } }
            Connections { target: root; function onStyleChanged() { ld.load() } }
            onStatusChanged: if (status === Loader.Error && !root.blurBroken && root.dk.blur) {
                root.blurBroken = true; console.log("ELTODOCKBLUR unsupported, plain dock"); ld.load() }
        }
    }
}
