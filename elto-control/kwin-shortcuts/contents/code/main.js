// ElTo Win+I: KWin global shortcut that asks the session bus for org.elto.Control. The bus starts elto-control through
// dbus-1/services/org.elto.Control.service; the elto-control wrapper does nothing when the app is already open.
registerShortcut("ElToSettings", "Open ElTo Settings", "Meta+I", function () {
    callDBus("org.elto.Control", "/org/elto/Control", "org.elto.Control", "Open");
});
