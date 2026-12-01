// CONCEPT / SPIKE: the ElTo session shell in one Quickshell config: wallpaper, bottom panel, launcher, notifications.
// Run by session/elto-session: quickshell -p panel-widgets/elto-shell.qml
import Quickshell
import QtQuick

ShellRoot {
    Wallpaper {}
    AppDrawer { id: drawer }
    NotificationPopups { id: notifs; quickOpen: quick.open }
    Notch { drawer: drawer }

    // one stats source for the bar pills and the card; its helper runs only while one of them is shown
    SysStats { id: stats; enabled: Theme.topBarOn || Theme.monitorCard || quick.open }
    MonitorCard { stats: stats }
    QuickDrawer { id: quick; stats: stats }
    WallpaperPicker {}
    QpPanel { drawer: drawer; quick: quick }
    QpPowerMenu { id: powermenu }
    QpQuickSettings { ctl: quick; notifs: notifs; power: powermenu }
    TopBar { drawer: drawer; stats: stats; quick: quick }
    Dock { drawer: drawer }
    PolkitDialog {}

    Component.onCompleted: Sound.play("session-start")
}
