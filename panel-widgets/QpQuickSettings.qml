// Quiet Precision quick settings + notification center (concept 03/06). Shown when Theme.qpOn and the legacy QuickDrawer's `open` is true
// (the panel chevron and `quickshell ipc call quickdrawer toggle` still drive that flag).
// Real controls only: Wi-Fi (nmcli), Bluetooth (adapter power), Do not disturb, Mute, volume slider, Settings, Lock, Power menu,
// and the tracked notification list (dismiss, clear all). Night light, airplane, power saver and brightness are left out until they work.
import Quickshell
import Quickshell.Wayland
import Quickshell.Services.Pipewire
import Quickshell.Services.Notifications
import Quickshell.Bluetooth
import Quickshell.Widgets
import QtQuick

Scope {
    id: root
    property var ctl: null          // QuickDrawer: open, wifiRadio, toggleWifi(), exec(), openControl()
    property var notifs: null       // NotificationPopups: .server
    property var power: null        // QpPowerMenu
    readonly property bool shown: Theme.qpOn && ctl !== null && ctl.open
    readonly property PwNode sink: Pipewire.defaultAudioSink
    readonly property bool sinkReady: sink !== null && sink.audio !== null
    PwObjectTracker { objects: root.sink ? [root.sink] : [] }
    readonly property var adapter: Bluetooth.defaultAdapter
    readonly property var list: notifs ? notifs.history : null
    readonly property int count: list ? list.count : 0
    readonly property color onAccent: Theme.dark ? Theme.qpBackground : "#FFFFFF"

    function clearAll() {
        if (!notifs) return
        var v = notifs.server.trackedNotifications.values.slice()
        for (var i = 0; i < v.length; i++) v[i].dismiss()
        notifs.history.clear(); notifs.saveHistory()
    }

    Variants {
        model: root.shown && Quickshell.screens.length > 0 ? [Quickshell.screens[0]] : []
        PanelWindow {
            id: win
            required property var modelData
            screen: modelData
            WlrLayershell.layer: WlrLayer.Top
            WlrLayershell.namespace: "elto-quicksettings"
            WlrLayershell.keyboardFocus: WlrKeyboardFocus.OnDemand
            exclusionMode: ExclusionMode.Ignore
            anchors { top: true; bottom: true; left: true; right: true }
            color: "transparent"
            mask: Region { item: card }
            property bool shown: false
            Component.onCompleted: shown = true

            MouseArea { anchors.fill: parent; onClicked: root.ctl.open = false }

            FocusScope {
                anchors.fill: parent
                focus: true
                Keys.onEscapePressed: root.ctl.open = false

                Rectangle {
                    id: card
                    width: 360
                    height: Math.min(parent.height - Theme.panelHeight - 16, body.implicitHeight + 32)
                    x: parent.width - width - 8
                    y: Theme.panelHeight + 8 - (win.shown ? 0 : 8)
                    opacity: win.shown ? 1 : 0
                    Behavior on opacity { NumberAnimation { duration: Theme.motionMs("quickSettings"); easing.type: Easing.OutQuad } }
                    Behavior on y { NumberAnimation { duration: Theme.motionMs("quickSettings"); easing.type: Easing.OutQuad } }
                    radius: Theme.qpRadii.r8
                    color: Theme.qpSurface
                    border.width: 1
                    border.color: Theme.qpBorder
                    MouseArea { anchors.fill: parent }

                    Column {
                        id: body
                        anchors { left: parent.left; right: parent.right; top: parent.top; margins: 16 }
                        spacing: 12

                        // header
                        Item {
                            width: parent.width; height: 28
                            Text { anchors.verticalCenter: parent.verticalCenter; text: Lang.t("panel.quick_settings", "Quick settings"); font.family: Theme.sans; font.pixelSize: 16; font.weight: Font.DemiBold; color: Theme.qpText }
                            Row {
                                anchors { right: parent.right; verticalCenter: parent.verticalCenter }
                                spacing: 4
                                QpButton { pad: 6; onClicked: root.ctl.openControl(""); LIcon { name: "settings"; size: 16; tint: Theme.qpText; anchors.verticalCenter: parent.verticalCenter } }
                                QpButton { pad: 6; onClicked: { root.ctl.open = false; root.ctl.exec(["loginctl", "lock-session"]) } LIcon { name: "lock"; size: 16; tint: Theme.qpText; anchors.verticalCenter: parent.verticalCenter } }
                                QpButton { pad: 6; onClicked: { root.ctl.open = false; if (root.power) root.power.show() } LIcon { name: "power"; size: 16; tint: Theme.qpText; anchors.verticalCenter: parent.verticalCenter } }
                            }
                        }

                        // toggles
                        Grid {
                            id: tiles
                            width: parent.width
                            columns: 2
                            spacing: 8
                            readonly property real tw: (width - spacing) / 2
                            Repeater {
                                model: [
                                    { k: "wifi", ic: "wifi", label: Lang.t("panel.wifi", "Wi-Fi"), on: root.ctl.wifiRadio === "on", sub: root.ctl.wifiRadio === "on" ? Lang.t("panel.on", "On") : root.ctl.wifiRadio === "off" ? Lang.t("panel.off", "Off") : Lang.t("drawer.na", "Not available"), ok: root.ctl.wifiRadio !== "n/a" },
                                    { k: "bt", ic: "bluetooth", label: Lang.t("panel.bluetooth", "Bluetooth"), on: root.adapter !== null && root.adapter.enabled, sub: root.adapter === null ? Lang.t("drawer.na", "Not available") : (root.adapter.enabled ? Lang.t("panel.on", "On") : Lang.t("panel.off", "Off")), ok: root.adapter !== null },
                                    { k: "dnd", ic: "bell-off", label: Lang.t("drawer.dnd", "Do not disturb"), on: DrawerState.dnd, sub: DrawerState.dnd ? Lang.t("panel.on", "On") : Lang.t("panel.off", "Off"), ok: true },
                                    { k: "mute", ic: "volume-x", label: Lang.t("panel.mute", "Mute"), on: root.sinkReady && root.sink.audio.muted, sub: root.sinkReady ? (root.sink.audio.muted ? Lang.t("panel.muted", "Muted") : Lang.t("panel.sound_on", "Sound on")) : Lang.t("drawer.na", "Not available"), ok: root.sinkReady }
                                ]
                                Rectangle {
                                    id: tile
                                    required property var modelData
                                    width: tiles.tw; height: 64
                                    radius: Theme.qpRadii.r8
                                    opacity: modelData.ok ? 1 : 0.55
                                    color: modelData.on ? (tmouse.containsPress ? Theme.qpAccentHover : Theme.qpAccent) : (tmouse.containsPress ? Theme.qpSurface2 : tmouse.containsMouse ? Theme.qpHover : Theme.qpSurface2)
                                    border.width: tileFocus.activeFocus ? 2 : 0; border.color: Theme.qpFocus
                                    Behavior on color { ColorAnimation { duration: Theme.motionMs("buttonHover") } }
                                    readonly property color fg: modelData.on ? root.onAccent : Theme.qpText
                                    Column {
                                        anchors { left: parent.left; leftMargin: 12; verticalCenter: parent.verticalCenter }
                                        spacing: 4
                                        LIcon { name: tile.modelData.ic; size: 16; tint: tile.fg }
                                        Text { text: tile.modelData.label; font.family: Theme.sans; font.pixelSize: 13; font.weight: Font.DemiBold; color: tile.fg }
                                        Text { text: tile.modelData.sub; font.family: Theme.sans; font.pixelSize: 11; color: tile.fg; opacity: 0.85 }
                                    }
                                    FocusScope { id: tileFocus; anchors.fill: parent; activeFocusOnTab: true; Keys.onReturnPressed: tmouse.clicked(null); Keys.onSpacePressed: tmouse.clicked(null) }
                                    MouseArea {
                                        id: tmouse
                                        anchors.fill: parent; hoverEnabled: true; enabled: tile.modelData.ok
                                        onClicked: {
                                            var k = tile.modelData.k
                                            if (k === "wifi") root.ctl.toggleWifi()
                                            else if (k === "bt") root.adapter.enabled = !root.adapter.enabled
                                            else if (k === "dnd") DrawerState.dnd = !DrawerState.dnd
                                            else if (k === "mute") root.sink.audio.muted = !root.sink.audio.muted
                                        }
                                    }
                                }
                            }
                        }

                        // volume
                        Item {
                            width: parent.width; height: 28
                            visible: root.sinkReady
                            LIcon { id: vic; name: root.sinkReady && root.sink.audio.muted ? "volume-x" : "volume-2"; size: 16; tint: Theme.qpTextSecondary; anchors.verticalCenter: parent.verticalCenter }
                            Rectangle {
                                id: track
                                anchors { left: vic.right; leftMargin: 12; right: parent.right; verticalCenter: parent.verticalCenter }
                                height: 4; radius: 4; color: Theme.qpBorder
                                readonly property real v: root.sinkReady ? Math.max(0, Math.min(1, root.sink.audio.volume)) : 0
                                Rectangle { width: parent.width * track.v; height: parent.height; radius: 4; color: Theme.qpAccent }
                                Rectangle {
                                    x: parent.width * track.v - 8; anchors.verticalCenter: parent.verticalCenter
                                    width: 16; height: 16; radius: 8; color: Theme.qpSurface; border.width: 2; border.color: Theme.qpAccent
                                }
                                MouseArea {
                                    anchors { fill: parent; topMargin: -10; bottomMargin: -10 }
                                    function setV(mx) { if (root.sinkReady) root.sink.audio.volume = Math.max(0, Math.min(1, mx / track.width)) }
                                    onPressed: m => setV(m.x)
                                    onPositionChanged: m => { if (pressed) setV(m.x) }
                                }
                            }
                        }

                        Rectangle { width: parent.width; height: 1; color: Theme.qpBorder }

                        // notifications
                        Item {
                            width: parent.width; height: 24
                            Text { anchors.verticalCenter: parent.verticalCenter; text: Lang.t("panel.notifications", "Notifications"); font.family: Theme.sans; font.pixelSize: 16; font.weight: Font.DemiBold; color: Theme.qpText }
                            Text {
                                anchors { right: parent.right; verticalCenter: parent.verticalCenter }
                                visible: root.count > 0
                                text: Lang.t("panel.clear_all", "Clear all"); font.family: Theme.sans; font.pixelSize: 12; color: Theme.qpAccent
                                MouseArea { anchors { fill: parent; margins: -6 } onClicked: root.clearAll() }
                            }
                        }
                        Text {
                            visible: root.count === 0
                            width: parent.width; height: 40
                            verticalAlignment: Text.AlignVCenter
                            text: Lang.t("panel.no_notifications", "No notifications"); font.family: Theme.sans; font.pixelSize: 13; color: Theme.qpTextSecondary
                        }
                        ListView {
                            id: nlist
                            width: parent.width
                            height: Math.min(contentHeight, 220)
                            clip: true
                            visible: root.count > 0
                            model: root.list
                            spacing: 0
                            delegate: Item {
                                id: row
                                required property var modelData
                                required property int index
                                width: ListView.view.width; height: 56
                                Rectangle { anchors { left: parent.left; right: parent.right; top: parent.top } height: 1; color: Theme.qpBorder }
                                Rectangle {
                                    id: ibox
                                    x: 0; anchors.verticalCenter: parent.verticalCenter
                                    width: 32; height: 32; radius: Theme.qpRadii.r6; color: Theme.qpSurface2
                                    readonly property string appIconSrc: (row.modelData.appIcon && row.modelData.appIcon !== "") ? Quickshell.iconPath(row.modelData.appIcon, true) : ""
                                    IconImage { anchors.centerIn: parent; implicitSize: 20; visible: ibox.appIconSrc !== ""; source: ibox.appIconSrc }
                                    LIcon { anchors.centerIn: parent; visible: ibox.appIconSrc === ""; name: "bell"; size: 16; tint: row.modelData.critical ? Theme.qpDanger : Theme.qpTextSecondary }
                                }
                                Column {
                                    anchors { left: ibox.right; leftMargin: 12; right: xbtn.left; rightMargin: 8; verticalCenter: parent.verticalCenter }
                                    spacing: 2
                                    Text { width: parent.width; text: row.modelData.summary; elide: Text.ElideRight; font.family: Theme.sans; font.pixelSize: 13; font.weight: Font.DemiBold; color: Theme.qpText }
                                    Text { width: parent.width; visible: text !== ""; text: row.modelData.body; elide: Text.ElideRight; maximumLineCount: 1; font.family: Theme.sans; font.pixelSize: 12; color: Theme.qpTextSecondary }
                                }
                                QpButton { id: xbtn; anchors { right: parent.right; verticalCenter: parent.verticalCenter } pad: 6; onClicked: root.list.remove(row.index); LIcon { name: "x"; size: 16; tint: Theme.qpTextSecondary; anchors.verticalCenter: parent.verticalCenter } }
                            }
                        }
                    }
                }
            }
        }
    }
}
