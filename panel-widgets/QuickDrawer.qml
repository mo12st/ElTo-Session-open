// Quick-settings drawer (Step 5 v1), opened from the top bar chevron or `quickshell ipc call quickdrawer toggle`.
// Real today: Settings, Lock, Power (confirm tap), volume + mute, Wi-Fi tile (nmcli radio), Bluetooth power,
// audio output name, Look (opens ElTo Control), Do Not Disturb, battery, disk, windows list.
// Dimmed "soon" and inert: brightness, microphone, night light, keep awake.
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Services.UPower
import Quickshell.Services.Pipewire
import Quickshell.Networking
import Quickshell.Bluetooth
import QtQuick

Scope {
    id: root
    property bool open: false
    property var stats: null
    function toggle() { open = !open }
    onOpenChanged: { powerOpen = false; confirm = ""; winOpen = false; if (open) probeWifi.running = true }

    property bool powerOpen: false
    property string confirm: ""
    property bool winOpen: false
    property string wifiRadio: "n/a"      // on | off | n/a

    IpcHandler { target: "quickdrawer"; function toggle(): void { root.toggle() } }

    WindowList { id: wl; enabled: root.open }

    Process { id: run }
    function exec(cmd) { run.command = cmd; run.running = false; run.running = true }
    function openControl(page) { exec(page ? ["elto-control", page] : ["elto-control"]); root.open = false }

    // wifi radio state and toggle go through nmcli; without it (or without NetworkManager) the tile says n/a
    Process {
        id: probeWifi
        command: ["nmcli", "-t", "radio", "wifi"]
        stdout: StdioCollector { onStreamFinished: { var t = text.trim(); root.wifiRadio = (t === "enabled") ? "on" : (t === "disabled") ? "off" : "n/a" } }
        onExited: code => { if (code !== 0) root.wifiRadio = "n/a" }
    }
    Process { id: wifiSet; onExited: probeWifi.running = true }
    function toggleWifi() {
        if (wifiRadio === "n/a") return
        wifiSet.command = ["nmcli", "radio", "wifi", wifiRadio === "on" ? "off" : "on"]
        wifiSet.running = true
    }

    FileView { id: hostFile; path: "/etc/hostname"; blockLoading: true }
    readonly property string user: Quickshell.env("USER") || "user"
    readonly property string host: (hostFile.text() || "").trim()

    readonly property PwNode sink: Pipewire.defaultAudioSink
    readonly property bool sinkReady: sink !== null && sink.audio !== null
    PwObjectTracker { objects: root.sink ? [root.sink] : [] }
    readonly property var battery: UPower.displayDevice
    readonly property bool hasBattery: battery !== null && battery.isPresent
    readonly property var adapter: Bluetooth.defaultAdapter
    readonly property int btConnected: {
        if (adapter === null) return 0
        var list = adapter.devices.values, n = 0
        for (var i = 0; i < list.length; i++) if (list[i].connected) n++
        return n
    }
    readonly property var wifiDev: {
        var list = Networking.devices.values
        for (var i = 0; i < list.length; i++) if (list[i].connected) return list[i]
        return null
    }

    Variants {
        model: root.open && !Theme.qpOn && Quickshell.screens.length > 0 ? [Quickshell.screens[0]] : []
        PanelWindow {
            id: win
            required property var modelData
            screen: modelData
            WlrLayershell.layer: WlrLayer.Top
            WlrLayershell.namespace: "elto-quickdrawer"
            WlrLayershell.keyboardFocus: WlrKeyboardFocus.OnDemand
            exclusionMode: ExclusionMode.Ignore
            anchors { top: true; bottom: true; left: true; right: true }
            color: "transparent"
            mask: Region { item: card }
            property bool shown: false
            Component.onCompleted: shown = true

            MouseArea { anchors.fill: parent; onClicked: root.open = false }

            FocusScope {
                anchors.fill: parent
                focus: true
                Keys.onEscapePressed: root.open = false

                Rectangle {
                    id: card
                    width: 520
                    height: col.implicitHeight + 32
                    x: parent.width - width - 10
                    y: (Theme.topBarOn ? Theme.barPillHeight + 8 + 6 : Theme.qpOn ? Theme.panelHeight + 8 : 12) - (win.shown ? 0 : 14)
                    opacity: win.shown ? 1 : 0
                    Behavior on y { NumberAnimation { duration: Theme.ms(160); easing.type: Easing.OutCubic } }
                    Behavior on opacity { NumberAnimation { duration: Theme.ms(160) } }
                    radius: 22
                    color: Qt.rgba(Theme.surface.r, Theme.surface.g, Theme.surface.b, 0.93)
                    border.width: 2
                    border.color: Theme.barPillBorder
                    MouseArea { anchors.fill: parent }

                    Column {
                        id: col
                        x: 16; y: 16
                        width: parent.width - 32
                        spacing: 10

                        // header
                        Item {
                            width: parent.width; height: 48
                            Rectangle {
                                id: avatar
                                width: 44; height: 44; radius: 22
                                color: "transparent"
                                border.width: 2; border.color: Theme.barPillBorder
                                Text { anchors.centerIn: parent; text: root.user.charAt(0).toUpperCase(); color: Theme.barPillText; font.family: Theme.sans; font.pixelSize: 20; font.weight: Font.Bold }
                            }
                            Column {
                                x: 54; anchors.verticalCenter: parent.verticalCenter
                                Text { text: root.user + (root.host !== "" ? " @ " + root.host : ""); color: Theme.text; font.family: Theme.sans; font.pixelSize: 14; font.weight: Font.DemiBold }
                                Text { text: "KWin  ·  " + Lang.t("drawer.uptime", "up {t}", {t: (root.stats ? root.stats.up(root.stats.d.uptime) : Lang.t("drawer.na", "n/a"))}); color: Theme.textMuted; font.family: Theme.sans; font.pixelSize: 11 }
                            }
                            Row {
                                anchors.right: parent.right
                                anchors.verticalCenter: parent.verticalCenter
                                spacing: 8
                                Repeater {
                                    model: [
                                        { k: "settings", ic: "settings" },
                                        { k: "lock", ic: "lock" },
                                        { k: "power", ic: "power" }
                                    ]
                                    Rectangle {
                                        required property var modelData
                                        width: 40; height: 40; radius: 20
                                        color: (modelData.k === "power" && root.powerOpen) ? Theme.barPillText : Qt.rgba(Theme.surfaceAlt.r, Theme.surfaceAlt.g, Theme.surfaceAlt.b, 0.7)
                                        LIcon { anchors.centerIn: parent; dir: "bar"; name: modelData.ic; size: 18; tint: (modelData.k === "power" && root.powerOpen) ? Theme.surface : Theme.barPillText }
                                        MouseArea {
                                            anchors.fill: parent
                                            onClicked: {
                                                if (modelData.k === "settings") root.openControl("")
                                                else if (modelData.k === "lock") { root.open = false; root.exec(["loginctl", "lock-session"]) }
                                                else { root.powerOpen = !root.powerOpen; root.confirm = "" }
                                            }
                                        }
                                    }
                                }
                            }
                        }

                        // power menu: every action needs a second tap
                        Row {
                            visible: root.powerOpen
                            width: parent.width
                            spacing: 8
                            Repeater {
                                model: [
                                    { k: "sleep", label: Lang.t("drawer.sleep", "Sleep"), cmd: ["systemctl", "suspend"] },
                                    { k: "restart", label: Lang.t("drawer.restart", "Restart"), cmd: ["systemctl", "reboot"] },
                                    { k: "off", label: Lang.t("drawer.shutdown", "Shut down"), cmd: ["systemctl", "poweroff"] }
                                ]
                                DrawerTile {
                                    required property var modelData
                                    width: (col.width - 16) / 3
                                    height: 40
                                    iconDir: "bar"; icon: "power"
                                    title: root.confirm === modelData.k ? Lang.t("drawer.tapagain", "Tap again") : modelData.label
                                    active: root.confirm === modelData.k
                                    onClicked: {
                                        if (root.confirm === modelData.k) { root.open = false; root.exec(modelData.cmd) }
                                        else root.confirm = modelData.k
                                    }
                                }
                            }
                        }

                        // sliders
                        Row {
                            width: parent.width
                            spacing: 12
                            DrawerSlider { width: (col.width - 12) / 2; icon: "sun"; soon: true; value: 0.5 }
                            DrawerSlider {
                                width: (col.width - 12) / 2
                                iconDir: root.sinkReady && root.sink.audio.muted ? "bar" : "lucide"
                                icon: root.sinkReady && root.sink.audio.muted ? "volume-x" : "volume-2"
                                usable: root.sinkReady
                                value: root.sinkReady ? root.sink.audio.volume : 0
                                onMoved: v => { if (root.sinkReady) root.sink.audio.volume = v }
                                onIconClicked: if (root.sinkReady) root.sink.audio.muted = !root.sink.audio.muted
                            }
                        }

                        // tiles
                        Grid {
                            columns: 2
                            spacing: 8
                            width: parent.width
                            DrawerTile {
                                width: (col.width - 8) / 2
                                iconDir: "lucide"; icon: "wifi"
                                title: root.wifiDev ? root.wifiDev.name : "Wi-Fi"
                                sub: root.wifiRadio === "n/a" ? Lang.t("drawer.na", "n/a") : (root.wifiDev ? Lang.t("drawer.wifi.connected", "Connected") : (root.wifiRadio === "on" ? Lang.t("drawer.wifi.onnone", "On, not connected") : Lang.t("drawer.off", "Off")))
                                active: root.wifiRadio === "on"
                                onClicked: root.toggleWifi()
                            }
                            DrawerTile {
                                width: (col.width - 8) / 2
                                icon: "bluetooth"
                                title: "Bluetooth"
                                sub: root.adapter === null ? Lang.t("drawer.na", "n/a") : (!root.adapter.enabled ? Lang.t("drawer.off", "Off") : (root.btConnected > 0 ? Lang.t("drawer.bt.on_n", "On, {n} connected", {n: root.btConnected}) : Lang.t("drawer.bt.on_none", "On, no devices")))
                                active: root.adapter !== null && root.adapter.enabled
                                onClicked: if (root.adapter !== null) root.adapter.enabled = !root.adapter.enabled
                            }
                            DrawerTile {
                                width: (col.width - 8) / 2
                                iconDir: "lucide"; icon: "volume-2"
                                title: root.sinkReady ? (root.sink.nickname || root.sink.description || root.sink.name || Lang.t("drawer.audio", "Audio output")) : Lang.t("drawer.audio", "Audio output")
                                sub: root.sinkReady ? Math.round(root.sink.audio.volume * 100) + "%" : Lang.t("drawer.na", "n/a")
                            }
                            DrawerTile {
                                width: (col.width - 8) / 2
                                icon: "mic"; title: Lang.t("drawer.mic", "Microphone"); soon: true
                            }
                        }
                        Row {
                            width: parent.width
                            spacing: 8
                            DrawerTile { small: true; width: (col.width - 24) / 4; icon: "contrast"; onClicked: root.openControl("appearance") }
                            DrawerTile { small: true; soon: true; width: (col.width - 24) / 4; iconDir: "lucide"; icon: "moon" }
                            DrawerTile { small: true; width: (col.width - 24) / 4; icon: "dnd"; active: DrawerState.dnd; onClicked: DrawerState.dnd = !DrawerState.dnd }
                            DrawerTile { small: true; soon: true; width: (col.width - 24) / 4; icon: "coffee" }
                        }
                        Row {
                            width: parent.width
                            spacing: 8
                            DrawerTile {
                                visible: root.hasBattery
                                width: (col.width - 8) / 2
                                icon: root.hasBattery && root.battery.state === UPowerDeviceState.Charging ? "battery-charging" : "battery"
                                title: Lang.t("drawer.battery", "Battery")
                                sub: root.hasBattery ? Math.round(root.battery.percentage * 100) + "%" + (root.battery.state === UPowerDeviceState.Charging ? ", " + Lang.t("drawer.charging", "charging") : "") : ""
                            }
                            DrawerTile {
                                width: root.hasBattery ? (col.width - 8) / 2 : col.width
                                icon: "drive"
                                title: Lang.t("drawer.root", "/ (root)")
                                sub: root.stats && root.stats.d.diskTotal
                                    ? Lang.t("drawer.disk.of", "{a} of {b}", {a: root.stats.gb(root.stats.d.diskUsed), b: root.stats.gb(root.stats.d.diskTotal)}) + ", " + Math.round(100 * root.stats.d.diskUsed / root.stats.d.diskTotal) + "%"
                                    : Lang.t("drawer.na", "n/a")
                            }
                        }

                        // windows
                        Rectangle {
                            width: parent.width
                            height: 40
                            radius: 12
                            color: Qt.rgba(Theme.surfaceAlt.r, Theme.surfaceAlt.g, Theme.surfaceAlt.b, 0.55)
                            Row {
                                x: 10; anchors.verticalCenter: parent.verticalCenter; spacing: 6
                                Repeater {
                                    model: Math.min(4, wl.model.count)
                                    Image {
                                        required property int index
                                        width: 18; height: 18
                                        sourceSize: Qt.size(36, 36)
                                        source: Quickshell.iconPath(wl.model.get(index).appid, "application-x-executable")
                                    }
                                }
                                Text {
                                    anchors.verticalCenter: parent.verticalCenter
                                    text: wl.model.count === 1 ? Lang.t("drawer.window.one", "1 window") : Lang.t("drawer.window.many", "{n} windows", {n: wl.model.count})
                                    color: Theme.text; font.family: Theme.sans; font.pixelSize: 13; font.weight: Font.DemiBold
                                }
                            }
                            LIcon { anchors { right: parent.right; rightMargin: 12; verticalCenter: parent.verticalCenter } name: "chevron-down"; size: 16; tint: Theme.textMuted; rotation: root.winOpen ? 180 : 0 }
                            MouseArea { anchors.fill: parent; onClicked: root.winOpen = !root.winOpen }
                        }
                        Column {
                            visible: root.winOpen
                            width: parent.width
                            spacing: 4
                            Repeater {
                                model: root.winOpen ? Math.min(8, wl.model.count) : 0
                                DrawerTile {
                                    required property int index
                                    width: col.width
                                    height: 34
                                    iconDir: "bar"; icon: "grid"
                                    title: wl.model.get(index).title || wl.model.get(index).appid
                                    active: wl.model.get(index).isActive
                                    onClicked: { wl.activate(wl.model.get(index).uuid); root.open = false }
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}
