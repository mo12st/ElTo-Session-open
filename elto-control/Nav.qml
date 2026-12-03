// Navigation + settings table for the unified ElTo Settings app. One table (settings-map.json) drives the
// sidebar, the pages, search and deep links. Old deep links (`elto-control sound` etc.) still resolve.
pragma Singleton
import Quickshell
import Quickshell.Io
import QtQuick

Singleton {
    id: nav

    property var categories: []
    property string current: "home"
    property string sub: ""
    property string query: ""
    property var available: ({})
    property bool listed: false
    property string lastError: ""

    readonly property var legacy: ({
        appearance: ["personalization", "appearance"], widgets: ["personalization", "widgets"], themes: ["personalization", "themes"], sound: ["system", "sound"],
        network: ["network", "network"], bluetooth: ["devices", "bluetooth"], power: ["system", "power"],
        advanced: ["about", "system"], about: ["about", "about"],
        welcome: ["welcome", ""], worlds: ["worlds", ""],
        firewall: ["privacy", "firewall"], antivirus: ["privacy", "antivirus"], storage: ["system", "storage"], backup: ["system", "backup"],
        datetime: ["language", "datetime"], defaultapps: ["apps", "defaultapps"], sysupdate: ["update", "sysupdate"]
    })
    readonly property var navIcons: ({ home: "panels-top-left", welcome: "sparkles", worlds: "globe", system: "monitor", devices: "bluetooth",
        network: "wifi", personalization: "palette", apps: "layout-grid", accounts: "user", language: "languages",
        accessibility: "accessibility", privacy: "shield-check", update: "refresh-cw", about: "info" })
    function go(cat, subPage) { nav.current = cat; nav.sub = subPage || "" ; nav.query = "" }
    function route(id) {
        if (id === "" || id === "home") { go("home", ""); return }
        if (legacy[id] !== undefined) { go(legacy[id][0], legacy[id][1]); return }
        go(id, "")
    }
    function tr(o) { return o === undefined ? "" : (o[I18n.lang] !== undefined ? o[I18n.lang] : o["en"]) }
    function catLabel(id) { if (id === "welcome") return I18n.t("welcome"); if (id === "worlds") return I18n.t("worlds"); for (var i = 0; i < categories.length; i++) if (categories[i].id === id) return tr(categories[i].label); return id }
    function subLabel(pg) {
        for (var i = 0; i < categories.length; i++) for (var j = 0; j < categories[i].items.length; j++)
            if (categories[i].items[j].page === pg) return tr(categories[i].items[j].label)
        return pg
    }
    function category(id) { for (var i = 0; i < categories.length; i++) if (categories[i].id === id) return categories[i]; return null }
    readonly property string title: sub !== "" ? catLabel(current) + "  /  " + subLabel(sub) : (current === "home" ? I18n.t("home") : catLabel(current))
    readonly property var navItems: {
        var a = [{ id: "welcome" }, { id: "worlds" }, { id: "home" }]
        for (var i = 0; i < categories.length; i++) a.push({ id: categories[i].id })
        return a
    }
    function results(q) {
        var out = [], n = q.trim().toLowerCase()
        if (n === "") return out
        for (var i = 0; i < categories.length; i++) for (var j = 0; j < categories[i].items.length; j++) {
            var it = categories[i].items[j]
            var hay = (tr(it.label) + " " + tr(it.desc) + " " + (it.keywords || "") + " " + (it.label ? it.label.en : "")).toLowerCase()
            if (hay.indexOf(n) >= 0) out.push({ cat: categories[i].id, item: it })
        }
        return out
    }
    function ok(item) { if (item.kind === "planned" || item.kind === "info") return false; return item.kind !== "kcm" || !listed || available[item.module] === true }
    // one way to act on a row: a native page opens inside the app, a KDE panel is launched (and an error is shown if it fails)
    function activate(cat, item) {
        if (item.kind === "page") go(cat, item.page)
        else if (ok(item)) { lastError = ""; kcm.command = ["kcmshell6", item.module]; kcm.running = true }
    }

    FileView {
        path: Quickshell.shellPath("settings-map.json")
        blockLoading: true
        onLoaded: { try { nav.categories = JSON.parse(text()).categories || [] } catch (e) { console.log("ELTOCONTROL settings-map parse error " + e) } }
    }
    Process {
        command: ["kcmshell6", "--list"]
        running: true
        stdout: StdioCollector {
            onStreamFinished: {
                var a = {}, lines = text.split("\n")
                for (var i = 0; i < lines.length; i++) { var m = lines[i].trim().split(/\s+/)[0]; if (m !== "") a[m] = true }
                nav.available = a; nav.listed = true
                console.log("ELTOSETTINGS modules listed: " + Object.keys(a).length)
            }
        }
        onExited: code => { if (code !== 0) nav.listed = true }
    }
    Process {
        id: kcm
        stderr: StdioCollector { onStreamFinished: { if (text.trim() !== "") nav.lastError = text.trim().split("\n").slice(-2).join(" ") } }
    }
}
