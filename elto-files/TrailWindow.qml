// SPDX-FileCopyrightText: 2026 mo12st
// SPDX-FileCopyrightText: 2011 Peter Penz <peter.penz19@gmail.com> (cut-clipboard and typeahead adaptations, see NOTICE)
// SPDX-License-Identifier: GPL-3.0-or-later
// Trail window: sidebar, back/forward, breadcrumb pill, folder and file grid,
// and file operations (copy, cut/paste, rename, new folder, move to Trash).
// The cut-clipboard model (a cut entry is remembered and shown dimmed until pasted;
// cutting again replaces it, copying clears it) is adapted from KDE Dolphin's
// src/kitemviews/private/kfileitemclipboard.cpp, GPL-2.0-or-later. The in-folder
// typeahead (typed keys accumulate, matching starts after the current item and wraps,
// a timeout resets the string) is adapted from KDE Dolphin's
// src/kitemviews/kitemlistkeyboardsearchmanager.cpp, GPL-2.0-or-later. See NOTICE.
import Quickshell
import Quickshell.Io
import QtQuick
import Qt.labs.folderlistmodel

FloatingWindow {
    id: win
    required property var app
    readonly property var th: app.theme
    title: "Trail"
    implicitWidth: th.qpOn ? 1120 : 860; implicitHeight: th.qpOn ? 640 : 540
    minimumSize: Qt.size(560, 380)
    color: "transparent"
    visible: app.trailVisible
    onVisibleChanged: app.trailVisible = visible

    // The window's outer shape belongs to the frame (the Aurorae decoration): Trail
    // fills its whole client rectangle, so no transparent gap can open between the
    // content and the border, whatever radius a world asks its windows to have.
    // Inner corners (cards, pills, dialogs, menus) keep the world radii. If the
    // decoration's own corner radius changes, nothing here needs to follow it.
    readonly property int contentRadius: 0
    readonly property int statusH: th.cardArt === "band" ? 24 : 0
    readonly property int qpBarH: th.qpOn ? 28 : 0   // Quiet Precision status bar (items, selection, zoom)
    property bool compOpen: true
    property bool placesOpen: true
    property bool detailsOpen: true
    property bool detailsPane: false   // Quiet Precision details pane (off by default)
    readonly property string computerPath: "computer:"
    readonly property bool computerMode: path === computerPath
    property string path: app.start === "computer" ? computerPath : app.home
    property var hist: [path]
    property int hi: 0
    // Keep the current tab's saved state (and so its label) in sync with navigation.
    onPathChanged: saveTab()

    // ---- archives: browse an archive like a folder at archive:FILE!/inner/path ----
    readonly property bool archiveMode: path.indexOf("archive:") === 0
    function archiveParts() {
        var b = path.slice(8)
        var i = b.indexOf("!/")
        return i < 0 ? { file: b, inner: "" } : { file: b.slice(0, i), inner: b.slice(i + 2) }
    }
    readonly property string archiveFile: archiveMode ? archiveParts().file : ""
    readonly property string archiveInner: archiveMode ? archiveParts().inner : ""
    property var archiveEntries: []
    property bool archiveLoading: false
    property string archiveLoadedFor: ""
    function isArchiveName(n) {
        n = n.toLowerCase()
        var exts = [".zip", ".tar", ".tar.gz", ".tgz", ".tar.xz", ".txz", ".tar.bz2", ".tbz2", ".tar.zst", ".7z", ".rar"]
        for (var i = 0; i < exts.length; i++) if (n.length > exts[i].length && n.slice(n.length - exts[i].length) === exts[i]) return true
        return false
    }
    // Password for the archive in view (encrypted 7z needs it to even list; encrypted
    // zip lists fine but needs it to extract). Kept for the session of one archive.
    property string archivePassword: ""
    Process {
        id: archiveProc
        stdout: StdioCollector {
            onStreamFinished: {
                win.archiveLoading = false
                var r
                try { r = JSON.parse(text) } catch (e) { r = { ok: false, error: "bad helper reply" } }
                if (r.ok) win.archiveEntries = r.entries
                else if (r.encrypted) { win.archiveEntries = []; fileMenu.askPassword() }
                else { win.archiveEntries = []; win.statusMsg = r.error || "Could not read the archive" }
            }
        }
    }
    onArchiveFileChanged: {
        archivePassword = ""
        if (!archiveMode || archiveFile === archiveLoadedFor) return
        archiveLoadedFor = archiveFile
        archiveLoading = true
        archiveProc.command = ["python3", app.helper, "archive-list", archiveFile]
        archiveProc.running = true
    }
    // After a password prompt: reload a header-encrypted archive, or retry the
    // extraction that failed with a wrong/missing password.
    function submitArchivePassword(pw) {
        archivePassword = pw
        if (extractProc.retryCmd.length > 0) {
            extractProc.command = extractProc.retryCmd.concat(["--password", pw])
            extractProc.retryCmd = []
            extractProc.running = true
        } else if (archiveMode) {
            archiveLoading = true
            archiveProc.command = ["python3", app.helper, "archive-list", archiveFile, "--password", pw]
            archiveProc.running = true
        }
    }

    // Extraction (Ark's auto-subfolder rule runs in the helper): extract a whole archive
    // here/to a chosen folder, or extract one inner entry to the cache and open it.
    Process {
        id: extractProc
        property string mode: "extract"   // "extract" | "open"
        property var retryCmd: []
        stdout: StdioCollector {
            onStreamFinished: {
                var r
                try { r = JSON.parse(text) } catch (e) { r = { ok: false, error: "bad helper reply" } }
                if (r.ok) {
                    if (extractProc.mode === "open") app.openFile(r.dest)
                    else { win.refreshFolder(); win.statusMsg = "Extracted to " + r.dest }
                } else if (r.wrongPassword && extractProc.retryCmd.length > 0) {
                    fileMenu.askPassword()
                } else {
                    extractProc.retryCmd = []
                    win.statusMsg = r.error || "Extraction failed"
                }
            }
        }
    }
    function extractHere(p) {
        extractProc.mode = "extract"
        extractProc.retryCmd = ["python3", app.helper, "archive-extract", p, path, "--auto-subfolder"]
        extractProc.command = archivePassword !== "" ? extractProc.retryCmd.concat(["--password", archivePassword]) : extractProc.retryCmd
        extractProc.running = true
    }
    function extractTo(p, dest) {
        extractProc.mode = "extract"
        extractProc.retryCmd = ["python3", app.helper, "archive-extract", p, dest, "--auto-subfolder"]
        extractProc.command = archivePassword !== "" ? extractProc.retryCmd.concat(["--password", archivePassword]) : extractProc.retryCmd
        extractProc.running = true
    }
    function openFromArchive(inner) {
        extractProc.mode = "open"
        extractProc.retryCmd = ["python3", app.helper, "archive-open", archiveFile, inner]
        extractProc.command = archivePassword !== "" ? extractProc.retryCmd.concat(["--password", archivePassword]) : extractProc.retryCmd
        extractProc.running = true
    }

    // Compress the given real paths into a new archive (Ark's AddToArchive flow;
    // format comes from the destination extension, encryption for zip/7z only).
    Process {
        id: compressProc
        stdout: StdioCollector {
            onStreamFinished: {
                win.compressing = false
                var r
                try { r = JSON.parse(text) } catch (e) { r = { ok: false, error: "bad helper reply" } }
                if (r.ok) { win.refreshFolder(); win.statusMsg = "Created " + r.dest.slice(r.dest.lastIndexOf("/") + 1) }
                else win.statusMsg = r.error || "Compression failed"
            }
        }
    }
    property bool compressing: false
    function compress(files, dest, password) {
        compressing = true
        var cmd = ["python3", app.helper, "archive-compress", dest].concat(files)
        if (password !== "") cmd = cmd.concat(["--password", password])
        compressProc.command = cmd
        compressProc.running = true
    }

    // ---- view options (Windows Folder Options / Dolphin view properties): sort key and
    // direction, hidden files, file extensions, grouping. Kept per tab, like Dolphin keeps
    // view properties per view. Grouping forces the matching sort key, as Windows does.
    property string sortKey: "name"     // "name" | "time" | "size" | "type"
    property bool sortDesc: false
    property bool showHidden: false
    property bool showExtensions: true
    property string groupBy: "none"     // "none" | "name" | "time" | "size" | "type"
    function displayName(name, isDir) {
        if (showExtensions || isDir) return name
        var dot = name.lastIndexOf(".")
        return dot > 0 ? name.slice(0, dot) : name
    }
    function timeBucket(d) {
        // Windows Explorer's date groups.
        var now = new Date()
        var day = 86400000
        var startOf = function (x) { return new Date(x.getFullYear(), x.getMonth(), x.getDate()).getTime() }
        var t0 = startOf(now), td = startOf(d)
        if (td === t0) return Lang.t("trail.date.today", "Today")
        if (td === t0 - day) return Lang.t("trail.date.yesterday", "Yesterday")
        var dow = (now.getDay() + 6) % 7   // Monday = 0
        if (td > t0 - (dow + 1) * day) return Lang.t("trail.date.week", "Earlier this week")
        if (td > t0 - (dow + 8) * day) return Lang.t("trail.date.lastweek", "Last week")
        if (d.getMonth() === now.getMonth() && d.getFullYear() === now.getFullYear()) return Lang.t("trail.date.month", "Earlier this month")
        var lm = new Date(now.getFullYear(), now.getMonth() - 1, 1)
        if (d.getMonth() === lm.getMonth() && d.getFullYear() === lm.getFullYear()) return Lang.t("trail.date.lastmonth", "Last month")
        return Lang.t("trail.date.old", "A long time ago")
    }
    // Menu contents, shared by the toolbar buttons and the menu button.
    function sortItems() {
        function m(k) { return win.sortKey === k ? "\u25CF " : "   " }
        function gm(k) { return win.groupBy === k ? "\u25CF " : "   " }
        return [
            { label: m("name") + Lang.t("trail.sort.name", "Name"), act: function () { win.sortKey = "name" } },
            { label: m("time") + Lang.t("trail.sort.date", "Date modified"), act: function () { win.sortKey = "time" } },
            { label: m("type") + Lang.t("trail.sort.type", "Type"), act: function () { win.sortKey = "type" } },
            { label: m("size") + Lang.t("trail.sort.size", "Size"), act: function () { win.sortKey = "size" } },
            { label: (win.sortDesc ? "   " : "\u25CF ") + Lang.t("trail.sort.asc", "Ascending"), act: function () { win.sortDesc = false } },
            { label: (win.sortDesc ? "\u25CF " : "   ") + Lang.t("trail.sort.desc", "Descending"), act: function () { win.sortDesc = true } },
            { label: Lang.t("trail.group", "Group"), off: true, act: function () {} },
            { label: gm("none") + Lang.t("trail.group.none", "(None)"), act: function () { win.groupBy = "none" } },
            { label: gm("name") + Lang.t("trail.sort.name", "Name"), act: function () { win.groupBy = "name"; win.sortKey = "name" } },
            { label: gm("time") + Lang.t("trail.sort.date", "Date modified"), act: function () { win.groupBy = "time"; win.sortKey = "time" } },
            { label: gm("type") + Lang.t("trail.sort.type", "Type"), act: function () { win.groupBy = "type"; win.sortKey = "type" } },
            { label: gm("size") + Lang.t("trail.sort.size", "Size"), act: function () { win.groupBy = "size"; win.sortKey = "size" } }
        ]
    }
    function viewModeItems() {
        function m(k) { return win.fview === k ? "\u25CF " : "   " }
        return [
            { label: m("tiles") + Lang.t("trail.view.tiles", "Tiles"), act: function () { win.viewMode = "tiles" } },
            { label: m("details") + Lang.t("trail.view.details", "Details"), act: function () { win.viewMode = "details" } },
            { label: m("wdetails") + Lang.t("trail.view.wdetails", "Wide details"), act: function () { win.viewMode = "wdetails" } },
            { label: m("icons") + Lang.t("trail.view.icons", "Icons"), act: function () { win.viewMode = "icons" } }
        ]
    }
    function settingItems() {
        return [
            { label: (win.showHidden ? "\u25CF " : "   ") + Lang.t("trail.hidden", "Hidden files"), hint: "Ctrl+H", act: function () { win.showHidden = !win.showHidden } },
            { label: (win.showExtensions ? "\u25CF " : "   ") + Lang.t("trail.ext", "File name extensions"), act: function () { win.showExtensions = !win.showExtensions } }
        ]
    }
    function sortMenu(item) {
        var g = item.mapToItem(fileMenu, 0, item.height + 4)
        fileMenu.openMenu(g.x, g.y, sortItems())
    }
    function newMenu(item) {
        var g = item.mapToItem(fileMenu, 0, item.height + 4)
        fileMenu.openMenu(g.x, g.y, [
            { label: Lang.t("trail.kind.folder", "Folder"), hint: "Ctrl+Shift+N", act: function () { fileMenu.askMkdir() } },
            { label: Lang.t("trail.kind.textfile", "Text File"), act: function () { fileMenu.askMkfile() } }
        ])
    }
    function viewMenu(item) {
        var g = item.mapToItem(fileMenu, 0, item.height + 4)
        fileMenu.openMenu(g.x, g.y, viewModeItems().concat(settingItems()))
    }
    // The toolbar menu button: the sort and view options plus the two settings
    // toggles in one place, the way Dolphin's own menu button holds them.
    function hamburgerMenu(item) {
        var g = item.mapToItem(fileMenu, 0, item.height + 4)
        fileMenu.openMenu(g.x, g.y, [
            { label: Lang.t("trail.sortby", "Sort by"), sub: sortItems() },
            { label: Lang.t("trail.view", "View"), sub: viewModeItems() },
            { label: Lang.t("trail.settings", "Settings"), sub: settingItems() }
        ])
    }

    // ---- tabs: the window-level path/hist/hi/viewMode mirror the active tab ----
    property var tabs: []
    property int cur: 0
    function titleFor(p) {
        if (p === computerPath) return Lang.t("trail.computer", "This computer")
        if (p.indexOf("archive:") === 0) {
            var b = p.slice(8)
            var i = b.indexOf("!/")
            if (i < 0) { var fi = b.lastIndexOf("/"); return fi < 0 ? b : b.slice(fi + 1) }
            var li = b.lastIndexOf("/")
            return li > i + 1 ? b.slice(li + 1) : b.slice(i + 2)
        }
        if (p === app.home) return Lang.t("trail.home", "Home")
        if (p === app.home + "/.local/share/Trash/files") return Lang.t("trail.trash", "Trash")
        var i = p.lastIndexOf("/"); return p === "/" ? "/" : p.slice(i + 1)
    }
    function saveTab() {
        if (cur < 0 || cur >= tabs.length) return
        var t = tabs.slice()
        t[cur] = { path: path, hist: hist, hi: hi, viewMode: viewMode, sortKey: sortKey, sortDesc: sortDesc, showHidden: showHidden, showExtensions: showExtensions, groupBy: groupBy, zoom: zoom }
        tabs = t
    }
    function switchTab(i) {
        if (i === cur || i < 0 || i >= tabs.length) return
        saveTab()
        var t = tabs[i]
        cur = i
        path = t.path; hist = t.hist; hi = t.hi; viewMode = t.viewMode
        sortKey = t.sortKey || "name"; sortDesc = t.sortDesc === true; showHidden = t.showHidden === true
        showExtensions = t.showExtensions !== false; groupBy = t.groupBy || "none"; zoom = t.zoom !== undefined ? t.zoom : 1
    }
    function newTab(p) {
        var target = p !== undefined ? p : path
        saveTab()
        var t = tabs.slice()
        t.push({ path: target, hist: [target], hi: 0, viewMode: "", sortKey: "name", sortDesc: false, showHidden: false, showExtensions: true, groupBy: "none", zoom: 1 })
        tabs = t
        cur = t.length - 1
        path = target; hist = [target]; hi = 0; viewMode = ""
        sortKey = "name"; sortDesc = false; showHidden = false; showExtensions = true; groupBy = "none"; zoom = 1
    }
    function closeTab(i) {
        if (i < 0 || i >= tabs.length || tabs.length <= 1) return
        if (i === cur) {
            var t = tabs.slice()
            t.splice(i, 1)
            tabs = t
            var n = Math.min(i, t.length - 1)
            cur = n
            var tt = tabs[n]
            path = tt.path; hist = tt.hist; hi = tt.hi; viewMode = tt.viewMode
            sortKey = tt.sortKey || "name"; sortDesc = tt.sortDesc === true; showHidden = tt.showHidden === true
            showExtensions = tt.showExtensions !== false; groupBy = tt.groupBy || "none"; zoom = tt.zoom !== undefined ? tt.zoom : 1
        } else {
            saveTab()
            var t2 = tabs.slice()
            t2.splice(i, 1)
            tabs = t2
            if (i < cur) cur--
        }
    }

    // ---- search (recursive name search in the current folder) + typeahead ----
    property string searchText: ""
    property var searchResults: []
    property bool searching: false
    readonly property bool searchMode: searchText.trim() !== "" && !computerMode && !archiveMode
    function runSearch() {
        var q = searchText.trim()
        if (q === "" || computerMode) { searchResults = []; searching = false; return }
        searching = true
        searchProc.command = ["python3", app.helper, "search", path, q]
        searchProc.running = true
    }
    function clearSearch() {
        searchText = ""; searchResults = []; searching = false
        searchField.edit.text = ""; bandSearchField.edit.text = ""
    }
    Process {
        id: searchProc
        stdout: StdioCollector {
            onStreamFinished: {
                try { win.searchResults = JSON.parse(text) } catch (e) { win.searchResults = []; console.log("TRAIL search parse error " + e) }
                win.searching = false
            }
        }
    }
    Timer { id: searchDebounce; interval: 350; onTriggered: win.runSearch() }
    // Typeahead adapted from KDE Dolphin's KItemListKeyboardSearchManager (see NOTICE).
    property string typeBuf: ""
    function typeahead(ch) {
        if (computerMode || searchMode) return
        typeBuf += ch
        typeTimer.restart()
        statusMsg = "Find: " + typeBuf
        var n = fm.count
        if (n === 0) return
        var start = selIndex()
        var q = typeBuf.toLowerCase()
        for (var k = 1; k <= n; k++) {
            var i = (start + k) % n
            var nm = fm.get(i, "fileName")
            if (nm && nm.toLowerCase().indexOf(q) === 0) {
                if (fview === "icons") grid.currentIndex = i; else views.current = i
                break
            }
        }
    }
    Timer { id: typeTimer; interval: 1000; onTriggered: win.typeBuf = "" }

    // ---- file operations (copy, cut/paste, rename, new folder, move to Trash) ----
    property var clipList: []
    property bool clipCut: false
    property string statusMsg: ""
    // Soft worlds have no status bar: a missing-folder error from the address field shows
    // as short red text under the address pill instead, clearing itself after a few seconds.
    property string pathError: ""
    Timer { id: pathErrorTimer; interval: 4000; onTriggered: win.pathError = "" }
    function isCut(p) { return clipCut && clipList.indexOf(p) >= 0 }
    function runOp(op, args) { opsProc.op = op; opsProc.command = ["python3", app.helper, "ops", op].concat(args); opsProc.running = true }
    // Reloads the folder model without breaking its folder binding: aim it at
    // the filesystem root for a beat, then back on the next tick. Assigning
    // fm.folder directly would destroy the binding, and flipping both ways in
    // one JS tick leaves the model stuck mid-swap.
    property string folderNudge: ""
    function refreshFolder() {
        folderNudge = "/"; nudgeBack.restart()
        // the folder's own listing may have changed; drop the sidebar tree's cache for it
        if (win.treeKids[path] !== undefined && win.treeKids[path] !== "loading") {
            var k = win.treeKids; delete k[path]; win.treeKids = k
            if (win.treeOpen[path]) win.ensureKids(path)
            win.rebuildTree()
        }
    }
    Timer { id: nudgeBack; interval: 1; onTriggered: win.folderNudge = "" }

    // ---- sidebar folder tree (Explorer-style navigation pane) ----
    // Roots are the places above and every mounted drive; each root expands into its
    // subfolders, loaded lazily one folder per helper call. treeKids caches listings,
    // treeOpen holds the expansion state; placeRows/compRows are the flattened visible rows.
    property var treeKids: ({})
    property var treeOpen: ({})
    property var placeRows: []
    property var compRows: []
    property var treeQueue: []
    property string treeLoading: ""
    property var revealChain: []
    property int revealSerial: 0
    property string revealWait: ""
    property string driveSig: ""
    onShowHiddenChanged: win.rebuildTree()
    function ensureKids(path) {
        if (win.treeKids[path] !== undefined) return
        var k = win.treeKids; k[path] = "loading"; win.treeKids = k
        if (win.treeLoading === "") treeLoad(path)
        else { var q = win.treeQueue; if (q.indexOf(path) < 0) { q.push(path); win.treeQueue = q } }
    }
    function treeLoad(path) {
        win.treeLoading = path
        treeProc.command = ["python3", app.helper, "ls-dirs", path]
        treeProc.running = true
    }
    Process {
        id: treeProc
        stdout: StdioCollector {
            onStreamFinished: {
                var p = win.treeLoading, rows = []
                try { rows = JSON.parse(text) } catch (e) { console.log("TRAIL ls-dirs parse error " + e) }
                var k = win.treeKids; k[p] = rows; win.treeKids = k
                win.treeLoading = ""
                if (win.treeQueue.length > 0) { var q = win.treeQueue.slice(); var nxt = q.shift(); win.treeQueue = q; win.treeLoad(nxt) }
                if (win.revealWait === p) win.revealStep(win.revealSerial)
                win.rebuildTree()
            }
        }
    }
    function treeToggle(path) {
        win.revealSerial++; win.revealWait = ""   // a manual fold wins over an auto-reveal in flight
        var o = win.treeOpen
        if (o[path]) { delete o[path]; win.treeOpen = o; win.rebuildTree(); return }
        o[path] = true; win.treeOpen = o
        win.ensureKids(path)
        win.rebuildTree()
    }
    function treeParentOf(p) { var i = p.lastIndexOf("/"); return i <= 0 ? "/" : p.slice(0, i) }
    function treeRootFor(p) {   // the longest root path that is p or an ancestor of p
        var best = "", i, r
        for (i = 0; i < win.places.length; i++) { r = win.places[i].path; if ((p === r || p.indexOf(r + "/") === 0) && r.length > best.length) best = r }
        for (i = 0; i < app.drives.length; i++) { r = app.drives[i].mount; if (r && r !== "" && (p === r || p.indexOf(r === "/" ? "/" : r + "/") === 0) && r.length > best.length) best = r }
        return best
    }
    // Navigate anywhere and the tree follows, like Explorer's pane: expand the
    // ancestor chain of the current folder so its row is visible and highlighted.
    function treeReveal() {
        var p = win.path
        if (p === computerPath || p.indexOf("archive:") === 0) return
        var root = treeRootFor(p)
        if (root === "") return
        var chain = [], cur = p
        while (cur !== root && cur !== "/") { chain.unshift(cur); cur = treeParentOf(cur) }
        if (cur === "/" && root !== "/") return
        chain.pop()                     // the current folder itself needs no expansion
        chain.unshift(root)
        win.revealChain = chain
        win.revealSerial++
        win.revealStep(win.revealSerial)
    }
    function revealStep(serial) {
        if (serial !== win.revealSerial || win.revealChain.length === 0) return
        var next = win.revealChain[0]
        var o = win.treeOpen
        if (!o[next]) { o[next] = true; win.treeOpen = o }
        var kids = win.treeKids[next]
        if (kids === undefined || kids === "loading") {
            win.revealWait = next
            if (kids === undefined) win.ensureKids(next)
            win.rebuildTree()
            return
        }
        win.revealWait = ""
        win.revealChain = win.revealChain.slice(1)
        win.rebuildTree()
        revealStep(serial)
    }
    function treeAddNode(out, path, label, icon, kidsKnown, depth) {
        var loaded = win.treeKids[path]
        var isArr = loaded !== undefined && loaded !== "loading"
        var hasKids = kidsKnown !== undefined ? kidsKnown : (isArr ? loaded.length > 0 : true)
        var isOpen = win.treeOpen[path] === true
        out.push({ path: path, label: label, icon: icon, depth: depth, hasKids: hasKids, open: isOpen })
        if (isOpen && isArr) {
            for (var j = 0; j < loaded.length; j++) {
                var k = loaded[j]
                if (k.hidden && !win.showHidden) continue
                treeAddNode(out, (path === "/" ? "" : path) + "/" + k.name, k.name, "folder", win.showHidden ? k.kidsAll : k.kids, depth + 1)
            }
        }
    }
    function rebuildTree() {
        var pr = [], i, d
        for (i = 0; i < win.places.length; i++) treeAddNode(pr, win.places[i].path, win.places[i].label, win.places[i].icon, undefined, 0)
        win.placeRows = pr
        var cr = []
        for (i = 0; i < app.drives.length; i++) { d = app.drives[i]; if (d.mount && d.mount !== "") treeAddNode(cr, d.mount, d.name, "drive", undefined, 0) }
        win.compRows = cr
    }
    function prefetchRoots() {
        for (var i = 0; i < win.places.length; i++) win.ensureKids(win.places[i].path)
        for (var j = 0; j < app.drives.length; j++) { var m = app.drives[j].mount; if (m && m !== "") win.ensureKids(m) }
        win.rebuildTree()
    }
    function refreshDriveRows() {
        var sig = []
        for (var i = 0; i < app.drives.length; i++) { var d = app.drives[i]; sig.push(d.name + "@" + d.mount) }
        var s = sig.join("|")
        if (s !== win.driveSig) { win.driveSig = s; win.prefetchRoots(); win.treeReveal() }
    }
    Process {
        id: undoProc
        stdout: StdioCollector {
            onStreamFinished: {
                var r
                try { r = JSON.parse(text) } catch (e) { r = { ok: false, error: "bad helper reply" } }
                win.refreshFolder()
                win.statusMsg = r.ok ? r.what : (r.error || Lang.t("trail.toast.noundo", "Nothing to undo"))
            }
        }
    }
    function undo() { if (!undoProc.running) { undoProc.command = ["python3", app.helper, "undo"]; undoProc.running = true } }
    // Multi-selection: selSet holds the selected model indices, the view cursor
    // (grid.currentIndex / views.current) follows the keyboard. Plain click picks
    // one, Ctrl+click toggles, Shift+click ranges from the cursor (Explorer).
    property var selSet: []
    // Held while a click handler sets the cursor and the selection together, so
    // the cursor-to-selection sync does not fire in between and undo Ctrl+click.
    property bool selLock: false
    function isSel(i) { return selSet.indexOf(i) >= 0 }
    function clickSel(i, mods) {
        if (mods & Qt.ControlModifier) {
            var s = selSet.slice(), k = s.indexOf(i)
            if (k >= 0) s.splice(k, 1); else s.push(i)
            selSet = s
        } else if (mods & Qt.ShiftModifier && selIndex() >= 0 && selIndex() !== i) {
            var a = Math.min(selIndex(), i), b = Math.max(selIndex(), i), r = []
            for (var j = a; j <= b; j++) r.push(j)
            selSet = r
        } else selSet = [i]
    }
    function selectAll() { var r = []; for (var i = 0; i < fm.count; i++) r.push(i); selSet = r }
    function selIndex() { return fview === "icons" ? grid.currentIndex : views.current }
    readonly property bool opsSelection: !computerMode && !archiveMode && !searchMode && selSet.length > 0
    function selEntry() {
        var i = selIndex()
        return i >= 0 ? { path: fm.get(i, "filePath"), name: fm.get(i, "fileName"), dir: fm.get(i, "fileIsDir"),
                          size: fm.get(i, "fileSize"), modified: fm.get(i, "fileModified") } : null
    }
    function selEntries() {
        var out = []
        for (var k = 0; k < selSet.length; k++) {
            var i = selSet[k]
            if (i >= 0 && i < fm.count)
                out.push({ path: fm.get(i, "filePath"), name: fm.get(i, "fileName"), dir: fm.get(i, "fileIsDir"),
                           size: fm.get(i, "fileSize"), modified: fm.get(i, "fileModified") })
        }
        return out
    }
    // The entries a context menu acts on: the whole selection when the clicked
    // entry is part of it, the clicked entry alone otherwise (Explorer).
    function menuTargets(path) {
        var l = selEntries()
        if (l.length > 1)
            for (var k = 0; k < l.length; k++) if (l[k].path === path) return l
        var e = fmEntry(path)
        return e ? [e] : []
    }
    // Same lookup by path, for context-menu entries that are not the selected row.
    function fmEntry(path) {
        for (var i = 0; i < fm.count; i++)
            if (fm.get(i, "filePath") === path)
                return { path: path, name: fm.get(i, "fileName"), dir: fm.get(i, "fileIsDir"),
                         size: fm.get(i, "fileSize"), modified: fm.get(i, "fileModified") }
        return null
    }
    function fmtSize(b) {
        if (b >= 1e9) return (Math.round(b / 1e8) / 10) + " GB"
        if (b >= 1e6) return (Math.round(b / 1e5) / 10) + " MB"
        if (b >= 1e3) return (Math.round(b / 100) / 10) + " KB"
        return b + " B"
    }
    function propsSelection() { var s = selEntry(); if (s) fileMenu.showProps(s) }
    function trashSelection() { var l = selEntries(); if (l.length) fileMenu.askTrash(l) }
    function renameSelection() { var s = selEntry(); if (s) fileMenu.askRename(s.path, s.name) }
    function clipSelection(cut) {
        var l = selEntries(); if (!l.length) return
        var paths = []
        for (var k = 0; k < l.length; k++) paths.push(l[k].path)
        clipList = paths; clipCut = cut
        statusMsg = (cut ? "Cut " : "Copied ") + (l.length > 1 ? l.length + " items" : l[0].name)
    }
    function paste() {
        if (clipList.length === 0 || computerMode || archiveMode) return
        runOp(clipCut ? "move" : "copy", clipList.concat([path]))
    }
    readonly property string trashDir: app.home + "/.local/share/Trash/files"
    readonly property bool inTrash: path === trashDir
    // Open with: the apps registered for a file's type, from the same xdg registry
    // (mimeapps.list + mimeinfo.cache) the Settings default-apps page edits, so the
    // two can never disagree. Writes go through xdg-mime into ~/.config/mimeapps.list.
    property var openWithApps: []
    property string openWithDefault: ""
    property string openWithMime: ""
    property string openWithFor: ""
    property bool openWithBusy: false
    Process {
        id: openWithProc
        stdout: StdioCollector {
            onStreamFinished: {
                win.openWithBusy = false
                try {
                    var r = JSON.parse(text)
                    win.openWithApps = r.apps || []
                    win.openWithDefault = r.default || ""
                    win.openWithMime = r.mime || ""
                } catch (e) { win.openWithApps = []; win.openWithDefault = "" }
            }
        }
    }
    Process { id: openWithLaunchProc }
    Process {
        id: openWithSetProc
        // re-read after a write so the menu's "default" mark follows
        stdout: StdioCollector { onStreamFinished: { if (win.openWithFor !== "") { win.openWithBusy = true; openWithProc.command = ["python3", app.helper, "openwith", win.openWithFor]; openWithProc.running = true } } }
    }
    function openWithItems(path, name) {
        var items = []
        if (openWithFor !== path || openWithBusy) {
            items.push({ label: "\u2026", off: true, act: function () {} })
            return items
        }
        for (var i = 0; i < openWithApps.length; i++) {
            (function (a) {
                items.push({ label: a.name, hint: a.id === openWithDefault ? Lang.t("trail.openwith.default", "default") : undefined,
                             act: function () { win.launchWith(a.id, path) } })
            })(openWithApps[i])
        }
        if (items.length === 0) items.push({ label: Lang.t("trail.openwith.none", "No apps registered"), off: true, act: function () {} })
        items.push({ label: Lang.t("trail.openwith.choose", "Choose another app..."), act: function () { fileMenu.askOpenWith(path, name) } })
        return items
    }
    function launchWith(id, path) {
        openWithLaunchProc.command = ["python3", app.helper, "openwith-launch", id, path]
        openWithLaunchProc.running = true
    }
    function setDefaultApp(mime, id) {
        openWithSetProc.command = ["python3", app.helper, "openwith-setdefault", mime, id]
        openWithSetProc.running = true
        statusMsg = Lang.t("trail.openwith.set", "Default app updated")
    }
    function entryMenu(item, x, y, path, name, isDir) {
        var g = item.mapToItem(fileMenu, x, y)
        if (inTrash) {
            fileMenu.openMenu(g.x, g.y, [
                { label: Lang.t("trail.restore", "Restore"), act: function () { restoreFromTrash(name) } }
            ])
            return
        }
        var items = [
            { label: Lang.t("trail.open", "Open"), hint: "Enter", act: function () { openEntry(path, isDir) } }]
        if (isDir) items.push({ label: Lang.t("trail.opentab", "Open in New Tab"), act: function () { newTab(path) } })
        if (!isDir && path.charAt(0) === "/") {
            openWithFor = path; openWithApps = []; openWithDefault = ""; openWithMime = ""; openWithBusy = true
            openWithProc.command = ["python3", app.helper, "openwith", path]
            openWithProc.running = true
            items.push({ label: Lang.t("trail.openwith", "Open with"), subFn: function () { return win.openWithItems(path, name) } })
        }
        if (!isDir && isArchiveName(name)) {
            items.push({ label: Lang.t("trail.extract.here", "Extract Here"), act: function () { extractHere(path) } })
            items.push({ label: Lang.t("trail.extract.to", "Extract To..."), act: function () { fileMenu.askExtractTo(path) } })
        }
        if (!archiveMode && !computerMode && !searchMode)
            items.push({ label: "Compress...", act: function () { fileMenu.askCompress(menuTargets(path)) } })
        items.push(
            { label: Lang.t("trail.cut", "Cut"), hint: "Ctrl+X", act: function () { var t = menuTargets(path); clipList = t.map(function (e) { return e.path }); clipCut = true; statusMsg = "Cut " + (t.length > 1 ? t.length + " items" : t[0].name) } },
            { label: Lang.t("trail.copy", "Copy"), hint: "Ctrl+C", act: function () { var t = menuTargets(path); clipList = t.map(function (e) { return e.path }); clipCut = false; statusMsg = "Copied " + (t.length > 1 ? t.length + " items" : t[0].name) } },
            { label: Lang.t("trail.rename", "Rename"), hint: "F2", act: function () { fileMenu.askRename(path, name) } },
            { label: Lang.t("trail.trash.move", "Move to Trash"), hint: "Del", act: function () { fileMenu.askTrash(menuTargets(path)) } },
            { label: Lang.t("trail.props", "Properties"), hint: "Alt+Enter", act: function () { var e = fmEntry(path); if (e) fileMenu.showProps(e) } })
        fileMenu.openMenu(g.x, g.y, items)
    }
    // Trash entries restore to their recorded original path; the trash background
    // menu can empty the bin after a confirm, like Dolphin's Trash.
    Process { id: trashProc; stdout: StdioCollector { onStreamFinished: win.refreshFolder() } }
    function restoreFromTrash(name) {
        trashProc.command = ["python3", app.helper, "trash-restore", name]
        trashProc.running = true
    }
    function emptyTrash() {
        trashProc.command = ["python3", app.helper, "trash-empty"]
        trashProc.running = true
    }
    function bgMenu(item, x, y) {
        var g = item.mapToItem(fileMenu, x, y)
        if (inTrash) {
            fileMenu.openMenu(g.x, g.y, [
                { label: Lang.t("trail.emptytrash", "Empty Trash"), act: function () { fileMenu.askEmptyTrash() } }
            ])
            return
        }
        fileMenu.openMenu(g.x, g.y, [
            { label: Lang.t("trail.newfolder", "New Folder"), hint: "Ctrl+Shift+N", act: function () { fileMenu.askMkdir() } },
            { label: Lang.t("trail.newtext", "New Text File"), act: function () { fileMenu.askMkfile() } },
            { label: Lang.t("trail.paste", "Paste"), hint: "Ctrl+V", off: clipList.length === 0, act: function () { paste() } },
            { label: Lang.t("trail.undo", "Undo"), hint: "Ctrl+Z", act: function () { undo() } },
            { label: Lang.t("trail.refresh", "Refresh"), hint: "F5", act: function () { refreshFolder() } },
            { label: Lang.t("trail.terminal", "Open Terminal Here"), act: function () { openTerminal() } }
        ])
    }
    Process {
        id: opsProc
        property string op: ""
        stdout: StdioCollector {
            onStreamFinished: {
                var r
                try { r = JSON.parse(text) } catch (e) { r = { ok: false, error: "bad helper reply" } }
                if (r.ok) {
                    if (opsProc.op === "move" && win.clipCut) { win.clipList = []; win.clipCut = false }
                    win.refreshFolder()
                    win.statusMsg = ({ trash: Lang.t("trail.toast.trashed", "Moved to Trash"), copy: Lang.t("trail.toast.copied", "Copied"), move: Lang.t("trail.toast.moved", "Moved"), rename: Lang.t("trail.toast.renamed", "Renamed"), mkdir: Lang.t("trail.toast.created", "Folder created") })[opsProc.op] || Lang.t("trail.toast.done", "Done")
                } else {
                    win.statusMsg = r.error || Lang.t("trail.toast.fail", "That did not work")
                }
            }
        }
    }

    // Opening Trash first makes sure the trash folders exist on disk: a folder
    // model aimed at a missing directory keeps showing the previous folder, and
    // the Trash page would then offer to "restore" files that were never trashed.
    property bool trashReady: false
    property string pendingGo: ""
    Process {
        id: trashEnsureProc
        command: ["python3", app.helper, "trash-ensure"]
        stdout: StdioCollector {
            onStreamFinished: {
                win.trashReady = true
                var p = win.pendingGo
                win.pendingGo = ""
                if (p !== "") win.go(p)
            }
        }
    }
    function go(p) {
        if (p === path) return
        if (p === trashDir && !trashReady) { pendingGo = p; trashEnsureProc.running = true; return }
        hist = hist.slice(0, hi + 1).concat([p]); hi = hist.length - 1; path = p
    }
    function up() {
        if (computerMode) return
        if (archiveMode) {
            if (archiveInner !== "") {
                var i = archiveInner.lastIndexOf("/")
                go("archive:" + archiveFile + (i < 0 ? "" : "!/" + archiveInner.slice(0, i)))
            } else {
                var j = archiveFile.lastIndexOf("/")
                go(j <= 0 ? "/" : archiveFile.slice(0, j))
            }
            return
        }
        if (path === app.home) { go(computerPath); return }
        var i = path.lastIndexOf("/"); go(i <= 0 ? "/" : path.slice(0, i))
    }
    // View override from the band toolbar: cycles tiles, details, icons. Empty means the world's folderView.
    property string viewMode: ""
    // Icon size zoom, per tab: the toolbar slider scales folder/file icons in every
    // view, like Dolphin's icon size slider. 1 is 100%, range 0.6 to 2.
    property real zoom: 1.0
    readonly property string fview: viewMode !== "" ? viewMode : th.folderView
    function cycleView() { var o = ["tiles", "details", "wdetails", "icons"]; viewMode = o[(o.indexOf(fview) + 1) % o.length] }
    // Ctrl+L focuses the address bar, like Explorer's shortcut: the band worlds'
    // address field, or the soft worlds' breadcrumb bar turned editable.
    Shortcut { sequences: ["Ctrl+L"]; onActivated: win.focusAddress() }
    // Dialogs and menus take the keyboard focus with them when they close; hand it
    // back to the pane that owns the key handling, or Delete/F2/typeahead go dead.
    // Shared hover tooltip: menus carry shortcut hints in the item itself; the
    // icon buttons and the tab bar "+" carry them here, like Dolphin's tooltips.
    property string hoverTip: ""
    property point hoverTipAt: Qt.point(0, 0)
    Timer {
        id: tipTimer
        interval: 450
        property string text: ""
        onTriggered: win.hoverTip = text
    }
    function showTip(item, text) {
        if (text === "") return
        tipTimer.text = text
        var p = item.mapToItem(keyPane, 0, item.height + 8)
        hoverTipAt = Qt.point(Math.max(4, Math.min(p.x, keyPane.width - 170)), p.y)
        tipTimer.restart()
    }
    function hideTip() { tipTimer.stop(); tipTimer.text = ""; win.hoverTip = "" }
    function refocusKeys() { keyPane.forceActiveFocus() }
    function focusAddress() {
        if (statusH > 0) { addr.forceActiveFocus(); addr.selectAll() }
        else { addrPill.editing = true; addrSoft.forceActiveFocus(); addrSoft.selectAll() }
    }
    // Open Terminal Here: foot in the current folder (session terminal), with
    // fallbacks in the helper.
    Process { id: termProc; stdout: StdioCollector {} }
    function openTerminal() {
        if (computerMode || archiveMode) return
        termProc.command = ["python3", app.helper, "terminal", path]
        termProc.running = true
    }
    function goTyped(t) {
        t = t.trim()
        if (t === "" || t === "This computer" || t === computerPath) { go(computerPath); return }
        var p = t
        if (p.charAt(0) === "~") p = app.home + p.slice(1)
        if (p.charAt(0) !== "/") return
        pendingTyped = p
        typedProc.command = ["python3", app.helper, "isdir", p]
        typedProc.running = true
    }
    property string pendingTyped: ""
    Process {
        id: typedProc
        stdout: StdioCollector {
            onStreamFinished: {
                var ok = false
                try { ok = JSON.parse(text) === true } catch (e) { console.log("TRAIL isdir parse error " + e) }
                if (ok) win.go(win.pendingTyped)
                else if (win.statusH > 0) win.statusMsg = "Can't find " + win.pendingTyped + " - check the path and try again"
                else { win.pathError = "Can't find " + win.pendingTyped + " - check the path and try again"; pathErrorTimer.restart() }
            }
        }
    }
    function back() { if (hi > 0) { hi--; path = hist[hi] } }
    function forward() { if (hi < hist.length - 1) { hi++; path = hist[hi] } }
    function openEntry(p, isDir) { if (isDir) go(p); else if (isArchiveName(p)) go("archive:" + p); else app.openFile(p) }
    Connections {
        target: app
        function onGotoSerialChanged() { win.go(app.trailGoto) }
        function onDrivesChanged() { win.refreshDriveRows() }
    }
    Component.onCompleted: {
        if (app.start.indexOf("/") === 0) { hist = [app.trailGoto]; path = app.trailGoto }
        tabs = [{ path: path, hist: hist, hi: hi, viewMode: viewMode }]
        win.prefetchRoots()
        win.treeReveal()
    }

    readonly property var places: [
        { label: Lang.t("trail.home", "Home"), icon: "home", path: app.home },
        { label: Lang.t("trail.documents", "Documents"), icon: "docs", path: app.home + "/Documents" },
        { label: Lang.t("trail.downloads", "Downloads"), icon: "downloads", path: app.home + "/Downloads" },
        { label: Lang.t("trail.pictures", "Pictures"), icon: "pictures", path: app.home + "/Pictures" },
        { label: Lang.t("trail.music", "Music"), icon: "music", path: app.home + "/Music" },
        { label: Lang.t("trail.videos", "Videos"), icon: "videos", path: app.home + "/Videos" },
        { label: Lang.t("trail.trash", "Trash"), icon: "trash", path: app.home + "/.local/share/Trash/files" }
    ]
    readonly property var crumbs: {
        var out = [], base, rest
        if (path === computerPath) return [{ label: Lang.t("trail.computer", "This computer"), path: computerPath }]
        if (path.indexOf("archive:") === 0) {
            var b = path.slice(8), i = b.indexOf("!/")
            var file = i < 0 ? b : b.slice(0, i), inner = i < 0 ? "" : b.slice(i + 2)
            var fi = file.lastIndexOf("/")
            out.push({ label: fi < 0 ? file : file.slice(fi + 1), path: "archive:" + file })
            var parts = inner.split("/").filter(function (s2) { return s2.length > 0 })
            var acc = ""
            for (var k = 0; k < parts.length; k++) { acc += (k > 0 ? "/" : "") + parts[k]; out.push({ label: parts[k], path: "archive:" + file + "!/" + acc }) }
            return out
        }
        if (path === app.home || path.indexOf(app.home + "/") === 0) {
            out.push({ label: Lang.t("trail.home", "Home"), path: app.home }); base = app.home; rest = path.slice(app.home.length)
        } else { out.push({ label: "/", path: "/" }); base = ""; rest = path }
        var parts = rest.split("/").filter(function (s) { return s.length > 0 })
        var acc = base
        for (var i = 0; i < parts.length; i++) { acc += "/" + parts[i]; out.push({ label: parts[i], path: acc }) }
        return out
    }
    readonly property string folderTitle: titleFor(path)
    // ---- Quiet Precision tags: sidecar JSON ~/.config/elto/tags.json {"files": {path: [tag, ...]}} ----
    readonly property var tagDefs: [
        { n: "Work", k: "blue", c: th.qpDark ? "#83B7D3" : "#356B8C" },
        { n: "Important", k: "red", c: th.qpDark ? "#D98080" : "#B74747" },
        { n: "Personal", k: "orange", c: "#D9822B" },
        { n: "Garden", k: "green", c: th.qpDark ? "#7CC09B" : "#3A7D5C" },
        { n: "Ideas", k: "yellow", c: "#D9B02B" },
        { n: "Later", k: "purple", c: "#8A6FB5" } ]
    function sbIcon(k, sz) { return "file://" + Quickshell.shellPath("../icons/trail-sidebar/png/" + k + "-" + (sz || 32) + ".png") }
    property var tagMap: ({})
    function tagsOf(p) { return tagMap[p] || [] }
    function tagCount(n) { var c = 0; for (var k in tagMap) if (tagMap[k].indexOf(n) >= 0) c++; return c }
    function toggleTag(p, n) {
        var m = JSON.parse(JSON.stringify(tagMap)); var a = m[p] || []; var i = a.indexOf(n)
        if (i >= 0) a.splice(i, 1); else a.push(n)
        if (a.length) m[p] = a; else delete m[p]
        tagMap = m
        tagsFile.setText(JSON.stringify({ files: m }, null, 1))
    }
    FileView {
        id: tagsFile
        path: Quickshell.env("HOME") + "/.config/elto/tags.json"
        watchChanges: true
        onFileChanged: reload()
        onLoaded: { try { win.tagMap = JSON.parse(text()).files || ({}) } catch (e) { win.tagMap = ({}) } }
        onLoadFailed: win.tagMap = ({})
    }

    // Quiet Precision content art: SVG name (without folder) for a file, by extension.
    function qpFileArt(name) {
        var e = name.lastIndexOf(".") >= 0 ? name.slice(name.lastIndexOf(".") + 1).toLowerCase() : ""
        var m = th.qpDark ? "dark" : "light"
        if (["png", "jpg", "jpeg", "gif", "webp", "svg", "bmp", "avif"].indexOf(e) >= 0) return "picture"
        if (e === "pdf") return "doc-pdf-" + m
        if (["zip", "tar", "gz", "xz", "zst", "7z", "rar", "bz2"].indexOf(e) >= 0) return "doc-zip-" + m
        if (e === "md") return "doc-md-" + m
        if (["odt", "doc", "docx", "rtf"].indexOf(e) >= 0) return "doc-doc-" + m
        if (["txt", "log"].indexOf(e) >= 0) return "doc-txt-" + m
        return "doc-file-" + m
    }
    function fileIcon(name) {
        var e = name.lastIndexOf(".") >= 0 ? name.slice(name.lastIndexOf(".") + 1).toLowerCase() : ""
        if (e === "pdf") return "file-pdf"
        if (["md", "txt", "log", "odt", "doc", "docx", "rtf"].indexOf(e) >= 0) return "file-text"
        if (["zip", "tar", "gz", "xz", "zst", "7z", "rar", "bz2"].indexOf(e) >= 0) return "file-zip"
        if (["png", "jpg", "jpeg", "gif", "webp", "svg", "bmp", "avif"].indexOf(e) >= 0) return "file-image"
        return "file-generic"
    }

    Rectangle {
        id: keyPane
        anchors.fill: parent
        radius: win.contentRadius; color: Qt.alpha(th.surface, th.surfaceAlpha); clip: true
        border.width: 1; border.color: th.divider
        focus: true
        Bevel { th: win.th; z: 10 }
        Rectangle {   // glass sheen, only when the theme asks for glass
            visible: th.glass; z: 9; anchors.fill: parent; radius: win.contentRadius
            border.width: 1; border.color: Qt.alpha(th.surface, 0.85)
            gradient: Gradient { GradientStop { position: 0; color: Qt.alpha(th.surface, 0.35) } GradientStop { position: 0.35; color: "transparent" } }
        }
        Keys.onPressed: function (ev) {
            if (ev.key === Qt.Key_Backspace || (ev.modifiers & Qt.AltModifier && ev.key === Qt.Key_Left)) { win.back(); ev.accepted = true }
            else if (ev.modifiers & Qt.AltModifier && ev.key === Qt.Key_Right) { win.forward(); ev.accepted = true }
            else if (ev.modifiers & Qt.AltModifier && ev.key === Qt.Key_Up) { win.up(); ev.accepted = true }
            else if (ev.modifiers & Qt.AltModifier && ev.key === Qt.Key_Home) { win.go(app.home); ev.accepted = true }
            else if (ev.key === Qt.Key_F5) { win.refreshFolder(); ev.accepted = true }
            else if (ev.modifiers & Qt.ControlModifier && ev.key === Qt.Key_H) { win.showHidden = !win.showHidden; ev.accepted = true }
            else if (ev.modifiers & Qt.ControlModifier && ev.key === Qt.Key_Z) { win.undo(); ev.accepted = true }
            else if (ev.key === Qt.Key_Escape) { fileMenu.closeAll(); ev.accepted = true }
            else if (ev.modifiers & Qt.ControlModifier && ev.key === Qt.Key_T) { win.newTab(); ev.accepted = true }
            else if (ev.modifiers & Qt.ControlModifier && ev.key === Qt.Key_W) { win.closeTab(win.cur); ev.accepted = true }
            else if (ev.modifiers & Qt.ControlModifier && ev.key === Qt.Key_Tab) { win.switchTab((win.cur + 1) % win.tabs.length); ev.accepted = true }
            else if (ev.modifiers & Qt.ControlModifier && ev.key === Qt.Key_Backtab) { win.switchTab((win.cur - 1 + win.tabs.length) % win.tabs.length); ev.accepted = true }
            else if (win.computerMode || win.archiveMode) { ev.accepted = false }
            else if (ev.key === Qt.Key_Delete) { win.trashSelection(); ev.accepted = true }
            else if (ev.key === Qt.Key_F2) { win.renameSelection(); ev.accepted = true }
            else if (ev.modifiers & Qt.ControlModifier && ev.key === Qt.Key_A) { win.selectAll(); ev.accepted = true }
            else if (ev.modifiers & Qt.AltModifier && (ev.key === Qt.Key_Return || ev.key === Qt.Key_Enter)) { win.propsSelection(); ev.accepted = true }
            else if (ev.modifiers & Qt.ControlModifier && ev.key === Qt.Key_C) { win.clipSelection(false); ev.accepted = true }
            else if (ev.modifiers & Qt.ControlModifier && ev.key === Qt.Key_X) { win.clipSelection(true); ev.accepted = true }
            else if (ev.modifiers & Qt.ControlModifier && ev.key === Qt.Key_V) { win.paste(); ev.accepted = true }
            else if ((ev.modifiers & (Qt.ControlModifier | Qt.ShiftModifier)) === (Qt.ControlModifier | Qt.ShiftModifier) && ev.key === Qt.Key_N) { fileMenu.askMkdir(); ev.accepted = true }
            else if (ev.modifiers & Qt.ControlModifier && ev.key === Qt.Key_F) { (win.statusH > 0 ? bandSearchField.edit : searchField.edit).forceActiveFocus(); ev.accepted = true }
            else if (ev.text.length > 0 && ev.text !== "\u0000" && !(ev.modifiers & (Qt.ControlModifier | Qt.AltModifier | Qt.MetaModifier))) { win.typeahead(ev.text); ev.accepted = true }
        }

        // ---- sidebar: look and arrangement follow the world's card art (shape.cardArt) ----
        Rectangle {
            id: side
            readonly property string ca: th.cardArt
            readonly property color sideCol: th.qpOn ? th.surfaceAlt : ca === "paper" ? Qt.alpha(Qt.darker(th.surface, 1.025), th.surfaceAlpha)
                : ca === "w95" ? th.surface
                : ca === "vapor" ? Qt.darker(th.surface, 1.1)
                : ca === "aero" ? Qt.alpha(Qt.lighter(th.surface, 1.12), th.surfaceAlpha)
                : ca === "pearl" ? Qt.alpha(Qt.lighter(th.surface, 1.1), th.surfaceAlpha)
                : ca === "band" ? Qt.hsla(th.selection.hslHue, Math.min(1, th.selection.hslSaturation * 1.1), 0.68, 1)
                : ca === "chrome" ? Qt.darker(th.surface, 1.35)
                : ca === "term" ? "transparent" : "transparent"
            width: th.qpOn ? 208 : 176; height: parent.height
            color: "transparent"
            Gradient {
                id: paneGrad
                GradientStop { position: 0; color: Qt.hsla(th.selection.hslHue, Math.min(1, th.selection.hslSaturation * 1.2), 0.74, 1) }
                GradientStop { position: 1; color: Qt.hsla(th.selection.hslHue, Math.min(1, th.selection.hslSaturation * 1.2), 0.56, 1) }
            }
            Rectangle { anchors.fill: parent; radius: win.contentRadius; color: side.sideCol; gradient: side.ca === "band" ? paneGrad : null }
            Rectangle { anchors { top: parent.top; bottom: parent.bottom; right: parent.right } width: win.contentRadius; color: side.sideCol; gradient: side.ca === "band" ? paneGrad : null }
            Rectangle {   // right edge line, per era
                visible: side.ca !== "paper"
                anchors { top: parent.top; bottom: parent.bottom; right: parent.right }
                width: side.ca === "vapor" || side.ca === "pearl" ? 2 : 1
                color: side.ca === "chrome" ? th.accent : side.ca === "vapor" ? th.text : side.ca === "pearl" ? Qt.alpha("white", 0.9) : side.ca === "w95" ? Qt.darker(th.surface, 1.8) : side.ca === "term" ? th.textMuted : th.divider
            }
            Rectangle {   // glass sheen at the top of aero and pearl panes
                visible: side.ca === "aero" || side.ca === "pearl"; width: parent.width; height: parent.height / 3; radius: win.contentRadius
                gradient: Gradient { GradientStop { position: 0; color: Qt.alpha("white", 0.35) } GradientStop { position: 1; color: "transparent" } }
            }
            // ---- Quiet Precision sidebar: Places / Devices / Tags, Trash pinned at the bottom ----
            Flickable {
                visible: th.qpOn
                anchors { left: parent.left; right: parent.right; top: parent.top; bottom: qpTrash.top; margins: 0 }
                anchors.leftMargin: 8; anchors.rightMargin: 9; anchors.topMargin: 10
                contentWidth: width; contentHeight: qpCol.height + 8; clip: true; boundsBehavior: Flickable.StopAtBounds
                Column {
                    id: qpCol; width: parent.width; spacing: 1
                    QpHead { text: Lang.t("trail.sec.places", "PLACES") }
                    Repeater {
                        model: win.places.slice(0, 6)
                        QpRow { required property var modelData; label: modelData.label; ico: modelData.icon; sel: win.path === modelData.path; onClicked: win.go(modelData.path) }
                    }
                    QpHead { text: Lang.t("trail.sec.devices", "DEVICES") }
                    QpRow { label: Lang.t("trail.computer", "This computer"); ico: "computer"; sel: win.computerMode; onClicked: win.go(win.computerPath) }
                    Repeater {
                        model: app.drives
                        Column {
                            required property var modelData
                            width: qpCol.width
                            visible: modelData.mount !== undefined && modelData.mount !== ""
                            height: visible ? 30 + (modelData.total > 0 ? 8 : 0) : 0
                            QpRow { width: parent.width; label: modelData.name; ico: modelData.removable ? "usb" : "computer"; sel: win.path === modelData.mount; onClicked: win.go(modelData.mount) }
                            Rectangle {
                                visible: modelData.total > 0; x: 38; width: parent.width - 38 - 12; height: 4; radius: 2; color: th.divider
                                Rectangle { width: parent.width * Math.min(1, modelData.used / Math.max(1, modelData.total)); height: 4; radius: 2; color: th.accent }
                            }
                        }
                    }
                    QpHead { text: Lang.t("trail.sec.tags", "TAGS") }
                    Repeater {
                        model: win.tagDefs
                        QpRow { required property var modelData; label: modelData.n; ico: "tag-" + modelData.k; badge: win.tagCount(modelData.n) > 0 ? String(win.tagCount(modelData.n)) : "" }
                    }
                }
            }
            Rectangle { visible: th.qpOn; anchors { left: parent.left; right: parent.right; bottom: qpTrash.top } anchors.leftMargin: 12; anchors.rightMargin: 13; height: 1; color: th.divider }
            Item {
                id: qpTrash; visible: th.qpOn; anchors { left: parent.left; right: parent.right; bottom: parent.bottom } height: th.qpOn ? 46 : 0
                QpRow { x: 8; y: 8; width: parent.width - 17; label: Lang.t("trail.trash", "Trash"); ico: "trash"; sel: win.inTrash; onClicked: win.go(win.trashDir) }
            }
            Flickable {
                visible: !th.qpOn
                anchors.fill: parent; contentWidth: width; contentHeight: sideCol.height + 16
                clip: true; boundsBehavior: Flickable.StopAtBounds
            Column {
                id: sideCol
                x: side.ca === "w95" || side.ca === "term" ? 6 : 12; y: 16; width: parent.width - (side.ca === "w95" || side.ca === "term" ? 12 : 24)
                spacing: side.ca === "w95" || side.ca === "term" || side.ca === "band" ? 0 : side.ca === "paper" ? 4 : 3
                SideHead { label: "Computer"; open: win.compOpen; onToggled: win.compOpen = !win.compOpen }
                SideRow { visible: th.cardArt !== "band" || win.compOpen; label: Lang.t("trail.computer", "This computer"); icon: "computer"; selected: win.computerMode; onClicked: win.go(win.computerPath) }
                Repeater {   // drives: each mounted drive is an expandable tree root, like Explorer's This PC
                    model: win.compRows
                    SideRow {
                        required property var modelData
                        visible: th.cardArt !== "band" || win.compOpen
                        label: modelData.label; icon: modelData.icon
                        selected: win.path === modelData.path
                        tree: true; depth: modelData.depth; hasKids: modelData.hasKids; open: modelData.open
                        onClicked: win.go(modelData.path)
                        onToggled: win.treeToggle(modelData.path)
                    }
                }
                SideFoot { open: win.compOpen }
                SideHead { label: th.cardArt === "band" ? "Other places" : Lang.t("trail.places", "Places"); open: win.placesOpen; onToggled: win.placesOpen = !win.placesOpen }
                Repeater {
                    model: win.placeRows
                    SideRow {
                        required property var modelData
                        visible: th.cardArt !== "band" || win.placesOpen
                        label: modelData.label; icon: modelData.icon
                        selected: win.path === modelData.path
                        tree: true; depth: modelData.depth; hasKids: modelData.hasKids; open: modelData.open
                        onClicked: win.go(modelData.path)
                        onToggled: win.treeToggle(modelData.path)
                    }
                }
                SideFoot { open: win.placesOpen }
                SideHead { visible: th.qpOn; label: "Tags"; open: true }
                Repeater {
                    model: th.qpOn ? win.tagDefs : []
                    Rectangle {
                        required property var modelData
                        width: parent.width; height: 28; radius: 6; color: "transparent"
                        Rectangle { x: 14; anchors.verticalCenter: parent.verticalCenter; width: 10; height: 10; radius: 5; color: modelData.c }
                        Text { x: 38; anchors.verticalCenter: parent.verticalCenter; text: modelData.n; color: th.text; font.family: th.sans; font.pixelSize: 13 }
                        Text { anchors { right: parent.right; rightMargin: 8; verticalCenter: parent.verticalCenter } text: win.tagCount(modelData.n) > 0 ? win.tagCount(modelData.n) : ""; color: th.textMuted; font.family: th.sans; font.pixelSize: 11 }
                    }
                }
                SideHead { label: Lang.t("trail.view.details", "Details"); band: true; open: win.detailsOpen; onToggled: win.detailsOpen = !win.detailsOpen }
                Rectangle {   // details box: what is open right now
                    visible: th.cardArt === "band" && win.detailsOpen
                    width: parent.width; height: 62; color: Qt.lighter(th.selection, 1.18)
                    Rectangle { x: 0; width: 1; height: parent.height; color: th.bandTop }
                    Rectangle { x: parent.width - 1; width: 1; height: parent.height; color: th.bandTop }
                    Rectangle { y: parent.height - 1; width: parent.width; height: 1; color: th.bandTop }
                    Column {
                        x: 10; y: 8; width: parent.width - 20; spacing: 4
                        Text { width: parent.width; elide: Text.ElideRight; text: win.computerMode ? Lang.t("trail.computer", "This computer") : win.folderTitle; color: th.bandBottom; font.family: th.sans; font.bold: true; font.pixelSize: 12 }
                        Text { text: win.computerMode ? "System folder" : "File folder"; color: th.textMuted; font.family: th.sans; font.pixelSize: 11 }
                        Text { text: win.computerMode ? app.drives.length + " drives" : fm.count + " objects"; color: th.textMuted; font.family: th.sans; font.pixelSize: 11 }
                    }
                }
            }
            }
        }

        // ---- status bar (band worlds) ----
        Rectangle {
            visible: win.statusH > 0
            anchors { left: side.right; right: parent.right; bottom: parent.bottom }
            height: win.statusH
            gradient: Gradient { GradientStop { position: 0; color: Qt.lighter(th.selection, 1.25) } GradientStop { position: 1; color: th.selection } }
            Rectangle { width: parent.width; height: 1; color: th.bandTop }
            Text {
                x: 12; anchors.verticalCenter: parent.verticalCenter; color: th.text; font.family: th.sans; font.pixelSize: 11
                text: win.computerMode ? app.drives.length + " drives" : fm.count + " objects"
            }
        }

        // ---- Quiet Precision status bar: flat, surfaceSecondary, 1px top border, count + zoom ----
        Rectangle {
            visible: win.qpBarH > 0
            anchors { left: side.right; right: parent.right; bottom: parent.bottom }
            height: win.qpBarH; color: th.surfaceAlt
            Rectangle { width: parent.width; height: 1; color: th.divider }
            Text {
                x: 12; anchors.verticalCenter: parent.verticalCenter; color: th.textMuted; font.family: th.sans; font.pixelSize: 12
                text: win.computerMode ? Lang.t("trail.status.drives", "{n} drives", { n: app.drives.length }) : Lang.t("trail.status.items", "{n} items", { n: fm.count }) + (win.selSet.length > 0 ? Lang.t("trail.status.selected", ", {n} selected", { n: win.selSet.length }) : "")
            }
            ZoomSlider {
                anchors { right: parent.right; rightMargin: 12; verticalCenter: parent.verticalCenter }
                enabled: !win.computerMode && !win.archiveMode && !win.searchMode
                value: win.zoom
                onSlid: function (v) { win.zoom = v }
            }
        }

        // ---- Quiet Precision details pane (264px, toggled from the toolbar, off by default) ----
        Rectangle {
            id: qpPane
            visible: th.qpOn && win.detailsPane && !win.computerMode
            anchors { right: parent.right; top: parent.top; bottom: parent.bottom; bottomMargin: win.qpBarH }
            width: 264; color: th.surface
            readonly property int si: win.selSet.length === 1 ? win.selSet[0] : -1
            readonly property string fp: si >= 0 ? String(fm.get(si, "filePath")) : win.path
            readonly property string fn: si >= 0 ? String(fm.get(si, "fileName")) : win.folderTitle
            readonly property bool isDir: si >= 0 ? fm.get(si, "fileIsDir") === true : true
            readonly property double sz: si >= 0 ? Number(fm.get(si, "fileSize")) : 0
            readonly property string ext: fn.lastIndexOf(".") >= 0 ? fn.slice(fn.lastIndexOf(".") + 1).toLowerCase() : ""
            readonly property bool isImg: !isDir && ["png", "jpg", "jpeg", "gif", "webp", "bmp"].indexOf(ext) >= 0
            Timer { interval: 1500; running: Quickshell.env("ELTO_GEO_DEBUG") === "2" && qpPane.visible && qpPane.si >= 0; repeat: false; onTriggered: win.toggleTag(qpPane.fp, "Work") }
            function human(b) { return b < 1024 ? b + " B" : b < 1048576 ? Math.round(b / 1024) + " KB" : (Math.round(b / 104857.6) / 10) + " MB" }
            Rectangle { width: 1; height: parent.height; color: th.divider }
            Column {
                x: 16; y: 16; width: parent.width - 32; spacing: 10
                Rectangle {   // preview: radius 8, height 150
                    width: parent.width; height: 150; radius: 8; color: th.surfaceAlt; clip: true
                    Image { visible: qpPane.isImg; anchors.fill: parent; fillMode: Image.PreserveAspectCrop; asynchronous: true
                        source: qpPane.isImg ? "file://" + qpPane.fp : ""; sourceSize.width: 512; sourceSize.height: 320 }
                    FolderArt { th: win.th; visible: !qpPane.isImg && qpPane.isDir; anchors.centerIn: parent; width: 96; height: 96 }
                    Image { visible: !qpPane.isImg && !qpPane.isDir; anchors.centerIn: parent; width: 96; height: 96
                        source: visible ? "file://" + Quickshell.shellPath("icons/qp/" + win.qpFileArt(qpPane.fn) + ".svg") : ""
                        sourceSize.width: 192; sourceSize.height: 192; fillMode: Image.PreserveAspectFit }
                }
                Text { width: parent.width; elide: Text.ElideMiddle; text: qpPane.fn; color: th.text; font.family: th.sans; font.pixelSize: 15; font.weight: Font.DemiBold }
                Text { text: qpPane.isDir ? "Folder" : (qpPane.ext !== "" ? qpPane.ext.toUpperCase() + " file, " : "File, ") + qpPane.human(qpPane.sz); color: th.textMuted; font.family: th.sans; font.pixelSize: 12 }
                Rectangle { width: parent.width; height: 1; color: th.divider }
                Row { width: parent.width; visible: qpPane.si >= 0 && !qpPane.isDir
                    Text { width: parent.width / 2; text: "Modified"; color: th.textMuted; font.family: th.sans; font.pixelSize: 12 }
                    Text { width: parent.width / 2; horizontalAlignment: Text.AlignRight; text: qpPane.si >= 0 ? Qt.formatDateTime(fm.get(qpPane.si, "fileModified"), "d MMM, hh:mm") : ""; color: th.text; font.family: th.sans; font.pixelSize: 12 } }
                Row { width: parent.width
                    Text { width: 70; text: "Location"; color: th.textMuted; font.family: th.sans; font.pixelSize: 12 }
                    Text { width: parent.width - 70; horizontalAlignment: Text.AlignRight; elide: Text.ElideLeft; text: win.path.replace(app.home, "~"); color: th.text; font.family: th.sans; font.pixelSize: 12 } }
                Text { visible: qpPane.si >= 0; text: Lang.t("trail.sec.tags", "TAGS"); color: th.textMuted; font.family: th.sans; font.pixelSize: 11; font.weight: Font.DemiBold; font.letterSpacing: 0.4 }
                Flow { width: parent.width; spacing: 6; visible: qpPane.si >= 0
                    Repeater {
                        model: win.tagDefs
                        Rectangle {
                            required property var modelData
                            readonly property bool on: win.tagsOf(qpPane.fp).indexOf(modelData.n) >= 0
                            height: 22; width: chipT.implicitWidth + 28; radius: 6
                            color: on ? th.surfaceAlt : "transparent"; border.width: on ? 0 : 1; border.color: th.divider
                            Image { x: 6; anchors.verticalCenter: parent.verticalCenter; width: 12; height: 12; source: win.sbIcon("tag-" + modelData.k, 32); opacity: on ? 1 : 0.45; smooth: true }
                            Text { id: chipT; x: 22; anchors.verticalCenter: parent.verticalCenter; text: modelData.n; color: on ? th.text : th.textMuted; font.family: th.sans; font.pixelSize: 11 }
                            MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: win.toggleTag(qpPane.fp, modelData.n) }
                            Component.onCompleted: if (Quickshell.env("ELTO_GEO_DEBUG") === "1") { var p = mapToItem(null, width / 2, height / 2); console.log("GEO chip " + modelData.n + " " + Math.round(p.x) + " " + Math.round(p.y)) }
                        }
                    }
                }
                Row { spacing: 8; visible: qpPane.si >= 0
                    Rectangle { width: 108; height: 32; radius: 8; color: th.accent
                        Text { anchors.centerIn: parent; text: "Open"; color: th.qpDark ? th.surface : "#FFFFFF"; font.family: th.sans; font.pixelSize: 13; font.weight: Font.DemiBold }
                        MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: win.openEntry(qpPane.fp, qpPane.isDir) } }
                    Rectangle { width: 108; height: 32; radius: 8; color: "transparent"; border.width: 1; border.color: th.qpDark ? "#6E7E75" : "#8E968E"; visible: !qpPane.isDir
                        Text { anchors.centerIn: parent; text: "Open with"; color: th.text; font.family: th.sans; font.pixelSize: 13 }
                        MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: fileMenu.askOpenWith(qpPane.fp, qpPane.fn) } }
                }
            }
        }

        // ---- main ----
        Item {
            anchors { left: side.right; right: parent.right; top: parent.top; bottom: parent.bottom; margins: 20; leftMargin: 20; topMargin: 16; bottomMargin: 20 + win.statusH + win.qpBarH; rightMargin: 20 + (qpPane.visible ? qpPane.width : 0) }

            Row {
                id: tabBar
                visible: !th.qpOn || win.tabs.length > 1
                width: parent.width; height: visible ? 32 : 0; spacing: 4
                Repeater {
                    model: win.tabs
                    delegate: Rectangle {
                        id: tabBtn
                        required property int index
                        required property var modelData
                        readonly property bool active: index === win.cur
                        width: Math.min(190, tabLab.implicitWidth + 58); height: 24
                        radius: th.cardArt === "paper" || th.cardArt === "aero" ? th.radiusCard / 2 : 2
                        color: tabBtn.active ? th.surfaceAlt : (tabMa.containsMouse ? Qt.alpha(th.accent, 0.1) : "transparent")
                        border.width: 1; border.color: tabBtn.active ? th.divider : Qt.alpha(th.divider, 0.5)
                        Rectangle { visible: tabBtn.active; anchors { bottom: parent.bottom; left: parent.left; right: parent.right } height: 2; color: th.accent }
                        Text {
                            id: tabLab
                            anchors { left: parent.left; leftMargin: 10; right: tabX.left; rightMargin: 4; verticalCenter: parent.verticalCenter }
                            elide: Text.ElideRight
                            text: win.titleFor(tabBtn.modelData.path); color: th.text
                            font.family: th.sans; font.pixelSize: 12; font.bold: tabBtn.active
                        }
                        Rectangle {
                            id: tabX
                            anchors { right: parent.right; rightMargin: 6; verticalCenter: parent.verticalCenter }
                            width: 18; height: 18; radius: 9
                            color: tabXMa.containsMouse ? Qt.alpha(th.accent, 0.25) : "transparent"
                            LIcon { th: win.th; anchors.centerIn: parent; size: 12; name: "close"; tint: th.text }
                            MouseArea { id: tabXMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: win.closeTab(tabBtn.index) }
                        }
                        MouseArea {
                            id: tabMa
                            anchors { left: parent.left; right: tabX.left; top: parent.top; bottom: parent.bottom }
                            hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                            acceptedButtons: Qt.LeftButton | Qt.MiddleButton
                            onClicked: function (mouse) {
                                if (mouse.button === Qt.MiddleButton) win.closeTab(tabBtn.index)
                                else win.switchTab(tabBtn.index)
                            }
                        }
                    }
                }
                Rectangle {
                    id: plusBtn
                    width: 24; height: 24; radius: th.radiusPill
                    color: plusMa.containsMouse ? Qt.alpha(th.accent, 0.15) : "transparent"
                    border.width: 1; border.color: th.divider
                    Text { anchors.centerIn: parent; text: "+"; color: th.text; font.family: th.sans; font.pixelSize: 16 }
                    MouseArea { id: plusMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                        onClicked: win.newTab(); onEntered: win.showTip(plusBtn, "New tab (Ctrl+T)"); onExited: win.hideTip() }
                }
            }
            // Icon size slider (Dolphin's zoom control): the tab row's right end in
            // every world, left of the menu button where that is shown (the toolbar
            // rows have no room left).
            ZoomSlider {
                id: zoomSlider
                visible: win.qpBarH === 0
                anchors { right: menuBtn.visible ? menuBtn.left : tabBar.right; rightMargin: 6; verticalCenter: tabBar.verticalCenter }
                enabled: !win.computerMode && !win.archiveMode && !win.searchMode
                value: win.zoom
                onSlid: function (v) { win.zoom = v }
            }
            // Menu button: the tab row's right end in soft worlds (the toolbar row
            // there has no room left), the toolbar strip in band worlds.
            NavBtn {
                id: menuBtn
                visible: win.statusH === 0 && !th.qpOn
                width: 24; height: 24
                icon: "menu"; tip: Lang.t("trail.menu", "Menu")
                anchors { right: tabBar.right; verticalCenter: tabBar.verticalCenter }
                enabled: !win.computerMode && !win.archiveMode && !win.searchMode
                onClicked: win.hamburgerMenu(menuBtn)
            }
            Row {
                id: bar
                anchors { top: tabBar.bottom; topMargin: 6 }
                width: parent.width; height: win.statusH > 0 ? 100 : 32; spacing: 8
                NavBtn { visible: win.statusH === 0; icon: "chev-left"; tip: "Back (Alt+Left)"; enabled: win.hi > 0; onClicked: win.back() }
                NavBtn { visible: win.statusH === 0; icon: "chev-right"; tip: "Forward (Alt+Right)"; enabled: win.hi < win.hist.length - 1; onClicked: win.forward() }
                NavBtn { visible: th.qpOn; icon: "chev-up"; tip: "Up (Alt+Up)"; enabled: !win.computerMode; onClicked: win.up() }
                NavBtn { id: newBtn; visible: win.statusH === 0 && !th.qpOn; icon: "folder-new"; enabled: !win.computerMode && !win.archiveMode; onClicked: win.newMenu(newBtn) }
                NavBtn { visible: win.statusH === 0 && !th.qpOn; icon: "cut"; tip: "Cut (Ctrl+X)"; enabled: win.opsSelection; onClicked: win.clipSelection(true) }
                NavBtn { visible: win.statusH === 0 && !th.qpOn; icon: "copy"; tip: "Copy (Ctrl+C)"; enabled: win.opsSelection; onClicked: win.clipSelection(false) }
                NavBtn { visible: win.statusH === 0 && !th.qpOn; icon: "paste"; tip: "Paste (Ctrl+V)"; enabled: win.clipList.length > 0 && !win.computerMode && !win.archiveMode; onClicked: win.paste() }
                NavBtn { visible: win.statusH === 0 && !th.qpOn; icon: "trash"; tip: "Move to Trash (Del)"; enabled: win.opsSelection; onClicked: win.trashSelection() }
                NavBtn { visible: win.statusH === 0 && !th.qpOn; icon: "rename"; tip: "Rename (F2)"; enabled: win.opsSelection; onClicked: win.renameSelection() }
                NavBtn { id: sortBtn; visible: win.statusH === 0 && !th.qpOn; icon: "sort"; enabled: !win.computerMode && !win.archiveMode && !win.searchMode; onClicked: win.sortMenu(sortBtn) }
                NavBtn { id: viewBtn; visible: win.statusH === 0 && !th.qpOn; icon: "docs"; enabled: !win.computerMode && !win.archiveMode && !win.searchMode; onClicked: win.viewMenu(viewBtn) }
            }

            // ---- Quiet Precision toolbar right end: grid/list segmented toggle, sort, menu ----
            Row {
                id: qpRight
                visible: th.qpOn
                anchors { top: bar.top; right: parent.right }
                height: 32; spacing: 6
                Rectangle {   // segmented grid/list toggle: 2 x 34, radius 8, 1px border
                    width: 70; height: 32; radius: 8; color: th.surface; border.width: 1; border.color: th.qpDark ? "#6E7E75" : "#8E968E"
                    Rectangle { x: 1; y: 1; width: 34; height: 30; radius: 7; color: win.fview === "icons" ? th.selection : "transparent" }
                    Rectangle { x: 35; y: 1; width: 34; height: 30; radius: 7; color: win.fview !== "icons" ? th.selection : "transparent" }
                    LIcon { th: win.th; x: 9; anchors.verticalCenter: parent.verticalCenter; size: 16; name: "grid"; tint: th.text }
                    LIcon { th: win.th; x: 44; anchors.verticalCenter: parent.verticalCenter; size: 16; name: "list"; tint: th.text }
                    MouseArea { x: 0; width: 35; height: parent.height; cursorShape: Qt.PointingHandCursor; onClicked: win.viewMode = "icons" }
                    MouseArea { x: 35; width: 35; height: parent.height; cursorShape: Qt.PointingHandCursor; onClicked: win.viewMode = "details" }
                }
                NavBtn { id: qpDet; icon: "panel-right"; tip: "Details"; color: win.detailsPane ? th.selection : "transparent"; enabled: !win.computerMode; onClicked: win.detailsPane = !win.detailsPane }
                NavBtn { id: qpSort; icon: "sort"; tip: "Sort"; enabled: !win.computerMode && !win.archiveMode && !win.searchMode; onClicked: win.sortMenu(qpSort) }
                NavBtn { id: qpMenu; icon: "menu"; tip: Lang.t("trail.menu", "Menu"); enabled: !win.computerMode && !win.archiveMode && !win.searchMode; onClicked: win.hamburgerMenu(qpMenu) }
            }

            // ---- address bar (soft worlds): full width of the main area, like Explorer's.
            // Every breadcrumb segment shows in full and stays clickable; clicking the bar
            // (or Ctrl+L) turns it into an editable path field. Search sits beside it. ----
            Item {
                id: addrRow
                visible: win.statusH === 0
                anchors { top: th.qpOn ? bar.top : bar.bottom; topMargin: th.qpOn ? 0 : 6; left: parent.left; leftMargin: th.qpOn ? 118 : 0; right: th.qpOn ? qpRight.left : parent.right; rightMargin: th.qpOn ? 8 : 0 }
                height: 32
                Rectangle {
                    id: addrPill
                    property bool editing: false
                    width: parent.width - (searchField.visible ? searchField.width + 8 : 0); height: 32; radius: th.radiusPill; color: th.surfaceAlt
                    clip: true
                    Bevel { th: win.th; raised: false }
                    MouseArea {   // the bar itself: click anywhere off a segment to edit the path
                        anchors.fill: parent; enabled: !win.archiveMode; cursorShape: Qt.IBeamCursor
                        onClicked: { addrPill.editing = true; addrSoft.forceActiveFocus(); addrSoft.selectAll() }
                    }
                    Row {
                        visible: !addrPill.editing
                        anchors { left: parent.left; leftMargin: 16; verticalCenter: parent.verticalCenter }
                        spacing: 4
                        Repeater {
                            model: win.crumbs
                            Row {
                                required property int index
                                required property var modelData
                                spacing: 4
                                Text {
                                    visible: index > 0; text: "/"; color: th.textMuted
                                    font.family: th.sans; font.pixelSize: 12
                                }
                                Text {
                                    text: modelData.label; color: th.text
                                    font.family: th.sans; font.pixelSize: 12; font.weight: Font.Medium
                                    MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: win.go(modelData.path) }
                                }
                            }
                        }
                    }
                    TextInput {
                        id: addrSoft
                        visible: addrPill.editing
                        anchors { fill: parent; leftMargin: 16; rightMargin: 12 }
                        verticalAlignment: TextInput.AlignVCenter; clip: true; selectByMouse: true
                        color: th.text; font.family: th.sans; font.pixelSize: 12
                        text: win.computerMode ? Lang.t("trail.computer", "This computer") : win.path
                        onActiveFocusChanged: if (!activeFocus) addrPill.editing = false
                        onAccepted: { addrPill.editing = false; win.goTyped(text); win.refocusKeys() }
                        Keys.onEscapePressed: { addrPill.editing = false; win.refocusKeys() }
                    }
                }
                SearchField {
                    id: searchField
                    anchors { right: parent.right }
                    visible: !th.qpOn || parent.width > 520; width: th.qpOn ? (parent.width > 700 ? 188 : 140) : (parent.width > 1050 ? 188 : 140); enabled: !win.computerMode; opacity: win.computerMode ? 0.45 : 1
                }
            }

            // Band worlds: explorer toolbar with labelled buttons, address field with a Go button.
            Item {
                id: bandBar
                visible: win.statusH > 0
                anchors { top: bar.top; left: parent.left; right: parent.right }
                height: 100
                Rectangle {   // toolbar strip
                    width: parent.width; height: 32; radius: 4
                    gradient: Gradient { GradientStop { position: 0; color: Qt.lighter(th.surface, 1.1) } GradientStop { position: 1; color: th.surfaceAlt } }
                    border.width: 1; border.color: th.divider
                    Row {
                        x: 4; anchors.verticalCenter: parent.verticalCenter; spacing: 4
                        ToolBtn { label: Lang.t("trail.back", "Back"); icon: "chev-left"; tip: "Back (Alt+Left)"; enabled: win.hi > 0; onClicked: win.back() }
                        ToolBtn { label: Lang.t("trail.forward", "Forward"); icon: "chev-right"; tip: "Forward (Alt+Right)"; enabled: win.hi < win.hist.length - 1; onClicked: win.forward() }
                        ToolBtn { label: Lang.t("trail.up", "Up"); icon: "chev-left"; iconRotation: 90; tip: "Up (Alt+Up)"; enabled: !win.computerMode; onClicked: win.up() }
                        Rectangle { width: 1; height: 24; color: th.divider; anchors.verticalCenter: parent.verticalCenter }
                        ToolBtn { id: bandSortBtn; label: "Sort"; icon: "sort"; enabled: !win.computerMode && !win.archiveMode && !win.searchMode; onClicked: win.sortMenu(bandSortBtn) }
                        ToolBtn { id: bandViewBtn; label: Lang.t("trail.view", "View"); icon: "docs"; enabled: !win.computerMode && !win.archiveMode && !win.searchMode; onClicked: win.viewMenu(bandViewBtn) }
                        ToolBtn { id: bandMenuBtn; label: Lang.t("trail.menu", "Menu"); icon: "menu"; enabled: !win.computerMode && !win.archiveMode && !win.searchMode; onClicked: win.hamburgerMenu(bandMenuBtn) }
                        Rectangle { width: 1; height: 24; color: th.divider; anchors.verticalCenter: parent.verticalCenter }
                        SearchField { id: bandSearchField; width: 170; height: 24; enabled: !win.computerMode; opacity: win.computerMode ? 0.45 : 1 }
                    }
                }
                Rectangle {   // operations strip
                    y: 34; width: parent.width; height: 24; radius: 4
                    gradient: Gradient { GradientStop { position: 0; color: Qt.lighter(th.surface, 1.1) } GradientStop { position: 1; color: th.surfaceAlt } }
                    border.width: 1; border.color: th.divider
                    Row {
                        x: 4; anchors.verticalCenter: parent.verticalCenter; spacing: 4
                        ToolBtn { id: bandNewBtn; label: "New"; icon: "folder-new"; enabled: !win.computerMode && !win.archiveMode; onClicked: win.newMenu(bandNewBtn) }
                        Rectangle { width: 1; height: 24; color: th.divider; anchors.verticalCenter: parent.verticalCenter }
                        ToolBtn { label: Lang.t("trail.cut", "Cut"); icon: "cut"; tip: "Cut (Ctrl+X)"; enabled: win.opsSelection; onClicked: win.clipSelection(true) }
                        ToolBtn { label: Lang.t("trail.copy", "Copy"); icon: "copy"; tip: "Copy (Ctrl+C)"; enabled: win.opsSelection; onClicked: win.clipSelection(false) }
                        ToolBtn { label: Lang.t("trail.paste", "Paste"); icon: "paste"; tip: "Paste (Ctrl+V)"; enabled: win.clipList.length > 0 && !win.computerMode && !win.archiveMode; onClicked: win.paste() }
                        ToolBtn { label: "Delete"; icon: "trash"; tip: "Move to Trash (Del)"; enabled: win.opsSelection; onClicked: win.trashSelection() }
                        ToolBtn { label: Lang.t("trail.rename", "Rename"); icon: "rename"; tip: "Rename (F2)"; enabled: win.opsSelection; onClicked: win.renameSelection() }
                    }
                }
                Text { x: 4; y: 75; text: "Address"; color: th.textMuted; font.family: th.sans; font.pixelSize: 11 }
                Rectangle {
                    x: 56; y: 70; width: parent.width - 56 - 64; height: 24; color: th.surface; border.width: 1; border.color: th.bandTop
                    TextInput {
                        id: addr
                        anchors { fill: parent; leftMargin: 8; rightMargin: 8 } verticalAlignment: TextInput.AlignVCenter; clip: true
                        color: th.text; font.family: th.sans; font.pixelSize: 12; selectByMouse: true
                        text: win.computerMode ? Lang.t("trail.computer", "This computer") : win.path
                        onAccepted: win.goTyped(text)
                    }
                }
                Rectangle {   // Go: the primary, green action
                    x: parent.width - 58; y: 70; width: 58; height: 24; radius: 4
                    gradient: Gradient { GradientStop { position: 0; color: Qt.lighter(th.accent, 1.3) } GradientStop { position: 1; color: Qt.darker(th.accent, 1.15) } }
                    border.width: 1; border.color: Qt.darker(th.accent, 1.5)
                    Rectangle { x: 2; y: 2; width: parent.width - 4; height: parent.height / 2 - 2; radius: 3; color: Qt.alpha("white", 0.28) }
                    Text { anchors.centerIn: parent; text: "Go"; color: th.surface; font.family: th.sans; font.bold: true; font.pixelSize: 12 }
                    MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: win.goTyped(addr.text) }
                }
            }

            MouseArea {
                id: bgArea
                anchors { top: rule.bottom; topMargin: 12; left: parent.left; right: parent.right; bottom: parent.bottom }
                acceptedButtons: Qt.RightButton
                enabled: !win.computerMode && !win.archiveMode && !win.searchMode
                onClicked: function (mouse) { win.bgMenu(bgArea, mouse.x, mouse.y) }
            }
            ComputerPage {
                visible: win.computerMode
                anchors { top: addrRow.visible ? addrRow.bottom : bar.bottom; topMargin: 6; left: parent.left; right: parent.right; bottom: parent.bottom }
                app: win.app
            }
            Text {
                id: heading
                visible: !win.computerMode && !th.qpOn
                height: th.qpOn ? 0 : implicitHeight
                anchors { top: addrRow.visible ? addrRow.bottom : bar.bottom; topMargin: th.qpOn ? 6 : 14; left: parent.left }
                text: win.folderTitle; color: th.text
                font.family: th.cardArt === "paper" ? th.serif : th.cardArt === "term" || th.cardArt === "vapor" ? th.mono : th.sans
                font.bold: th.cardArt === "w95" || th.cardArt === "pearl" || th.cardArt === "chrome" || th.cardArt === "band"; font.weight: th.cardArt === "plain" || th.cardArt === "aero" ? Font.Light : font.weight
                font.capitalization: th.cardArt === "chrome" ? Font.AllUppercase : Font.MixedCase; font.pixelSize: 24; renderType: Text.NativeRendering
            }
            Rectangle { id: rule; visible: !win.computerMode; anchors { top: heading.bottom; topMargin: 4; left: parent.left; right: parent.right } height: 1; color: th.divider }

            // Missing-folder error for soft worlds (band worlds use the status bar): short red
            // text floating under the address pill, clearing itself after a few seconds.
            Rectangle {
                visible: win.statusH === 0 && win.pathError !== ""
                z: 150; anchors { top: bar.bottom; topMargin: 6; horizontalCenter: parent.horizontalCenter }
                width: Math.min(parent.width - 32, pathToastText.implicitWidth + 32); height: 24; radius: th.radiusPill
                color: th.surface; border.width: 1; border.color: th.divider
                Text { id: pathToastText; anchors.centerIn: parent; width: Math.min(implicitWidth, parent.width - 24); elide: Text.ElideRight
                    text: win.pathError; color: th.danger; font.family: th.sans; font.pixelSize: 12 }
            }

            FolderListModel {
                id: fm
                folder: "file://" + (win.folderNudge !== "" ? win.folderNudge : (win.computerMode ? app.home : win.path))
                showDirsFirst: true; showDotAndDotDot: false
                showHidden: win.showHidden
                sortReversed: win.sortDesc
                sortField: win.sortKey === "time" ? FolderListModel.Time
                         : win.sortKey === "size" ? FolderListModel.Size
                         : win.sortKey === "type" ? FolderListModel.Type : FolderListModel.Name
                caseSensitive: false
            }
            ArchivePane {
                visible: win.archiveMode
                win: win
                anchors { top: rule.bottom; topMargin: 12; left: parent.left; right: parent.right; bottom: parent.bottom }
            }
            SearchPane {
                visible: win.searchMode
                win: win
                anchors { top: rule.bottom; topMargin: 12; left: parent.left; right: parent.right; bottom: parent.bottom }
            }
            FolderViews {
                id: views
                visible: !win.computerMode && !win.archiveMode && !win.searchMode && win.fview !== "icons"
                win: win; fm: fm
                anchors { top: rule.bottom; topMargin: 12; left: parent.left; right: parent.right; bottom: parent.bottom }
            }
            GridView {
                id: grid
                visible: !win.computerMode && !win.archiveMode && !win.searchMode && win.fview === "icons"
                anchors { top: rule.bottom; topMargin: 12; left: parent.left; right: parent.right; bottom: parent.bottom }
                clip: true; model: fm; cellWidth: Math.round((th.qpOn ? 104 : 120) * win.zoom); cellHeight: Math.round((th.qpOn ? 116 : 112) * win.zoom)
                currentIndex: -1; boundsBehavior: Flickable.StopAtBounds
                delegate: Item {
                    id: cell
                    required property int index
                    required property string fileName
                    required property string filePath
                    required property bool fileIsDir
                    width: grid.cellWidth; height: grid.cellHeight
                    opacity: win.isCut(cell.filePath) ? 0.55 : 1
                    readonly property bool sel: win.isSel(index)
                    Rectangle {   // Quiet Precision: selected cell fill (hover colour), radius 8
                        visible: th.qpOn && (cell.sel || cellMa.containsMouse)
                        anchors { fill: parent; margins: 2 } radius: 8; color: th.selection
                    }
                    Item {   // Quiet Precision art: 72 box, 64 art
                        visible: th.qpOn
                        id: qpArt
                        anchors { top: parent.top; topMargin: Math.round(6 * win.zoom); horizontalCenter: parent.horizontalCenter }
                        width: Math.round(72 * win.zoom); height: width
                        FolderArt { th: win.th; visible: cell.fileIsDir; anchors.centerIn: parent; width: Math.round(64 * win.zoom); height: width; nm: cell.fileName }
                        Image {
                            visible: !cell.fileIsDir && win.qpFileArt(cell.fileName) !== "picture"; anchors.centerIn: parent; width: Math.round(64 * win.zoom); height: width
                            source: visible ? "file://" + Quickshell.shellPath("icons/qp/" + win.qpFileArt(cell.fileName) + ".svg") : ""
                            sourceSize.width: width * 2; sourceSize.height: height * 2; fillMode: Image.PreserveAspectFit; smooth: true
                        }
                        Rectangle {   // pictures: real thumbnail in the spec's white 50x40 radius-5 frame, 1px black 14% border
                            visible: !cell.fileIsDir && win.qpFileArt(cell.fileName) === "picture"
                            anchors.centerIn: parent; width: Math.round(50 * win.zoom); height: Math.round(40 * win.zoom)
                            radius: 5; color: "#FFFFFF"
                            Image {
                                anchors { fill: parent; margins: 1 }
                                source: parent.visible ? "file://" + cell.filePath : ""; asynchronous: true; smooth: true
                                sourceSize.width: Math.max(1, Math.round(width * 2)); sourceSize.height: Math.max(1, Math.round(height * 2))
                                fillMode: Image.PreserveAspectCrop
                            }
                            Rectangle { anchors.fill: parent; radius: 5; color: "transparent"; border.width: 1; border.color: Qt.rgba(0, 0, 0, 0.14) }
                        }
                    }
                    Rectangle {
                        id: tile
                        visible: !th.qpOn
                        anchors { top: parent.top; horizontalCenter: parent.horizontalCenter }
                        width: Math.round((cell.fileIsDir ? 84 : 56) * win.zoom); height: Math.round((cell.fileIsDir ? 78 : 56) * win.zoom)
                        y: Math.round((cell.fileIsDir ? 0 : 11) * win.zoom)
                        radius: th.radiusCard
                        color: cell.sel ? th.selection : (cell.fileIsDir ? "transparent" : th.surfaceAlt)
                        Behavior on color { ColorAnimation { duration: th.ms(120) } }
                        Bevel { th: win.th; visible: !cell.fileIsDir && th.bevel > 0 }
                        FolderArt { th: win.th; visible: cell.fileIsDir; anchors.centerIn: parent; width: Math.round(64 * win.zoom); height: Math.round(56 * win.zoom); nm: cell.fileName }
                        LIcon { th: win.th; visible: !cell.fileIsDir; anchors.centerIn: parent; size: Math.round(26 * win.zoom); name: win.fileIcon(cell.fileName); tint: cell.sel ? th.onSel() : th.text }
                    }
                    Rectangle {   // Quiet Precision label: accent pill when selected
                        visible: th.qpOn
                        anchors { top: qpArt.bottom; topMargin: 4; horizontalCenter: parent.horizontalCenter }
                        width: Math.min(parent.width - 8, qpLab.implicitWidth + 12); height: 18; radius: 4
                        color: cell.sel ? th.accent : "transparent"
                        Text { id: qpLab; anchors.centerIn: parent; width: Math.min(implicitWidth, parent.parent.width - 20); elide: Text.ElideMiddle
                            text: win.displayName(cell.fileName, cell.fileIsDir); color: cell.sel ? (th.qpDark ? th.surface : "#FFFFFF") : th.text; font.family: th.sans; font.pixelSize: 12 }
                    }
                    Text {
                        visible: !th.qpOn
                        anchors { top: tile.bottom; topMargin: Math.round((cell.fileIsDir ? 2 : 8) * win.zoom); horizontalCenter: parent.horizontalCenter }
                        width: parent.width - 12; horizontalAlignment: Text.AlignHCenter; elide: Text.ElideMiddle
                        text: win.displayName(cell.fileName, cell.fileIsDir); color: th.text; font.family: th.sans; font.pixelSize: 12
                    }
                    MouseArea {
                        id: cellMa
                        anchors.fill: parent; hoverEnabled: true
                        acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
                        onClicked: function (mouse) {
                            if (mouse.button === Qt.RightButton) {
                                if (!win.isSel(cell.index)) { win.selLock = true; grid.currentIndex = cell.index; win.selSet = [cell.index]; win.selLock = false }
                                win.entryMenu(cellMa, mouse.x, mouse.y, cell.filePath, cell.fileName, cell.fileIsDir)
                            } else if (mouse.button === Qt.MiddleButton && cell.fileIsDir) {
                                win.newTab(cell.filePath)
                            } else {
                                // Selection first (Shift ranges from the old cursor), then the cursor.
                                win.selLock = true
                                win.clickSel(cell.index, mouse.modifiers)
                                grid.currentIndex = cell.index
                                win.selLock = false
                            }
                        }
                        onDoubleClicked: function (mouse) {
                            if (mouse.button === Qt.LeftButton) win.openEntry(cell.filePath, cell.fileIsDir)
                        }
                    }
                }
                Keys.onReturnPressed: if (currentIndex >= 0) {
                    win.openEntry(fm.get(currentIndex, "filePath"), fm.get(currentIndex, "fileIsDir"))
                }
                onModelChanged: { currentIndex = -1; win.selSet = [] }
                onCurrentIndexChanged: if (!win.selLock && currentIndex >= 0) win.selSet = [currentIndex]
            }
            Connections { target: win; function onPathChanged() { grid.currentIndex = -1; win.selSet = []; win.clearSearch(); win.treeReveal() } }
            Text {
                visible: !win.computerMode && fm.count === 0 && fm.status === FolderListModel.Ready
                anchors.centerIn: grid; text: Lang.t("trail.nothing", "Nothing here"); color: th.textMuted
                font.family: th.sans; font.pixelSize: 14
            }
        }
        FileMenu { id: fileMenu; win: win }

        // Shared tooltip bubble (shortcut hints on the icon buttons and tab "+").
        Rectangle {
            visible: win.hoverTip !== ""
            z: 200; x: win.hoverTipAt.x; y: win.hoverTipAt.y
            width: tipText.implicitWidth + 16; height: 24; radius: th.radiusPill
            color: th.surface; border.width: 1; border.color: th.divider
            Text { id: tipText; anchors.centerIn: parent; text: win.hoverTip; color: th.text; font.family: th.sans; font.pixelSize: 11 }
        }
    }

    component SearchField: Rectangle {
        id: sfield
        property alias edit: sfEdit
        width: 188; height: 32; radius: th.radiusPill; color: th.surfaceAlt
        Bevel { th: win.th; raised: false }
        LIcon { th: win.th; x: 10; anchors.verticalCenter: parent.verticalCenter; size: 12; name: "search"; tint: th.textMuted }
        Text {
            visible: sfEdit.text === "" && !sfEdit.activeFocus
            x: 30; anchors.verticalCenter: parent.verticalCenter
            text: Lang.t("trail.search", "Search this folder"); color: th.textMuted; font.family: th.sans; font.pixelSize: 12
        }
        TextInput {
            id: sfEdit
            anchors { fill: parent; leftMargin: 30; rightMargin: 8 }
            verticalAlignment: TextInput.AlignVCenter; clip: true
            enabled: sfield.enabled
            color: th.text; font.family: th.sans; font.pixelSize: 12; selectByMouse: true
            onTextChanged: { win.searchText = text; searchDebounce.restart() }
            Keys.onEscapePressed: { win.clearSearch(); win.refocusKeys() }
        }
    }
    component SideHead: Item {
        property string label
        property bool open: true
        property bool band: false
        signal toggled()
        readonly property string ca: th.cardArt
        visible: label === "Details" ? ca === "band" : (ca !== "paper" && ca !== "w95")
        width: parent.width; height: visible ? (ca === "pearl" ? 26 : ca === "band" ? 34 : 24) : 0
        Rectangle {   // pearl: gradient bar, vapor: title strip
            visible: parent.ca === "pearl" || parent.ca === "vapor" || parent.ca === "band"; anchors.fill: parent; anchors.topMargin: parent.ca === "band" ? 10 : 2
            radius: parent.ca === "pearl" || parent.ca === "band" ? 8 : 0
            gradient: Gradient {
                orientation: Gradient.Horizontal
                GradientStop { position: 0; color: parent.parent.ca === "band" ? Qt.lighter(th.selection, 1.3) : parent.parent.ca === "pearl" ? Qt.lighter(th.accent, 1.3) : th.accent }
                GradientStop { position: 1; color: parent.parent.ca === "band" ? Qt.darker(th.selection, 1.08) : parent.parent.ca === "pearl" ? th.accent : th.selection } }
        }
        Rectangle {   // band: square off the bottom corners, so only the top is rounded
            visible: parent.ca === "band"; anchors { left: parent.left; right: parent.right; bottom: parent.bottom } height: 10
            gradient: Gradient {
                orientation: Gradient.Horizontal
                GradientStop { position: 0; color: Qt.lighter(th.selection, 1.3) }
                GradientStop { position: 1; color: Qt.darker(th.selection, 1.08) } }
        }
        Text {
            id: ht
            x: parent.ca === "pearl" || parent.ca === "vapor" || parent.ca === "band" ? 8 : 4; anchors.verticalCenter: parent.verticalCenter; anchors.verticalCenterOffset: parent.ca === "band" ? 5 : 0
            text: parent.ca === "term" ? "# " + parent.label.toLowerCase() : parent.ca === "chrome" ? "// " + parent.label : parent.label
            color: parent.ca === "band" ? th.bandBottom : parent.ca === "pearl" || parent.ca === "vapor" ? page_accentText() : parent.ca === "aero" ? Qt.darker(th.accent, 1.5) : parent.ca === "chrome" ? th.accent : th.textMuted
            font.family: parent.ca === "term" || parent.ca === "vapor" ? th.mono : th.sans
            font.pixelSize: parent.ca === "aero" || parent.ca === "band" ? 12 : 12
            font.bold: parent.ca === "pearl" || parent.ca === "chrome" || parent.ca === "vapor" || parent.ca === "band"
            font.capitalization: parent.ca === "chrome" || parent.ca === "plain" ? Font.AllUppercase : Font.MixedCase
            font.letterSpacing: parent.ca === "chrome" ? 2 : parent.ca === "plain" ? 1.5 : 0
        }
        Rectangle {   // band: round collapse button with a chevron
            visible: parent.ca === "band"; width: 16; height: 16; radius: 8; x: parent.width - 22; anchors.verticalCenter: parent.verticalCenter; anchors.verticalCenterOffset: 5
            color: Qt.lighter(th.selection, 1.25); border.width: 1; border.color: th.bandTop
            LIcon { th: win.th; anchors.centerIn: parent; size: 12; name: "chev-left"; tint: th.bandBottom; rotation: parent.parent.open ? 90 : -90 }
        }
        MouseArea { anchors.fill: parent; enabled: parent.ca === "band"; cursorShape: Qt.PointingHandCursor; onClicked: parent.toggled() }
        Rectangle {   // aero: fading rule
            visible: parent.ca === "aero"; x: ht.width + 12; y: 12; width: parent.width - x; height: 1
            gradient: Gradient { orientation: Gradient.Horizontal
                GradientStop { position: 0; color: Qt.alpha(th.accent, 0.6) }
                GradientStop { position: 1; color: Qt.alpha(th.accent, 0) } }
        }
    }
    function page_accentText() { return th.lum(th.accent) < 0.5 ? th.surface : th.text }
    component SideFoot: Rectangle {
        property bool open: true
        visible: th.cardArt === "band" && open
        width: parent.width; height: 10; color: Qt.lighter(th.selection, 1.18)
        Rectangle { x: 0; width: 1; height: parent.height; color: th.bandTop }
        Rectangle { x: parent.width - 1; width: 1; height: parent.height; color: th.bandTop }
        Rectangle { y: parent.height - 1; width: parent.width; height: 1; color: th.bandTop }
    }
    component QpRow: Rectangle {
        id: qr
        property string label
        property string ico
        property bool sel: false
        property string badge: ""
        signal clicked()
        width: parent ? parent.width : 0; height: 30; radius: 6
        color: sel ? th.selection : (qma.containsMouse ? Qt.alpha(th.selection, 0.6) : "transparent")
        Image { x: 10; anchors.verticalCenter: parent.verticalCenter; width: 18; height: 18; source: win.sbIcon(qr.ico, 32); smooth: true; mipmap: true }
        Text { x: 38; anchors.verticalCenter: parent.verticalCenter; width: parent.width - 38 - (qr.badge !== "" ? 28 : 8); elide: Text.ElideRight; text: qr.label; color: th.text; font.family: th.sans; font.pixelSize: 13; font.weight: qr.sel ? Font.Medium : Font.Normal }
        Text { anchors { right: parent.right; rightMargin: 10; verticalCenter: parent.verticalCenter } text: qr.badge; color: th.textMuted; font.family: th.sans; font.pixelSize: 11 }
        MouseArea { id: qma; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: qr.clicked() }
    }
    component QpHead: Text {
        width: parent ? parent.width : 0; height: 26; verticalAlignment: Text.AlignBottom; leftPadding: 10; bottomPadding: 4
        color: th.textMuted; font.family: th.sans; font.pixelSize: 11; font.weight: Font.DemiBold; font.letterSpacing: 0.6
    }

    component SideRow: Rectangle {
        id: row
        property string label
        property string icon
        property bool selected
        property bool tree: false       // folder-tree row: reserve a chevron slot, indent by depth
        property int depth: 0
        property bool hasKids: false
        property bool open: false
        signal toggled()
        readonly property string ca: th.cardArt
        readonly property int baseX: ca === "w95" || ca === "term" ? 6 : 12
        readonly property int treeShift: tree ? 14 + depth * 12 : 0
        readonly property bool solidSel: ca === "paper" || ca === "w95" || ca === "vapor" || ca === "term"
        readonly property color fg: ca === "band" ? (selected ? th.text : th.bandBottom) : !selected ? th.text : ca === "term" ? th.surface : solidSel ? th.onSel() : ca === "pearl" ? page_accentText() : th.text
        signal clicked()
        width: parent.width
        height: ca === "band" ? 28 : ca === "w95" ? 26 : ca === "term" ? 22 : ca === "aero" ? 30 : ca === "vapor" ? 28 : ca === "plain" ? 30 : ca === "paper" ? 34 : 32
        radius: th.qpOn ? 6 : ca === "paper" ? th.radiusCard : ca === "band" ? 0 : ca === "aero" ? 4 : ca === "pearl" ? height / 2 : ca === "chrome" ? 2 : 0
        color: th.qpOn ? (selected ? th.selection : (ma.containsMouse ? Qt.alpha(th.selection, 0.6) : "transparent")) : ca === "band" ? (selected ? Qt.darker(th.selection, 1.06) : Qt.lighter(th.selection, 1.18)) : selected ? (ca === "term" ? th.text : solidSel ? th.selection : ca === "pearl" ? th.accent : ca === "chrome" ? Qt.alpha(th.accent, 0.2) : ca === "aero" ? Qt.alpha(th.accent, 0.22) : "transparent")
                        : (ma.containsMouse ? Qt.alpha(ca === "aero" || ca === "pearl" || ca === "chrome" || ca === "band" ? th.accent : th.text, ca === "paper" ? 0.06 : 0.12) : "transparent")
        border.width: selected ? (ca === "w95" || ca === "aero" ? 1 : ca === "vapor" ? 2 : 0) : (ca === "aero" && ma.containsMouse ? 1 : 0)
        border.color: ca === "band" ? th.bandBottom : ca === "aero" ? Qt.alpha(th.accent, 0.6) : th.text
        Behavior on color { ColorAnimation { duration: th.ms(120) } }
        Rectangle { visible: row.ca === "band"; x: 0; width: 1; height: parent.height; color: th.bandTop }
        Rectangle { visible: row.ca === "band"; x: parent.width - 1; width: 1; height: parent.height; color: th.bandTop }
        Rectangle {   // chrome and plain: marker bar on the selected row
            visible: !th.qpOn && row.selected && (row.ca === "chrome" || row.ca === "plain"); width: row.ca === "chrome" ? 4 : 2; height: parent.height
            color: row.ca === "chrome" ? th.accent : th.text
        }
        LIcon { th: win.th; x: row.baseX + row.treeShift; anchors.verticalCenter: parent.verticalCenter; size: row.ca === "w95" ? 15 : 16; name: row.icon; tint: th.qpOn && row.selected ? th.accent : row.fg }
        Text {
            x: (row.ca === "w95" ? 28 : row.ca === "term" ? 28 : 38) + row.treeShift; anchors.verticalCenter: parent.verticalCenter
            width: parent.width - x - 4; elide: Text.ElideRight
            text: row.ca === "term" ? (row.selected ? "> " : "  ") + row.label : row.label
            color: row.fg
            font.underline: row.ca === "band" && ma.containsMouse
            font.family: row.ca === "term" || row.ca === "vapor" ? th.mono : th.sans
            font.pixelSize: row.ca === "w95" || row.ca === "chrome" || row.ca === "vapor" ? 11 : row.ca === "term" ? 12 : row.ca === "plain" ? 13 : 12
            font.bold: !th.qpOn && (row.ca === "pearl" || row.ca === "chrome" || (row.ca === "plain" && row.selected))
            font.weight: th.qpOn ? (row.selected ? Font.Medium : Font.Normal) : (row.ca === "plain" && !row.selected ? Font.Light : font.weight)
            font.capitalization: row.ca === "chrome" ? Font.AllUppercase : Font.MixedCase
            font.letterSpacing: row.ca === "chrome" ? 1.5 : 0
        }
        MouseArea { id: ma; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: row.clicked() }
        LIcon {   // folder tree: expand/collapse arrow, Explorer style
            visible: row.tree && row.hasKids
            th: win.th; x: row.baseX + row.depth * 12 + 2; anchors.verticalCenter: parent.verticalCenter
            size: 12; name: "chev-left"; tint: row.fg; rotation: row.open ? 90 : -90
        }
        MouseArea {   // the arrow's own click target, so it does not also open the folder
            visible: row.tree && row.hasKids
            x: row.baseX + row.depth * 12 - 3; width: 16; height: parent.height
            cursorShape: Qt.PointingHandCursor; onClicked: row.toggled()
        }
    }
    component ToolBtn: Rectangle {
        id: tb
        property string label
        property string icon
        property string tip: ""
        property real iconRotation: 0
        signal clicked()
        width: lab.width + 38; height: 24; radius: 4
        opacity: enabled ? 1 : 0.45
        gradient: Gradient {
            GradientStop { position: 0; color: tbm.pressed ? Qt.darker(th.surface, 1.08) : Qt.lighter(th.surface, 1.25) }
            GradientStop { position: 1; color: tbm.pressed ? Qt.lighter(th.surface, 1.05) : Qt.darker(th.surface, 1.06) }
        }
        border.width: 1; border.color: tbm.containsMouse && enabled ? th.bandTop : Qt.darker(th.surface, 1.35)
        Rectangle { x: 1; y: parent.height - 2; width: parent.width - 2; height: 1; color: Qt.alpha("black", 0.12) }
        LIcon { th: win.th; x: 8; anchors.verticalCenter: parent.verticalCenter; size: 12; name: tb.icon; tint: th.bandBottom; rotation: tb.iconRotation }
        Text { id: lab; x: 26; anchors.verticalCenter: parent.verticalCenter; text: tb.label; color: th.text; font.family: th.sans; font.pixelSize: 12 }
        MouseArea { id: tbm; anchors.fill: parent; hoverEnabled: true; enabled: tb.enabled; cursorShape: Qt.PointingHandCursor
            onClicked: tb.clicked(); onEntered: win.showTip(tb, tb.tip); onExited: win.hideTip() }
    }
    component NavBtn: Rectangle {
        id: nb
        property string icon
        property string tip: ""
        signal clicked()
        width: 32; height: 32; radius: th.qpOn ? 6 : th.radiusPill; color: th.qpOn ? "transparent" : th.surfaceAlt
        opacity: enabled ? 1 : 0.4
        Bevel { th: win.th; visible: !th.qpOn }
        LIcon { th: win.th; anchors.centerIn: parent; size: 16; name: nb.icon; tint: th.text }
        MouseArea { anchors.fill: parent; enabled: nb.enabled; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
            onClicked: nb.clicked(); onEntered: win.showTip(nb, nb.tip); onExited: win.hideTip() }
    }

    // Icon size slider (Dolphin's zoom control). A plain track, fill and handle:
    // drag or click sets the zoom, snapping to 10% steps; hover/drag shows the %.
    component ZoomSlider: Item {
        id: zs
        property real value: 1
        signal slid(real v)
        width: 118; height: 24
        opacity: enabled ? 1 : 0.4
        function frac() { return (value - 0.6) / 1.4 }
        function tip(v) { return "Icon size " + Math.round(v * 100) + "%" }
        function setFromX(mx) {
            var f = (mx - zoomTrack.x - zoomHandle.width / 2) / (zoomTrack.width - zoomHandle.width)
            var v = Math.round((0.6 + Math.max(0, Math.min(1, f)) * 1.4) * 10) / 10
            if (v !== value) zs.slid(v)
            win.showTip(zs, tip(v))
        }
        Text { anchors { left: parent.left; verticalCenter: parent.verticalCenter } text: "-"; color: th.textMuted; font.family: th.sans; font.pixelSize: 12 }
        Text { anchors { right: parent.right; verticalCenter: parent.verticalCenter } text: "+"; color: th.textMuted; font.family: th.sans; font.pixelSize: 12 }
        Rectangle {
            id: zoomTrack
            anchors { left: parent.left; right: parent.right; verticalCenter: parent.verticalCenter; leftMargin: 14; rightMargin: 14 }
            height: 4; radius: 2; color: th.surfaceAlt
            border.width: th.bevel > 0 ? 1 : 0; border.color: th.divider
            Rectangle { width: Math.max(0, zoomHandle.x + zoomHandle.width / 2 - zoomTrack.x); height: parent.height; radius: 2; color: th.accent }
        }
        Rectangle {
            id: zoomHandle
            width: 12; height: 16; radius: 6
            x: zoomTrack.x + zs.frac() * (zoomTrack.width - width)
            anchors.verticalCenter: parent.verticalCenter
            color: zoomMa.pressed ? th.accent : (zoomMa.containsMouse ? Qt.lighter(th.surface, 1.15) : th.surface)
            border.width: 1; border.color: zoomMa.pressed ? th.accent : th.divider
        }
        MouseArea {
            id: zoomMa
            anchors.fill: parent; enabled: zs.enabled; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
            onPressed: function (mouse) { zs.setFromX(mouse.x) }
            onPositionChanged: function (mouse) { if (pressed) zs.setFromX(mouse.x) }
            onReleased: if (!containsMouse) win.hideTip()
            onEntered: win.showTip(zs, zs.tip(zs.value))
            onExited: win.hideTip()
        }
    }
}
