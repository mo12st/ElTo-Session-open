// Language for Trail (same file logic as panel-widgets/Lang.qml): English (default) or Egyptian Arabic (ar_EG).
// Reads the "language" value in ~/.config/elto/control.json (the Control app writes it, the file is watched, so a change applies live)
// and the table ../i18n/ar_EG.json. t(key, english, vars): English is the fallback for a missing key. Layout never flips.
pragma Singleton
import Quickshell
import Quickshell.Io
import QtQuick

Singleton {
    id: root

    property var ar: ({})
    property string lang: "en"
    readonly property bool on: lang === "ar_EG" || lang === "ar"

    function t(key, en, vars) {
        var s = (root.on && root.ar[key] !== undefined) ? root.ar[key] : en
        if (vars) for (var k in vars) s = s.split("{" + k + "}").join(String(vars[k]))
        return s
    }

    FileView {
        path: Quickshell.env("HOME") + "/.config/elto/control.json"
        watchChanges: true
        onFileChanged: reload()
        onLoaded: { try { root.lang = JSON.parse(text()).language || "en" } catch (e) { root.lang = "en" } }
        onLoadFailed: root.lang = "en"
    }
    FileView {
        path: (Quickshell.env("ELTO_WORLDS_DIR") || Quickshell.shellPath("../..")) + "/../i18n/ar_EG.json"
        watchChanges: true
        onFileChanged: reload()
        onLoaded: { try { root.ar = JSON.parse(text()) } catch (e) { root.ar = ({}) } }
    }
}
