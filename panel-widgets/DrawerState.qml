// Small shared state between the quick-settings drawer, the notch and the notification popups.
// dnd: Do Not Disturb. Popups are hidden while true (critical ones still show); notifications are still received and tracked.
// The setting survives a panel restart or a new login: it is kept in ~/.local/state/elto/panel-state.json.
pragma Singleton
import Quickshell
import Quickshell.Io
import QtQuick

Singleton {
    id: root
    property bool dnd: false
    property bool stateLoaded: false
    onDndChanged: if (stateLoaded) stateFile.setText(JSON.stringify({ dnd: dnd }))
    FileView {
        id: stateFile
        path: Quickshell.env("HOME") + "/.local/state/elto/panel-state.json"
        onLoaded: { try { root.dnd = !!JSON.parse(text()).dnd } catch (e) {} root.stateLoaded = true }
        onLoadFailed: root.stateLoaded = true
    }
}
