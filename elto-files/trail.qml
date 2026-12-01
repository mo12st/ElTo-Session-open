//@ pragma AppId trail
// SPDX-FileCopyrightText: 2026 mo12st
// SPDX-License-Identifier: GPL-3.0-or-later
// Trail: ElTo file browser (v1) and the "This computer" page, as standalone Quickshell windows.
// Run: quickshell -p elto-files/trail.qml
// Start page: TRAIL_START=computer (This computer page) | an absolute folder path | (unset: home folder).
// Scope: browse, open (gio open), sidebar, breadcrumb, back/forward, drive cards with Eject,
// and file operations: copy, cut/paste (move), rename, new folder, move to Trash with a confirm
// (gio trash; no permanent delete). Some parts are adapted from KDE Dolphin; see LICENSE and NOTICE.
// Theme: every colour, radius and font comes from the ElTo theme tokens (themes/soft-paper/theme.json + the user overlay
// ~/.config/elto/theme.json, watched, so a theme or world switch restyles Trail live). No hex in the QML.
import Quickshell
import Quickshell.Io
import QtQuick

ShellRoot {
    id: app

    readonly property string home: Quickshell.env("HOME")
    readonly property string helper: Quickshell.shellPath("trail-helper.py")
    readonly property string start: Quickshell.env("TRAIL_START") || ""
    property bool trailVisible: true
    property string trailGoto: start.indexOf("/") === 0 ? start : home
    property int gotoSerial: 0
    property var drives: []
    property var counts: ({})

    // ---- theme (same merge as welcome/welcome.qml) ----
    QtObject {
        id: th
        property var base: ({})
        property var user: ({})
        property var qpw: ({})   // themes/quiet-precision/theme.json: the shipped default look, over soft-paper
        property var tok: ({})   // themes/quiet-precision/tokens.json
        function section(name) {
            var out = {}, b = base[name] || {}, q = qpw[name] || {}, u = user[name] || {}
            for (var k in b) out[k] = b[k]
            for (var i in q) out[i] = q[i]
            for (var j in u) out[j] = u[j]
            return out
        }
        readonly property var colors: section("colors")
        readonly property var roles: section("roles")
        readonly property var shapeT: section("shape")
        readonly property var fonts: section("fonts")
        readonly property var options: section("options")
        function role(r) { var n = roles[r]; return colors[n] !== undefined ? colors[n] : (colors[r] !== undefined ? colors[r] : "transparent") }
        readonly property bool qpOn: options.qp === "on"
        readonly property bool qpDark: qpOn && qc("surface", "#FFFFFF").hslLightness < 0.5
        readonly property var qpC: (tok[options.mode === "dark" ? "dark" : "light"] || {})
        function qc(n, fb) { return qpC[n] !== undefined ? qpC[n] : fb }
        readonly property color surface: qpOn ? qc("surface", "#FFFFFF") : role("surface")
        readonly property color surfaceAlt: qpOn ? qc("surfaceSecondary", "#E9ECE9") : role("surfaceAlt")
        readonly property color text: qpOn ? qc("textPrimary", "#202522") : role("text")
        readonly property color textMuted: qpOn ? qc("textSecondary", "#68716B") : role("textMuted")
        readonly property color accent: qpOn ? qc("accent", "#356B8C") : role("accent")
        readonly property color selection: qpOn ? qc("surfaceHover", "#E1E6E2") : role("selection")
        readonly property color divider: qpOn ? qc("border", "#D9DEDA") : role("divider")
        // Error/danger text (soft-paper's rust); falls back to accent so it is always visible.
        readonly property color danger: colors.rust !== undefined ? colors.rust : accent
        readonly property int radiusWindow: shapeT.radiusWindow !== undefined ? shapeT.radiusWindow : 22
        // Readable colour on top of `selection`, derived from the selection luminance (no schema token for it yet).
        function lum(c) { return c.r * 0.299 + c.g * 0.587 + c.b * 0.114 }
        function onSel() { return lum(selection) < 0.5 ? Qt.lighter(surface, 1.8) : text }
        // Folder colour for era folder art: the world colour named folder, else the accent.
        readonly property color folderYellow: colors.folder !== undefined ? colors.folder : accent
        // garden-tab folder art (Night Garden): dark body, teal edge, amber tab dot. Each falls
        // back to a generic role so the style still draws on a world without those colours.
        readonly property color gardenEdge: colors.folder !== undefined ? colors.folder : (colors.teal !== undefined ? colors.teal : accent)
        readonly property color gardenTab: colors.nightAlt !== undefined ? colors.nightAlt : surfaceAlt
        readonly property color gardenFront: colors.night !== undefined ? colors.night : surface
        readonly property color gardenDot: colors.marigold !== undefined ? colors.marigold : folderYellow
        // Glossy band colours for band-style worlds, derived from the selection hue.
        readonly property color bandTop: Qt.hsla(selection.hslHue, Math.min(1, selection.hslSaturation * 1.3), 0.52, 1)
        readonly property color bandBottom: Qt.hsla(selection.hslHue, Math.min(1, selection.hslSaturation * 1.3), 0.34, 1)
        readonly property color disabled: role("disabled")
        readonly property int radiusPill: shapeT.radiusPill !== undefined ? shapeT.radiusPill : 999
        readonly property int radiusCard: shapeT.radiusCard !== undefined ? shapeT.radiusCard : 14
        // Optional structural tokens (all in `shape`, so world apply carries them). Defaults keep the soft-paper look.
        readonly property int bevel: typeof shapeT.bevel === "number" ? Math.max(0, Math.min(3, Math.round(shapeT.bevel))) : 0
        readonly property bool glass: shapeT.glass === true || (typeof shapeT.glass === "number" && shapeT.glass > 0)
        readonly property bool gloss: shapeT.bevel === "rounded-gloss"
        readonly property real surfaceAlpha: typeof shapeT.surfaceAlpha === "number" ? Math.max(0.3, Math.min(1, shapeT.surfaceAlpha)) : 1
        readonly property string folderArt: qpOn ? "bigsur" : ["manila", "flat", "outline", "glass", "classic95", "aero", "luna", "chrome", "garden-tab"].indexOf(shapeT.folderArt) >= 0 ? shapeT.folderArt : (cardKey === "band" ? "luna" : "manila")
        // Accepts the world file vocabulary "gloss-band" as well as the internal name "band".
        readonly property string cardKey: shapeT.cardArt === "gloss-band" ? "band" : (shapeT.cardArt || "")
        readonly property string cardArt: ["paper", "w95", "vapor", "aero", "pearl", "chrome", "term", "plain", "band"].indexOf(cardKey) >= 0 ? cardKey
            : ({ classic95: "w95", aero: "aero", luna: "pearl", chrome: "chrome" })[folderArt] || (folderArt === "outline" ? (iconArt === "ascii" ? "term" : "plain") : "paper")
        readonly property string pageKey: shapeT.pageLayout === "desktop-icons" ? "desktop" : (shapeT.pageLayout || "")
        readonly property string pageLayout: ["cards", "grid", "rows", "tiles", "gauge", "table", "columns", "windows", "desktop"].indexOf(pageKey) >= 0 ? pageKey
            : ({ band: "desktop", w95: "grid", vapor: "windows", aero: "rows", pearl: "tiles", chrome: "gauge", term: "table", plain: "columns" })[cardArt] || "cards"
        readonly property string folderView: qpOn ? "icons" : ["icons", "list", "details", "content", "tiles", "cards", "ls", "names"].indexOf(shapeT.folderView) >= 0 ? shapeT.folderView
            : ({ band: "tiles", w95: "list", vapor: "details", aero: "content", pearl: "tiles", chrome: "cards", term: "ls", plain: "names" })[cardArt] || "icons"
        readonly property string iconArt: qpOn ? "line" : ["line", "thin", "bold", "pixel", "gloss", "ascii"].indexOf(shapeT.iconArt) >= 0 ? shapeT.iconArt : (cardKey === "band" ? "gloss" : "line")
        readonly property string mono: fonts.mono || "DejaVu Sans Mono"
        readonly property string snailStyle: ["solid", "outline", "pixel", "glass"].indexOf(shapeT.snail) >= 0 ? shapeT.snail : "solid"
        readonly property string serif: fonts.serif || "Noto Serif Display"
        readonly property string sans: fonts.sans || "Noto Sans"
        readonly property bool motion: options.motion !== "off"
        function ms(v) { return motion ? v : 0 }
    }
    FileView {
        path: Quickshell.shellPath("../themes/soft-paper/theme.json")
        blockLoading: true
        onLoaded: { try { th.base = JSON.parse(text()) } catch (e) { console.log("TRAIL base theme parse error " + e) } }
    }
    FileView {
        path: Quickshell.shellPath("../themes/quiet-precision/theme.json")
        blockLoading: true
        onLoaded: { try { th.qpw = JSON.parse(text()) } catch (e) { console.log("TRAIL qp theme parse error " + e) } }
    }
    FileView {
        path: Quickshell.shellPath("../themes/quiet-precision/tokens.json")
        blockLoading: true
        onLoaded: { try { th.tok = JSON.parse(text()) } catch (e) { console.log("TRAIL qp tokens parse error " + e) } }
    }
    FileView {
        path: Quickshell.env("ELTO_THEME") || (Quickshell.env("HOME") + "/.config/elto/theme.json")
        blockLoading: true
        watchChanges: true
        onFileChanged: reload()
        onLoaded: { try { th.user = JSON.parse(text()) } catch (e) { console.log("TRAIL user theme parse error " + e) } }
        onLoadFailed: th.user = ({})
    }
    readonly property var theme: th

    // ---- actions used by both windows ----
    function openPath(p) {            // folder: show in Trail. file: hand to the desktop.
        trailGoto = p; gotoSerial++; trailVisible = true
    }
    function openFile(p) { Quickshell.execDetached(["gio", "open", p]) }
    function refreshDrives() { drivesProc.running = true; refreshCounts() }
    // XDG user folders for the This computer page; falls back to the usual names
    // until the helper answers (or when none exist, like a fresh home).
    property var userDirs: []
    readonly property var userDirsOrDefault: userDirs.length > 0 ? userDirs
        : [{ name: Lang.t("trail.documents", "Documents"), path: home + "/Documents" }, { name: Lang.t("trail.downloads", "Downloads"), path: home + "/Downloads" },
           { name: Lang.t("trail.pictures", "Pictures"), path: home + "/Pictures" }, { name: Lang.t("trail.music", "Music"), path: home + "/Music" },
           { name: Lang.t("trail.videos", "Videos"), path: home + "/Videos" }]
    function refreshCounts() {
        countsProc.command = ["python3", helper, "counts"].concat(userDirsOrDefault.map(function (d) { return d.path }))
        countsProc.running = true
    }
    // Clicking a drive card: mount it first when it is not mounted, like Explorer
    // spins up a removable drive; then open the mount point.
    function clickDrive(d) {
        if (d.mount && d.mount !== "") { openPath(d.mount); return }
        if (d.dev) { mountProc.command = ["python3", helper, "ops", "mount", d.dev]; mountProc.running = true }
    }
    function eject(dev) { if (dev) { ejectProc.command = ["python3", helper, "eject", dev]; ejectProc.running = true } }
    onTrailVisibleChanged: if (!trailVisible) Qt.quit()

    Process {
        id: drivesProc
        command: ["python3", app.helper, "drives"]
        stdout: StdioCollector { onStreamFinished: { try { app.drives = JSON.parse(text) } catch (e) { console.log("TRAIL drives parse error " + e) } } }
    }
    Process {
        id: countsProc
        stdout: StdioCollector { onStreamFinished: { try { app.counts = JSON.parse(text) } catch (e) { console.log("TRAIL counts parse error " + e) } } }
    }
    Process {
        id: ejectProc
        stdout: StdioCollector { onStreamFinished: app.refreshDrives() }
    }
    Process {
        id: mountProc
        stdout: StdioCollector {
            onStreamFinished: {
                var r
                try { r = JSON.parse(text) } catch (e) { r = { ok: false } }
                app.refreshDrives()
                if (r.ok && r.dest) app.openPath(r.dest)
            }
        }
    }
    Process {
        id: userDirsProc
        command: ["python3", app.helper, "userdirs"]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    var r = JSON.parse(text)
                    if (r.length > 0) { app.userDirs = r; app.refreshCounts() }
                } catch (e) { console.log("TRAIL userdirs parse error " + e) }
            }
        }
        Component.onCompleted: running = true
    }
    Timer { interval: 5000; repeat: true; running: app.trailVisible; onTriggered: app.refreshDrives() }
    Component.onCompleted: refreshDrives()

    // The window is created only after the theme files have loaded, so its first size (QP 1120x640 or 860x540) is right.
    property bool themeReady: false
    Timer { interval: 450; running: true; onTriggered: app.themeReady = true }
    QtObject { id: appRef; property var v: app }   // `app: app` inside the lazy component would read its own property
    LazyLoader { active: app.themeReady; component: TrailWindow { app: appRef.v } }
}
