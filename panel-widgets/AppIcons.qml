// One place that turns a window's app id into an icon.
// KWin reports whatever app id the client sets, and that is not always the desktop entry id: Trail
// reports "trail", a build may report "trail.desktop" or "org.elto.trail", and a KDE app reports
// "org.kde.dolphin". The taskbar and the dock both ask here, so a window button shows the app's own
// icon whenever the icon theme has one, and only falls back to a generic glyph when nothing resolves.
// Nothing is drawn from this file: it returns an Image.source, or "" for the caller to fall back on.
pragma Singleton
import Quickshell
import QtQuick

Singleton {
    id: root

    function normalize(id) {
        return String(id === undefined || id === null ? "" : id).trim().toLowerCase()
    }

    // the desktop entry behind a window's app id, or null
    function entryFor(appid) {
        var id = root.normalize(appid)
        if (id === "") return null
        var short = id.split(".").pop()
        var direct = [id, id + ".desktop"]
        if (short !== id) {
            direct.push(short)
            direct.push(short + ".desktop")
        }
        for (var d = 0; d < direct.length; d++) {
            var hit = DesktopEntries.byId(direct[d])
            if (hit) return hit
        }
        // then the whole entry list: id, StartupWMClass (what KWin usually reports), or the last id segment
        var all = DesktopEntries.applications.values
        for (var i = 0; i < all.length; i++) {
            var entry = all[i]
            var entryId = root.normalize(entry.id)
            var entryClass = root.normalize(entry.startupClass)
            if (entryId === id || entryId === id + ".desktop") return entry
            if (entryClass !== "" && (entryClass === id || entryClass === short)) return entry
            if (entryId.split(".").pop() === short) return entry
        }
        // last resort: the display name, which is what a hand-made entry often reports
        for (var j = 0; j < all.length; j++) {
            if (root.normalize(all[j].name) === id) return all[j]
        }
        return null
    }

    // Our own apps are Quickshell configs, and Quickshell reports the same app id (org.quickshell) for
    // every one of them unless the config sets //@ pragma AppId. Until each app sets its own, a window
    // with that id is matched by its title against the desktop entry names, which is why every ElTo app
    // sets a title equal to its entry name ("Trail", "Welcome", "ElTo Control").
    function looksDefault(appid) {
        var id = root.normalize(appid)
        return id === "" || id === "org.quickshell" || id === "quickshell" || id === "unknown"
    }

    // the entry whose Name the window title starts with, or null. Longest match wins, so "ElTo Control"
    // beats "ElTo".
    function entryForTitle(title) {
        var t = root.normalize(title)
        if (t === "") return null
        var all = DesktopEntries.applications.values
        var best = null
        var bestLength = 0
        for (var i = 0; i < all.length; i++) {
            var name = root.normalize(all[i].name)
            if (name === "") continue
            // exact, or the title starts with the name and then a separator ("Welcome to ElTo" -> Welcome)
            var hit = t === name
            if (!hit && name.length >= 4 && t.indexOf(name) === 0) {
                var next = t.charAt(name.length)
                hit = next === " " || next === "-" || next === "—" || next === ":" || next === "·"
            }
            if (hit && name.length > bestLength) {
                best = all[i]
                bestLength = name.length
            }
        }
        return best
    }

    // an Image.source for the window's app id, or "" when the icon theme has nothing for it.
    // title is optional: it only matters when the app id is one of Quickshell's defaults.
    function iconFor(appid, title) {
        var entry = root.entryFor(appid)
        if (!entry && root.looksDefault(appid)) entry = root.entryForTitle(title)
        var names = []
        if (entry && entry.icon) names.push(entry.icon)
        var id = root.normalize(appid)
        if (id !== "") {
            names.push(id)
            if (id.indexOf(".") >= 0) names.push(id.split(".").pop())
        }
        if (entry && entry.id) names.push(String(entry.id).replace(/\.desktop$/i, ""))
        for (var i = 0; i < names.length; i++) {
            var name = names[i]
            if (!name) continue
            // iconPath(name, true) returns "" for a missing icon instead of a missing-texture square
            var path = Quickshell.iconPath(name, true)
            if (path !== "" && path !== true) return path
        }
        return ""
    }
}
