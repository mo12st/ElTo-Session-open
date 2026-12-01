//@ pragma AppId elto-welcome

// ElTo Welcome (Phase 2, approved design): first-run tour as a standalone Quickshell window (5 pages incl. the Apps step).
// Run: quickshell -p welcome/welcome.qml
// Autostarted once per major version by welcome/elto-welcome-autostart.sh (checks the marker);
// re-openable anytime from the app drawer via welcome/elto-welcome.desktop.
// Writes ${XDG_STATE_HOME:-~/.local/state}/elto/welcome-v1.done when finished or skipped.
//
// Styling reads the same theme files as the shell (themes/soft-paper/theme.json + the user
// overlay ~/.config/elto/theme.json) and merges them the same way. It is inlined here on
// purpose: panel-widgets/Theme.qml is a QML singleton local to its directory and cannot be
// imported across directories without a qmldir file (which belongs to the implementer's track).
// LIcon.qml is a local copy (the panel-widgets one needs the Theme singleton, which does not resolve across directories).
import Quickshell
import Quickshell.Io
import QtQuick

ShellRoot {
    id: app

    // Bump when a new major version should re-show Welcome ("what's new").
    readonly property int welcomeVersion: 1
    readonly property int lastPage: 4
    readonly property string stateDir: Quickshell.env("XDG_STATE_HOME") || (Quickshell.env("HOME") + "/.local/state")
    readonly property string markerPath: stateDir + "/elto/welcome-v" + welcomeVersion + ".done"

    // ---- theme: same merge as panel-widgets/Theme.qml (soft-paper base + user overlay), read-only ----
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
        function role(r) { var n = roles[r]; return colors[n] !== undefined ? colors[n] : (colors[r] !== undefined ? colors[r] : "#f6f1e4") }
        readonly property bool qpOn: options.qp === "on"
        readonly property var qpC: (tok[options.mode === "dark" ? "dark" : "light"] || {})
        function qc(n, fb) { return qpC[n] !== undefined ? qpC[n] : fb }
        readonly property color surface: qpOn ? qc("surface", "#FFFFFF") : role("surface")
        readonly property color surfaceAlt: qpOn ? qc("surfaceSecondary", "#E9ECE9") : role("surfaceAlt")
        readonly property color text: qpOn ? qc("textPrimary", "#202522") : role("text")
        readonly property color textMuted: qpOn ? qc("textSecondary", "#68716B") : role("textMuted")
        readonly property color accent: qpOn ? qc("accent", "#356B8C") : role("accent")
        readonly property color selection: qpOn ? qc("surfaceHover", "#E1E6E2") : role("selection")
        readonly property color divider: qpOn ? qc("border", "#D9DEDA") : role("divider")
        readonly property int radiusWindow: shapeT.radiusWindow !== undefined ? shapeT.radiusWindow : 22
        readonly property int radiusCard: shapeT.radiusCard !== undefined ? shapeT.radiusCard : 14
        readonly property string serif: fonts.serif || "Noto Serif Display"
        readonly property string serifItalic: fonts.serifItalic || "Noto Serif Display Italic"
        readonly property string sans: fonts.sans || "Noto Sans"
        readonly property bool motion: options.motion !== "off"
        function ms(v) { return motion ? v : 0 }
    }
    // ---- language: English is the default; ar_EG (Egyptian Arabic) reads ../i18n/ar_EG.json, missing key falls back to English ----
    QtObject {
        id: lg
        property var ar: ({})
        property string lang: "en"
        readonly property bool on: lang === "ar_EG" || lang === "ar"
        function t(key, en, vars) {
            var s = (on && ar[key] !== undefined) ? ar[key] : en
            if (vars) for (var k in vars) s = s.split("{" + k + "}").join(String(vars[k]))
            return s
        }
    }
    FileView {
        path: Quickshell.env("HOME") + "/.config/elto/control.json"
        watchChanges: true
        onFileChanged: reload()
        onLoaded: { try { lg.lang = JSON.parse(text()).language || "en" } catch (e) { lg.lang = "en" } }
        onLoadFailed: lg.lang = "en"
    }
    FileView {
        path: Quickshell.shellPath("../i18n/ar_EG.json")
        onLoaded: { try { lg.ar = JSON.parse(text()) } catch (e) { lg.ar = ({}) } }
    }
    // ---- app catalog (welcome/apps.json, static, no network to render) ----
    property var cats: []
    property var apps: []
    FileView {
        path: Quickshell.shellPath("apps.json")
        blockLoading: true
        onLoaded: { try { var d = JSON.parse(text()); app.cats = d.categories; app.apps = d.apps } catch (e) { console.log("ELTOWELCOME apps.json parse error " + e) } }
    }
    // support line config (welcome/support.json): the link shows only when a url is set
    property string supportUrl: ""
    FileView {
        path: Quickshell.shellPath("support.json")
        onLoaded: { try { var u = JSON.parse(text()).url; app.supportUrl = (typeof u === "string" && /^https:\/\//.test(u)) ? u : "" } catch (e) { app.supportUrl = "" } }
    }
    FileView {
        path: Quickshell.shellPath("../themes/soft-paper/theme.json")
        blockLoading: true
        onLoaded: { try { th.base = JSON.parse(text()) } catch (e) { console.log("ELTOWELCOME base parse error " + e) } }
    }
    FileView {
        path: Quickshell.shellPath("../themes/quiet-precision/theme.json")
        blockLoading: true
        onLoaded: { try { th.qpw = JSON.parse(text()) } catch (e) { console.log("ELTOWELCOME qp theme parse error " + e) } }
    }
    FileView {
        path: Quickshell.shellPath("../themes/quiet-precision/tokens.json")
        blockLoading: true
        onLoaded: { try { th.tok = JSON.parse(text()) } catch (e) { console.log("ELTOWELCOME qp tokens parse error " + e) } }
    }
    FileView {
        path: Quickshell.env("ELTO_THEME") || (Quickshell.env("HOME") + "/.config/elto/theme.json")
        blockLoading: true
        onLoaded: { try { th.user = JSON.parse(text()) } catch (e) { console.log("ELTOWELCOME user parse error " + e) } }
        onLoadFailed: th.user = ({})
    }

    // ---- app picks / install state ----
    property var picks: ({})          // pkg -> true
    property var installedSet: ({})   // pkg -> true (pacman -Q at page show, plus installed by Welcome)
    property string curCat: "browser"
    property string query: ""
    property bool installing: false
    property string installError: ""
    property var installedNow: []     // installed by Welcome this run
    property var failedNow: []
    property var pendingNow: []
    property bool preselDone: false
    readonly property string rcPath: stateDir + "/elto/apps-install.rc"
    readonly property string logPath: stateDir + "/elto/apps-install.log"

    function pickCount() {
        var n = 0
        for (var k in picks) if (picks[k] && !installedSet[k]) n++
        return n
    }
    function pickList() {
        var out = []
        for (var k in picks) if (picks[k] && !installedSet[k]) out.push(k)
        return out
    }
    function catCount(id) {
        var n = 0
        for (var i = 0; i < apps.length; i++) if (apps[i].cat === id) n++
        return n
    }
    function shown() {
        var q = query.trim().toLowerCase(), out = []
        for (var i = 0; i < apps.length; i++) {
            var a = apps[i]
            if (q === "") { if (a.cat === curCat) out.push(a) }
            else if (a.name.toLowerCase().indexOf(q) >= 0 || a.desc.toLowerCase().indexOf(q) >= 0 || a.pkg.toLowerCase().indexOf(q) >= 0) out.push(a)
        }
        return out
    }
    function catGlyph(c) {
        var m = { browser: "globe", communication: "mail", office: "notebook-pen", media: "play", graphics: "image",
                  dev: "terminal", utilities: "folder", games: "sun", education: "search" }
        return m[c] || "folder"
    }
    function togglePick(pkg) {
        var p = {}
        for (var k in picks) p[k] = picks[k]
        p[pkg] = !p[pkg]
        picks = p
    }
    function initPicks() {
        if (preselDone) return
        preselDone = true
        var p = {}
        for (var i = 0; i < apps.length; i++) if (apps[i].preselect) p[apps[i].pkg] = true
        picks = p
    }

    // installed check: runs each time the Apps page is shown
    Process {
        id: qProc
        stdout: StdioCollector {
            onStreamFinished: {
                var s = {}, lines = text.split("\n")
                for (var i = 0; i < lines.length; i++) if (lines[i].trim() !== "") s[lines[i].trim()] = true
                for (var k in app.installedNow) s[app.installedNow[k]] = true
                app.installedSet = s
            }
        }
    }
    function checkInstalled() {
        var args = ["sh", "-c", "pacman -Q \"$@\" 2>/dev/null | cut -d' ' -f1", "sh"]
        for (var i = 0; i < apps.length; i++) args.push(apps[i].pkg)
        qProc.command = args
        qProc.running = true
    }

    // install: detached (setsid) so pacman survives Welcome exiting; status is polled from a state file
    Process { id: instProc }
    Process {
        id: pollProc
        stdout: StdioCollector {
            onStreamFinished: {
                var lines = text.split("\n")
                var rc = lines[0].trim()
                if (rc === "") return
                var s = {}
                for (var k in app.installedSet) s[k] = true
                if (rc === "0") {
                    var done = app.installedNow.slice()
                    for (var i = 0; i < app.curBatch.length; i++) { s[app.curBatch[i]] = true; done.push(app.curBatch[i]) }
                    app.installedNow = done
                    app.installedSet = s
                    app.installError = ""
                } else {
                    var f = app.failedNow.slice()
                    for (var j = 0; j < app.curBatch.length; j++) f.push(app.curBatch[j])
                    app.failedNow = f
                    var pk = {}
                    for (var q in app.picks) pk[q] = app.picks[q]
                    for (var m = 0; m < app.curBatch.length; m++) pk[app.curBatch[m]] = true   // keep them selected so Retry is one click
                    app.picks = pk
                    var errs = lines.slice(1).filter(l => /error/i.test(l)).map(l => l.replace(/^.*?(error:)/i, "$1").trim())
                    var msg = errs.length > 0 ? errs.join(" ") : lines.slice(1).join(" ").trim()
                    app.installError = msg !== "" ? msg : ("pacman exited with code " + rc)
                }
                app.installing = false
                app.pendingNow = []
                pollTimer.running = false
            }
        }
    }
    property var curBatch: []
    Timer {
        id: pollTimer; interval: 1500; repeat: true
        onTriggered: {
            pollProc.command = ["sh", "-c", "if [ -f \"$1\" ]; then cat \"$1\"; tail -n 4 \"$2\" 2>/dev/null; fi", "sh", app.rcPath, app.logPath]
            pollProc.running = true
        }
    }
    // live ISO session: nothing can be installed here (no password, no package database, nothing persists)
    property bool liveSession: false
    Process {
        id: liveProc
        command: ["sh", "-c", "test -d /run/archiso && echo live"]
        running: true
        stdout: StdioCollector { onStreamFinished: app.liveSession = text.trim() === "live" }
    }
    function installSelected() {
        var list = pickList()
        if (installing || list.length === 0) return
        if (liveSession) { installError = "This is the live session, so apps cannot be added yet. Open Install ElTo from the app drawer first, then add apps on the installed system."; return }
        curBatch = list; installing = true; installError = ""; pendingNow = list
        failedNow = failedNow.filter(x => !list.some(y => y === x))   // a retry clears an earlier failure for the same apps
        var p = {}
        for (var k in picks) if (!list.some(x => x === k)) p[k] = picks[k]
        picks = p
        var script = "d=\"$1\"; shift; mkdir -p \"$d\"; rm -f \"$d/apps-install.rc\"; " +
            "setsid -f nohup sh -c 'd=\"$1\"; shift; pkexec pacman -S --needed --noconfirm \"$@\" > \"$d/apps-install.log\" 2>&1; rc=$?; " +
            "if [ \"$rc\" = 0 ]; then notify-send -a ElTo \"" + lg.t("welcome.apps.done", "Apps installed") + "\" \"" + lg.t("welcome.apps.ready", "Your selected apps are ready in the drawer.") + "\"; " +
            "else notify-send -a ElTo \"" + lg.t("welcome.apps.fail", "Apps could not be installed") + "\" \"" + lg.t("welcome.apps.log", "See ~/.local/state/elto/apps-install.log") + "\"; fi; " +
            "echo \"$rc\" > \"$d/apps-install.rc\"' sh \"$d\" \"$@\" > /dev/null 2>&1"
        var args = ["sh", "-c", script, "sh", stateDir + "/elto"]
        for (var i = 0; i < list.length; i++) args.push(list[i])
        instProc.command = args
        instProc.running = true
        pollTimer.running = true
    }

    // ---- marker write, then quit (same sh -c pattern as panel-widgets/UserTheme.qml) ----
    Process { id: markerProc; onExited: Qt.quit() }
    Process { id: openProc }
    Timer { id: quitGuard; interval: 4000; onTriggered: Qt.quit() } // never trap the user if the write hangs

    function finish() {
        markerProc.command = ["sh", "-c", "mkdir -p \"$1\" && printf '%s\n' \"$2\" > \"$3\"", "sh",
            app.stateDir + "/elto",
            JSON.stringify({ welcomeVersion: app.welcomeVersion, shownAt: new Date().toISOString(),
                             appsInstalled: app.installedNow, appsFailed: app.failedNow, appsPending: app.installing ? app.pendingNow : [] }),
            app.markerPath]
        markerProc.running = true
        quitGuard.running = true
    }

    // opens the Themes store (elto-worlds); falls back to the in-tree manager window when the launcher is not on PATH
    function openWorlds() {
        if (openProc.running) return
        openProc.command = ["sh", "-c", "if command -v elto-worlds >/dev/null 2>&1; then exec elto-worlds; else exec quickshell -p \"$1\"; fi", "sh",
                            Quickshell.shellPath("../elto-worlds/manager/ui/ManagerWindow.qml")]
        openProc.running = true
    }

    FloatingWindow {
        id: win
        title: lg.t("welcome.title", "Welcome to ElTo")
        readonly property real fit: {
            var sc = Quickshell.screens.length > 0 ? Quickshell.screens[0] : null
            if (!sc) return 1
            return Math.max(0.5, Math.min(1, (sc.width - 40) / 920, (sc.height - 80) / 620))
        }
        implicitWidth: Math.round(920 * fit); implicitHeight: Math.round(620 * fit)
        minimumSize: Qt.size(460, 310)
        color: "transparent"

        Item {
            id: fitter
            anchors.fill: parent
            readonly property real k: Math.min(width / 920, height / 620)

        Rectangle {
            id: card
            width: 920; height: 620
            scale: fitter.k; transformOrigin: Item.TopLeft
            x: (fitter.width - 920 * fitter.k) / 2; y: (fitter.height - 620 * fitter.k) / 2
            radius: th.radiusWindow; color: th.surface; clip: true
            border.width: 1; border.color: th.divider
            focus: true
            Component.onCompleted: forceActiveFocus()
            Keys.onPressed: event => {
                if (event.key === Qt.Key_Right && pager.page < app.lastPage) { pager.page += 1; event.accepted = true }
                else if (event.key === Qt.Key_Left && pager.page > 0) { pager.page -= 1; event.accepted = true }
                else if (event.key === Qt.Key_Escape) {
                    if (pager.page > 0) pager.page -= 1; else app.finish()
                    event.accepted = true
                }
                else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) {
                    if (pager.page < app.lastPage) pager.page += 1; else app.finish()
                    event.accepted = true
                }
            }

            QtObject {
                id: pager
                property int page: 0
                onPageChanged: {
                    card.forceActiveFocus()
                    if (page === 3) { app.initPicks(); app.checkInstalled() }
                }
            }

            // ================= page 0: welcome =================
            Item {
                anchors.fill: parent; visible: pager.page === 0
                Image {
                    id: banner
                    property bool failed: false
                    readonly property string wp: (th.options.wallpaper || "golden-valley.png")
                    x: 0; y: 0; width: parent.width; height: 300
                    source: "file://" + (failed ? Quickshell.shellPath("../wallpapers/golden-valley.png")
                                         : (wp.charAt(0) === "/" ? wp : Quickshell.shellPath("../wallpapers/" + wp)))
                    onStatusChanged: if (status === Image.Error && !failed) failed = true
                    fillMode: Image.PreserveAspectCrop; asynchronous: true
                    sourceSize.width: 1840; sourceSize.height: 600
                }
                Rectangle { // fade the banner into the paper surface
                    x: 0; y: 200; width: parent.width; height: 100
                    gradient: Gradient {
                        GradientStop { position: 0.0; color: "#00" + th.surface.toString().slice(1) }
                        GradientStop { position: 1.0; color: th.surface }
                    }
                }
                Image {
                    x: 56; y: 216; width: 96; height: 96
                    source: "file://" + Quickshell.shellPath("../lock/assets/snail.png")
                    fillMode: Image.PreserveAspectFit; asynchronous: true
                }
                Text {
                    x: 172; y: 236; width: parent.width - 220
                    text: lg.t("welcome.title", "Welcome to ElTo")
                    color: th.text; font.family: th.serif; font.pixelSize: 44
                }
                Text {
                    x: 60; y: 340; width: parent.width - 120
                    wrapMode: Text.WordWrap
                    text: lg.t("welcome.intro", "ElTo is a desktop shaped like a small world of its own: calm paper, soft color, and a shell built around a few quiet ideas. This short tour shows you the essentials. It takes less than a minute.")
                    color: th.textMuted; font.family: th.sans; font.pixelSize: 17; lineHeight: 1.35
                }
            }

            // ================= page 1: the tour =================
            Item {
                anchors.fill: parent; visible: pager.page === 1
                Text {
                    x: 60; y: 44; text: lg.t("welcome.three", "Three things to know")
                    color: th.text; font.family: th.serif; font.pixelSize: 34
                }
                Column {
                    x: 60; y: 116; width: parent.width - 120; spacing: 18

                    // the notch
                    Rectangle {
                        width: parent.width; height: 130; radius: th.radiusCard; color: th.surfaceAlt
                        Rectangle { // mini diagram: the notch pill
                            x: 34; y: 40; width: 120; height: 50; radius: 25; color: th.surface
                            border.width: 1; border.color: th.divider
                            Row {
                                anchors.centerIn: parent; spacing: 6
                                Repeater {
                                    model: 3
                                    Rectangle { width: 7; height: 7; radius: 3.5; color: th.textMuted }
                                }
                            }
                        }
                        Text { x: 190; y: 22; text: lg.t("welcome.notch", "The notch"); color: th.text; font.family: th.serif; font.pixelSize: 21 }
                        Text {
                            x: 190; y: 54; width: parent.width - 230; wrapMode: Text.WordWrap
                            text: lg.t("welcome.notch.body", "At the top center, holding your clock and music. Pull it down for quick controls like volume and network.")
                            color: th.textMuted; font.family: th.sans; font.pixelSize: 15; lineHeight: 1.3
                        }
                    }

                    // the dock
                    Rectangle {
                        width: parent.width; height: 130; radius: th.radiusCard; color: th.surfaceAlt
                        Rectangle { // mini diagram: dock island with tiles and a pill
                            x: 14; y: 40; width: 160; height: 50; radius: 25; color: th.surface
                            border.width: 1; border.color: th.divider
                            Row {
                                anchors.centerIn: parent; spacing: 8
                                Repeater {
                                    model: 3
                                    Rectangle { width: 22; height: 22; radius: 11; color: th.selection }
                                }
                                Rectangle { width: 44; height: 22; radius: 11; color: th.accent }
                            }
                        }
                        Text { x: 190; y: 22; text: lg.t("welcome.dock", "The dock"); color: th.text; font.family: th.serif; font.pixelSize: 21 }
                        Text {
                            x: 190; y: 54; width: parent.width - 230; wrapMode: Text.WordWrap
                            text: lg.t("welcome.dock.body", "The island at the bottom keeps your pinned apps. Every open window appears as a pill you can jump to.")
                            color: th.textMuted; font.family: th.sans; font.pixelSize: 15; lineHeight: 1.3
                        }
                    }

                    // the drawer
                    Rectangle {
                        width: parent.width; height: 130; radius: th.radiusCard; color: th.surfaceAlt
                        Grid { // mini diagram: app grid
                            x: 44; y: 30; columns: 4; spacing: 8
                            Repeater {
                                model: 8
                                Rectangle { width: 16; height: 16; radius: 8; color: th.selection }
                            }
                        }
                        Text { x: 190; y: 22; text: lg.t("welcome.drawer", "The drawer"); color: th.text; font.family: th.serif; font.pixelSize: 21 }
                        Text {
                            x: 190; y: 54; width: parent.width - 230; wrapMode: Text.WordWrap
                            text: lg.t("welcome.drawer.body", "Tap the snail in the notch to open the drawer: every installed app in one calm grid, with search.")
                            color: th.textMuted; font.family: th.sans; font.pixelSize: 15; lineHeight: 1.3
                        }
                    }
                }
            }

            // ================= page 2: make it yours =================
            Item {
                anchors.fill: parent; visible: pager.page === 2
                LIcon { x: 60; y: 56; name: "palette"; size: 44; tint: th.accent }
                Text {
                    x: 128; y: 58; text: lg.t("welcome.yours", "Make it yours")
                    color: th.text; font.family: th.serif; font.pixelSize: 34
                }
                Text {
                    x: 60; y: 140; width: parent.width - 120; wrapMode: Text.WordWrap
                    text: lg.t("welcome.yours.body", "Wallpapers, themes, the dock, motion: the Themes store is where ElTo takes your shape. Changes apply the moment you make them, and the store is always one tap away in the dock.")
                    color: th.textMuted; font.family: th.sans; font.pixelSize: 17; lineHeight: 1.35
                }
                Rectangle {
                    x: 60; y: 250; width: 260; height: 52; radius: 26
                    color: openArea.containsMouse ? th.selection : th.surfaceAlt
                    border.width: 1; border.color: th.divider
                    Behavior on color { ColorAnimation { duration: th.ms(120) } }
                    Row {
                        anchors.centerIn: parent; spacing: 10
                        LIcon { name: "palette"; size: 20; tint: th.text }
                        Text { text: lg.t("welcome.store", "Open the Themes store"); color: th.text; font.family: th.sans; font.pixelSize: 16 }
                    }
                    MouseArea {
                        id: openArea
                        anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                        onClicked: app.openWorlds()
                    }
                }
                Text {
                    x: 60; y: 330; width: parent.width - 120; wrapMode: Text.WordWrap
                    text: lg.t("welcome.forgives", "Nothing here is permanent. Try things; ElTo forgives.")
                    color: th.textMuted; font.family: th.serifItalic; font.pixelSize: 16
                }
            }

            // ================= page 3: apps =================
            Item {
                id: appsPage
                anchors.fill: parent; visible: pager.page === 3
                Text {
                    x: 40; y: 30; text: lg.t("welcome.apps", "Pick a few apps")
                    color: th.text; font.family: th.serif; font.pixelSize: 30
                }
                Text {
                    x: 42; y: 72; text: lg.t("welcome.apps.body", "Free and open-source. All optional; you can add more later in the store.")
                    color: th.textMuted; font.family: th.sans; font.pixelSize: 13
                }
                Rectangle { // search
                    x: parent.width - 40 - 260; y: 36; width: 260; height: 38; radius: 19
                    color: th.surfaceAlt; border.width: 1; border.color: searchIn.activeFocus ? th.accent : th.divider
                    LIcon { x: 12; y: 10; name: "search"; size: 18; tint: th.textMuted }
                    TextInput {
                        id: searchIn
                        x: 38; y: 0; width: parent.width - 54; height: parent.height
                        verticalAlignment: TextInput.AlignVCenter; clip: true
                        color: th.text; font.family: th.sans; font.pixelSize: 14
                        selectByMouse: true
                        onTextChanged: app.query = text
                        Text {
                            anchors.verticalCenter: parent.verticalCenter
                            visible: searchIn.text === "" ; text: lg.t("welcome.apps.search", "Search apps")
                            color: th.textMuted; font.family: th.sans; font.pixelSize: 14
                        }
                    }
                }
                // sidebar
                Column {
                    x: 40; y: 104; width: 160; spacing: 2
                    Repeater {
                        model: app.cats
                        Rectangle {
                            required property var modelData
                            readonly property bool sel: app.query.trim() === "" && app.curCat === modelData.id
                            width: 160; height: 36; radius: 18
                            color: sel ? th.selection : (catArea.containsMouse ? th.surfaceAlt : "transparent")
                            Text {
                                x: 16; anchors.verticalCenter: parent.verticalCenter
                                text: modelData.label; color: th.text; font.family: th.sans; font.pixelSize: 14
                            }
                            Text {
                                anchors.right: parent.right; anchors.rightMargin: 16; anchors.verticalCenter: parent.verticalCenter
                                text: app.catCount(modelData.id); color: th.textMuted; font.family: th.sans; font.pixelSize: 12
                            }
                            MouseArea {
                                id: catArea
                                anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                                onClicked: { searchIn.text = ""; app.curCat = modelData.id; cardsFlick.contentY = 0 }
                            }
                        }
                    }
                }
                // cards
                Flickable {
                    id: cardsFlick
                    x: 220; y: 104; width: parent.width - 220 - 40; height: 352
                    contentWidth: width; contentHeight: cardsFlow.height + 4
                    clip: true; boundsBehavior: Flickable.StopAtBounds
                    Flow {
                        id: cardsFlow
                        width: parent.width; spacing: 10
                        Repeater {
                            model: app.shown()
                            Rectangle {
                                id: appCard
                                required property var modelData
                                readonly property bool inst: !!app.installedSet[modelData.pkg]
                                readonly property bool on: !!app.picks[modelData.pkg] && !inst
                                width: Math.floor((cardsFlow.width - 20) / 3); height: 118; radius: th.radiusCard
                                color: th.surfaceAlt
                                border.width: on ? 2 : 1; border.color: on ? th.accent : th.divider
                                opacity: inst ? 0.55 : 1
                                Item {
                                    x: 12; y: 12; width: 48; height: 48
                                    Image {
                                        id: appIco
                                        anchors.fill: parent
                                        source: "file://" + Quickshell.shellPath("app-icons/" + modelData.pkg + ".png")
                                        sourceSize.width: 96; sourceSize.height: 96
                                        fillMode: Image.PreserveAspectFit; asynchronous: true; smooth: true
                                        visible: status === Image.Ready
                                    }
                                    LIcon { anchors.centerIn: parent; name: app.catGlyph(modelData.cat); size: 32; tint: th.textMuted; visible: appIco.status === Image.Error }
                                }
                                Text {
                                    x: 70; y: 10; width: parent.width - 82; elide: Text.ElideRight
                                    text: modelData.name; color: th.text; font.family: th.serif; font.pixelSize: 16
                                }
                                Text {
                                    x: 70; y: 34; width: parent.width - 82; height: 32; wrapMode: Text.WordWrap; maximumLineCount: 2; elide: Text.ElideRight
                                    text: modelData.desc; color: th.textMuted; font.family: th.sans; font.pixelSize: 12
                                }
                                Text {
                                    x: 70; y: 66; width: parent.width - 82; elide: Text.ElideRight
                                    visible: !!modelData.preselect && !appCard.inst
                                    text: modelData.preselectReason || ""
                                    color: th.accent; font.family: th.sans; font.pixelSize: 11
                                }
                                Rectangle { // license pill
                                    x: 12; y: 84; height: 24; radius: 12; color: th.surface
                                    width: Math.min(licT.implicitWidth + 18, parent.width - 120)
                                    border.width: 1; border.color: th.divider
                                    Text {
                                        id: licT
                                        anchors.centerIn: parent; width: parent.width - 14; elide: Text.ElideRight; horizontalAlignment: Text.AlignHCenter
                                        text: modelData.license; color: th.textMuted; font.family: th.sans; font.pixelSize: 11
                                    }
                                }
                                Rectangle { // Add toggle / Installed
                                    anchors.right: parent.right; anchors.rightMargin: 12; y: 82; width: 84; height: 28; radius: 14
                                    color: appCard.inst ? "transparent" : (appCard.on ? th.selection : (addArea.containsMouse ? th.selection : th.surface))
                                    border.width: 1; border.color: appCard.on ? th.accent : th.divider
                                    Text {
                                        anchors.centerIn: parent
                                        text: appCard.inst ? lg.t("welcome.apps.installed", "Installed") : (appCard.on ? lg.t("welcome.apps.added", "Added") : lg.t("welcome.apps.add", "Add"))
                                        color: appCard.inst ? th.textMuted : th.text; font.family: th.sans; font.pixelSize: 13
                                    }
                                    MouseArea {
                                        id: addArea
                                        anchors.fill: parent; hoverEnabled: true; enabled: !appCard.inst
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: app.togglePick(modelData.pkg)
                                    }
                                }
                            }
                        }
                    }
                }
                Text { // install error / progress line
                    x: 40; y: 462; width: parent.width - 80; height: 30; wrapMode: Text.WordWrap; maximumLineCount: 2; elide: Text.ElideRight
                    visible: app.installError !== "" || app.installing
                    color: app.installError !== "" ? (th.colors.danger || "#b0452f") : th.textMuted
                    font.family: th.sans; font.pixelSize: 12
                    text: app.installing ? (lg.on ? lg.t("welcome.apps.installing.batch", "", {n: app.curBatch.length}) : "Installing " + app.curBatch.length + " app" + (app.curBatch.length === 1 ? "" : "s") + "... enter your password if asked. You can keep going; it finishes in the background.")
                          : (lg.on ? lg.t("welcome.apps.notinstalled", "", {name: app.installError}) : "Not installed: " + app.installError)
                }
                Rectangle { // footer strip
                    x: 40; y: 494; width: parent.width - 80; height: 36; radius: 18; color: th.surfaceAlt
                    border.width: 1; border.color: th.divider
                    Text {
                        x: 18; anchors.verticalCenter: parent.verticalCenter
                        text: lg.on ? lg.t("welcome.apps.footer", "", {n: app.pickCount()}) : app.pickCount() + " selected \u00b7 installs run through pacman, same as every ElTo package"
                        color: th.textMuted; font.family: th.sans; font.pixelSize: 12
                    }
                    Rectangle {
                        anchors.right: parent.right; anchors.rightMargin: 4; anchors.verticalCenter: parent.verticalCenter
                        width: 190; height: 28; radius: 14
                        readonly property bool ok: app.pickCount() > 0 && !app.installing
                        color: ok ? (instArea.containsMouse ? th.accent : th.selection) : th.surface
                        border.width: 1; border.color: th.divider
                        opacity: ok ? 1 : 0.5
                        Text { anchors.centerIn: parent; text: lg.on ? lg.t("welcome.apps.install", "", {n: app.pickCount()}) : "Install selected (" + app.pickCount() + ")"; color: th.text; font.family: th.sans; font.pixelSize: 13 }
                        MouseArea {
                            id: instArea
                            anchors.fill: parent; hoverEnabled: true; enabled: parent.ok; cursorShape: Qt.PointingHandCursor
                            onClicked: app.installSelected()
                        }
                    }
                }
            }

            // ================= page 4: done =================
            Item {
                anchors.fill: parent; visible: pager.page === 4
                Image {
                    anchors.horizontalCenter: parent.horizontalCenter; y: 90
                    width: 110; height: 110
                    source: "file://" + Quickshell.shellPath("../lock/assets/snail.png")
                    fillMode: Image.PreserveAspectFit; asynchronous: true
                }
                Text {
                    anchors.horizontalCenter: parent.horizontalCenter; y: 220
                    text: lg.t("welcome.end", "That's everything you need to begin.")
                    color: th.text; font.family: th.serif; font.pixelSize: 28
                }
                Text {
                    anchors.horizontalCenter: parent.horizontalCenter; y: 270
                    text: lg.t("welcome.slow", "Take your time. ElTo keeps things slow on purpose.")
                    color: th.textMuted; font.family: th.serifItalic; font.pixelSize: 17
                }
                Rectangle {
                    anchors.horizontalCenter: parent.horizontalCenter; y: 372
                    width: 240; height: 56; radius: 28
                    color: startArea.containsMouse ? th.accent : th.selection
                    border.width: 1; border.color: th.divider
                    Behavior on color { ColorAnimation { duration: th.ms(120) } }
                    Text {
                        anchors.centerIn: parent
                        text: lg.t("welcome.start", "Start using ElTo"); color: th.text; font.family: th.sans; font.pixelSize: 17
                    }
                    MouseArea {
                        id: startArea
                        anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                        onClicked: app.finish()
                    }
                }
                            Text {
                    anchors.horizontalCenter: parent.horizontalCenter; y: 312; width: parent.width - 160
                    horizontalAlignment: Text.AlignHCenter; wrapMode: Text.WordWrap; maximumLineCount: 3; elide: Text.ElideRight
                    visible: text !== ""
                    color: app.installError !== "" ? (th.colors.danger || "#b0452f") : th.textMuted
                    font.family: th.sans; font.pixelSize: 14
                    text: app.installing ? (lg.on ? lg.t("welcome.end.pending", "", {n: app.pendingNow.length}) : app.pendingNow.length + " app" + (app.pendingNow.length === 1 ? "" : "s") + " will finish installing in the background")
                          : app.installError !== "" ? (lg.on ? lg.t("welcome.apps.partial", "", {name: app.installError}) : "Some apps were not installed: " + app.installError)
                          : app.installedNow.length > 0 ? (lg.on ? lg.t("welcome.end.done", "", {n: app.installedNow.length}) : app.installedNow.length + " app" + (app.installedNow.length === 1 ? "" : "s") + " installed") : ""
                }
                Column {
                    anchors.horizontalCenter: parent.horizontalCenter; y: parent.height - 150; spacing: 2
                    Text {
                        anchors.horizontalCenter: parent.horizontalCenter
                        text: lg.t("welcome.support.line", "ElTo is free, and stays free. Supporting it is optional and unlocks nothing.")
                        color: th.textMuted; font.family: th.sans; font.pixelSize: 12
                    }
                    Text {
                        anchors.horizontalCenter: parent.horizontalCenter
                        visible: !lg.on
                        text: "إلتو مجاني، وهيفضل مجاني. دعمه اختياري ومش بيفتح أي حاجة."
                        color: th.textMuted; font.family: th.sans; font.pixelSize: 12
                        horizontalAlignment: Text.AlignHCenter
                    }
                    Text {
                        anchors.horizontalCenter: parent.horizontalCenter
                        visible: app.supportUrl !== ""
                        text: lg.on ? lg.t("welcome.support.button", "") : "Support ElTo  ·  دعم إلتو"
                        color: supportArea.containsMouse ? th.text : th.textMuted
                        font.family: th.sans; font.pixelSize: 12; font.underline: true
                        MouseArea {
                            id: supportArea
                            anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                            onClicked: Qt.openUrlExternally(app.supportUrl)
                        }
                    }
                }
            }

            // ================= footer: dots, back/next, skip =================
            Row {
                anchors.horizontalCenter: parent.horizontalCenter; y: parent.height - 66; spacing: 10
                Repeater {
                    model: 5
                    Rectangle {
                        required property int index
                        width: 9; height: 9; radius: 4.5
                        color: pager.page === index ? th.accent : th.divider
                        Behavior on color { ColorAnimation { duration: th.ms(120) } }
                    }
                }
            }
            Text {
                x: 40; y: parent.height - 76
                text: lg.t("welcome.skip", "Skip the tour")
                color: skipArea.containsMouse ? th.text : th.textMuted
                font.family: th.sans; font.pixelSize: 14; font.underline: skipArea.containsMouse
                visible: pager.page < 4
                MouseArea {
                    id: skipArea
                    anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                    onClicked: app.finish()
                }
            }
            Rectangle {
                id: nextBtn
                anchors.right: parent.right; anchors.rightMargin: 40; y: parent.height - 88
                width: 128; height: 46; radius: 23
                visible: pager.page < 4
                color: nextArea.containsMouse ? th.selection : th.surfaceAlt
                border.width: 1; border.color: th.divider
                Behavior on color { ColorAnimation { duration: th.ms(120) } }
                Text { anchors.centerIn: parent; text: lg.t("welcome.next", "Next"); color: th.text; font.family: th.sans; font.pixelSize: 15 }
                MouseArea {
                    id: nextArea
                    anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                    onClicked: pager.page += 1
                }
            }
            Text {
                anchors.right: nextBtn.left; anchors.rightMargin: 18; y: parent.height - 76
                visible: pager.page > 0
                text: lg.t("welcome.back", "Back")
                color: backArea.containsMouse ? th.text : th.textMuted
                font.family: th.sans; font.pixelSize: 14; font.underline: backArea.containsMouse
                MouseArea {
                    id: backArea
                    anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                    onClicked: pager.page -= 1
                }
            }
        }
        }
    }
}
