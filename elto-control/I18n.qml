// English and Egyptian Arabic (ar_EG) strings (i18n.json), picked by Settings.language.
// t(key) falls back to English, then to the key itself, so a missing string never breaks a page.
pragma Singleton
import Quickshell
import Quickshell.Io
import QtQuick

Singleton {
    id: root

    property var strings: ({})

    // "en" (default) or "ar_EG"; the old value "ar" counts as ar_EG. Layout stays left-to-right in every language.
    readonly property string lang: (Settings.language === "ar_EG" || Settings.language === "ar") ? "ar_EG" : "en"
    readonly property bool rtl: false

    function t(key, vars) {
        var l = root.strings[root.lang] || {}
        var e = root.strings["en"] || {}
        var s = l[key] !== undefined ? l[key] : (e[key] !== undefined ? e[key] : key)
        if (vars) for (var k in vars) s = s.split("{" + k + "}").join(String(vars[k]))
        return s
    }

    FileView {
        path: Quickshell.shellPath("i18n.json")
        blockLoading: true
        watchChanges: true
        onFileChanged: reload()
        onLoaded: { try { root.strings = JSON.parse(text()) } catch (e) { console.log("ELTOCONTROL i18n parse error " + e) } }
    }
}
