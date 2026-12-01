// Theme singleton: the single source for colors, shapes, fonts and style options. No hex in QML.
// Reads themes/soft-paper/theme.json (shipped default, always loaded) and overlays ~/.config/elto/theme.json
// (or $ELTO_THEME) on top. The user file is watched, so edits restyle the shell live. Missing tokens fall back to the default.
pragma Singleton
import Quickshell
import Quickshell.Io
import QtQuick

Singleton {
    id: root

    property var base: ({})
    property var qpw: ({})
    property var user: ({})
    property var tok: ({})
    readonly property string userPath: Quickshell.env("ELTO_THEME") || (Quickshell.env("HOME") + "/.config/elto/theme.json")

    function section(name) {
        var out = {}, b = root.base[name] || {}, q = root.qpw[name] || {}, u = root.user[name] || {}
        for (var k in b) out[k] = b[k]
        for (var i in q) out[i] = q[i]
        for (var j in u) out[j] = u[j]
        return out
    }
    readonly property var colorsT: section("colors")
    readonly property var rolesT: section("roles")
    readonly property var shapeT: section("shape")
    readonly property var fontsT: section("fonts")
    readonly property var optionsT: section("options")
    readonly property var notchT: section("notch")
    readonly property var dockT: section("dock")
    readonly property var drawerT: section("drawer")
    readonly property var layoutT: section("layout")
    readonly property var barT: section("bar")

    function role(r) { var n = rolesT[r]; return colorsT[n] !== undefined ? colorsT[n] : (colorsT[r] !== undefined ? colorsT[r] : "transparent") }
    function color(name) { return colorsT[name] !== undefined ? colorsT[name] : "transparent" }

    readonly property string name: (user.name || base.name || "")
    // Quiet Precision (themes/quiet-precision/tokens.json): exact design tokens, light and dark. qpOn turns the old role colors into QP colors.
    readonly property bool qpOn: optionsT.qp === "on"
    readonly property bool dark: optionsT.mode === "dark"
    // keep the window frame (Aurorae ElToQP / ElToQPDark) in step with the shell mode; runs once per change, no polling
    Process { id: decoProc }
    function syncDeco() { if (root.qpOn) { decoProc.command = ["elto-deco-theme", root.dark ? "dark" : "light"]; decoProc.running = true } }
    onDarkChanged: root.syncDeco()
    onQpOnChanged: root.syncDeco()
    readonly property var qpC: (tok[dark ? "dark" : "light"] || {})
    function qc(n, fb) { return qpC[n] !== undefined ? qpC[n] : fb }
    readonly property color qpBackground: qc("background", "#F3F4F2")
    readonly property color qpSurface: qc("surface", "#FFFFFF")
    readonly property color qpSurface2: qc("surfaceSecondary", "#E9ECE9")
    readonly property color qpHover: qc("surfaceHover", "#E1E6E2")
    readonly property color qpText: qc("textPrimary", "#202522")
    readonly property color qpTextSecondary: qc("textSecondary", "#68716B")
    readonly property color qpBorder: qc("border", "#D9DEDA")
    readonly property color qpBorderStrong: qc("borderStrong", "#8E968E")
    readonly property color qpAccent: qc("accent", "#356B8C")
    readonly property color qpAccentHover: qc("accentHover", "#285775")
    readonly property color qpFocus: qc("focus", "#397EA8")
    readonly property color qpDanger: qc("danger", "#B74747")
    readonly property var qpType: (tok.type || {})
    readonly property var qpSpacing: (tok.spacing || [2, 4, 8, 12, 16, 24, 32, 48])
    readonly property var qpRadii: (tok.radii || {})
    readonly property var qpMotion: (tok.motion || {})
    readonly property int panelHeight: tok.panelHeight || 40
    function motionMs(n) { var m = qpMotion[n]; return ms(m ? m[0] : 150) }

    readonly property color surface: qpOn ? qpSurface : role("surface")
    readonly property color surfaceAlt: qpOn ? qpSurface2 : role("surfaceAlt")
    readonly property color text: qpOn ? qpText : role("text")
    readonly property color textMuted: qpOn ? qpTextSecondary : role("textMuted")
    readonly property color accent: qpOn ? qpAccent : role("accent")
    readonly property color selection: qpOn ? qpHover : role("selection")
    readonly property color divider: qpOn ? qpBorder : role("divider")
    readonly property color disabled: qpOn ? qpBorderStrong : role("disabled")

    // QP border aliases (SPEC-page-border): 1px border, strong border for inputs at rest, 2px focus ring. Pill radius is 6 in QP.
    readonly property color border: qpOn ? qpBorder : role("divider")
    readonly property color borderStrong: qpOn ? qpBorderStrong : role("disabled")
    readonly property color focusRing: qpOn ? qpFocus : role("accent")
    function pillR(h) { return qpOn ? (qpRadii.r6 !== undefined ? qpRadii.r6 : 6) : h / 2 }
    readonly property int radiusWindow: shapeT.radiusWindow !== undefined ? shapeT.radiusWindow : 10
    readonly property int radiusCard: shapeT.radiusCard !== undefined ? shapeT.radiusCard : 8
    readonly property real shadowAlpha: shapeT.shadowAlpha !== undefined ? shapeT.shadowAlpha : 0
    readonly property int shadowBlur: shapeT.shadowBlur !== undefined ? shapeT.shadowBlur : 0
    readonly property int shadowOffsetY: shapeT.shadowOffsetY !== undefined ? shapeT.shadowOffsetY : 0

    readonly property string serif: fontsT.serif !== undefined ? fontsT.serif : ""
    readonly property string serifItalic: fontsT.serifItalic !== undefined ? fontsT.serifItalic : ""
    readonly property string sans: fontsT.sans !== undefined ? fontsT.sans : ""
    readonly property string mono: fontsT.mono !== undefined ? fontsT.mono : ""

    readonly property string dockStyle: optionsT.dock !== undefined ? optionsT.dock : ""
    // options.taskbarMode: "show" | "hidden". Raw value; Dock.qml resolves it through DockStyle (unknown warns once, falls back to show).
    readonly property string taskbarMode: optionsT.taskbarMode !== undefined ? optionsT.taskbarMode : "show"
    // width a top-edge taskbar leaves free in the middle for the notch: widest notch (236) + 12 clear each side.
    // Only reserved while the notch is always shown; hidden and auto-hide notches reserve nothing.
    readonly property int notchBand: Theme.notchMode === "show" ? 260 : 0
    // The shipped Quiet Precision wallpapers come as a light/dark pair: pick the one that matches the mode.
    readonly property string wallpaper: {
        var w = optionsT.wallpaper !== undefined ? optionsT.wallpaper : ""
        var m = /^(qp-(?:desktop|lock|greeter))-(?:light|dark)\.svg$/.exec(w)
        return m ? m[1] + (root.dark ? "-dark" : "-light") + ".svg" : w
    }
    // options.wallpaperAudio (true to play a video/engine wallpaper's sound). Default muted.
    readonly property bool wallpaperAudio: optionsT.wallpaperAudio === true
    // Notch modes (world.json options.notchMode / notchAutoHideMs / notchRespectFullscreen). Unknown values fall back.
    readonly property string notchMode: ["show", "hidden", "auto-hide"].indexOf(optionsT.notchMode) >= 0 ? optionsT.notchMode : "show"
    readonly property int notchAutoHideMs: (typeof optionsT.notchAutoHideMs === "number" && optionsT.notchAutoHideMs >= 0 && optionsT.notchAutoHideMs <= 10000) ? Math.round(optionsT.notchAutoHideMs) : 400
    readonly property bool notchRespectFullscreen: optionsT.notchRespectFullscreen === true
    // Pill top bar (Step 3): on only when the world asks for layout.bar "top-bar" AND bar.style "pill".
    // Anything else keeps the bar the session already has. Colors are names from the world's colors table.
    readonly property bool topBarOn: layoutT.bar === "top-bar" && barT.style === "pill"
    readonly property color barPillBorder: barT.pillBorder !== undefined && colorsT[barT.pillBorder] !== undefined ? colorsT[barT.pillBorder] : accent
    readonly property color barPillText: barT.pillText !== undefined && colorsT[barT.pillText] !== undefined ? colorsT[barT.pillText] : text
    readonly property real barPillFill: (typeof barT.pillFill === "number" && barT.pillFill >= 0 && barT.pillFill <= 1) ? barT.pillFill : 0.84
    readonly property int barPillHeight: (typeof barT.pillHeight === "number" && barT.pillHeight >= 20 && barT.pillHeight <= 40) ? Math.round(barT.pillHeight) : 28
    readonly property bool barRespectFullscreen: optionsT.barRespectFullscreen !== false
    // Step 4: desktop monitor card, off unless the world turns it on (options.monitorCard "on"). Graph colors are
    // optional world colors monitorCpu / monitorMem / monitorNet / monitorDisk; absent ones use the accent.
    readonly property bool monitorCard: optionsT.monitorCard === "on"
    function monitorColor(name) { return colorsT[name] !== undefined ? colorsT[name] : accent }
    readonly property bool motion: optionsT.motion !== "off"
    function ms(v) { return motion ? v : 0 }

    FileView {
        path: Quickshell.shellPath("../themes/soft-paper/theme.json")
        blockLoading: true
        onLoaded: { try { root.base = JSON.parse(text()) } catch (e) { console.log("ELTOTHEME base parse error " + e) } }
    }
    FileView {
        path: Quickshell.shellPath("../themes/quiet-precision/tokens.json")
        blockLoading: true
        onLoaded: { try { root.tok = JSON.parse(text()) } catch (e) { console.log("ELTOTHEME tokens parse error " + e) } }
    }
    FileView {
        path: Quickshell.shellPath("../themes/quiet-precision/theme.json")
        blockLoading: true
        onLoaded: { try { root.qpw = JSON.parse(text()) } catch (e) { console.log("ELTOTHEME qp parse error " + e) } }
    }
    FileView {
        path: root.userPath
        blockLoading: true
        watchChanges: true
        onFileChanged: reload()
        onLoaded: { try { root.user = JSON.parse(text()); console.log("ELTOTHEME user theme loaded: " + root.name) } catch (e) { console.log("ELTOTHEME user parse error " + e) } }
        onLoadFailed: root.user = ({})
    }
}
