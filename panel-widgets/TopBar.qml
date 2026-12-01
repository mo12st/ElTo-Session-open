// Pill top bar (Step 3). Shown only when the world asks for it (Theme.topBarOn). One bar per screen.
// Left: app grid, workspaces, focused window. Center: search, clock. Right: battery, status icons.
// CPU, memory and network speed come from SysStats (Step 4); the chevron opens the quick-settings drawer (Step 5). The notification bell is not built yet.
import Quickshell
import Quickshell.Wayland
import Quickshell.Services.UPower
import Quickshell.Services.Pipewire
import Quickshell.Networking
import Quickshell.Bluetooth
import QtQuick

Scope {
    id: root
    property var drawer: null
    property var stats: null
    property var quick: null

    // fullscreen info from the same helper the notch uses; only started while the bar is on and asked to hide
    WindowList { id: wl; enabled: Theme.topBarOn }
    DockSpaces { id: spaces; enabled: Theme.topBarOn }
    readonly property bool fsBlock: Theme.barRespectFullscreen && wl.fullscreenActive

    // focused window
    property string winApp: ""
    property string winTitle: ""
    function refreshFocus() {
        var a = "", t = ""
        for (var i = 0; i < wl.model.count; i++) {
            var m = wl.model.get(i)
            if (m.isActive) { a = m.appid; t = m.title; break }
        }
        winApp = a; winTitle = t
    }
    Connections {
        target: wl.model
        function onCountChanged() { root.refreshFocus() }
        function onDataChanged() { root.refreshFocus() }
    }

    readonly property var battery: UPower.displayDevice
    readonly property bool hasBattery: battery !== null && battery.isPresent
    readonly property bool charging: hasBattery && battery.state === UPowerDeviceState.Charging
    readonly property PwNode sink: Pipewire.defaultAudioSink
    readonly property bool sinkReady: sink !== null && sink.audio !== null
    PwObjectTracker { objects: root.sink ? [root.sink] : [] }
    readonly property bool muted: sinkReady && sink.audio.muted
    readonly property bool wifiUp: {
        if (Networking.backend === NetworkBackendType.None) return false
        var list = Networking.devices.values
        for (var i = 0; i < list.length; i++) if (list[i].connected && list[i].type === DeviceType.Wifi) return true
        return false
    }
    readonly property var adapter: Bluetooth.defaultAdapter

    SystemClock { id: clk; precision: SystemClock.Minutes }

    Variants {
        model: Theme.topBarOn ? Quickshell.screens : []
        PanelWindow {
            id: win
            required property var modelData
            screen: modelData
            readonly property bool narrow: width < 1100
            visible: !root.fsBlock
            WlrLayershell.layer: WlrLayer.Top
            WlrLayershell.namespace: "elto-topbar"
            anchors { top: true; left: true; right: true }
            margins { top: 8; left: 10; right: 10 }
            implicitHeight: Theme.barPillHeight + 8
            exclusiveZone: Theme.barPillHeight + 16
            color: "transparent"

            // left
            Row {
                id: left
                anchors { left: parent.left; verticalCenter: parent.verticalCenter }
                spacing: 8
                BarPill {
                    clickable: true
                    pad: 7
                    onClicked: if (root.drawer) root.drawer.toggle()
                    LIcon { dir: "bar"; name: "grid"; size: 15; tint: Theme.barPillText; anchors.verticalCenter: parent.verticalCenter }
                }
                BarPill {
                    visible: spaces.count > 0
                    pad: 8
                    clickable: true
                    onWheeled: dy => {
                        var n = spaces.count
                        if (n > 0) spaces.switchTo((spaces.currentIndex + (dy < 0 ? 1 : n - 1)) % n)
                    }
                    Repeater {
                        model: spaces.count
                        Rectangle {
                            required property int index
                            readonly property bool cur: index === spaces.currentIndex
                            width: cur ? 34 : 22
                            height: 10
                            radius: 5
                            anchors.verticalCenter: parent.verticalCenter
                            color: cur ? Theme.barPillText : Theme.divider
                            Behavior on width { NumberAnimation { duration: Theme.ms(120) } }
                            MouseArea { anchors.fill: parent; anchors.margins: -4; onClicked: spaces.switchTo(parent.index) }
                        }
                    }
                }
                BarPill {
                    visible: root.winApp !== "" || root.winTitle !== ""
                    Image {
                        width: 16; height: 16
                        anchors.verticalCenter: parent.verticalCenter
                        sourceSize: Qt.size(32, 32)
                        source: Quickshell.iconPath(root.winApp, "application-x-executable")
                    }
                    BarText {
                        text: root.winApp.split(".").pop()
                        font.capitalization: Font.Capitalize
                    }
                    BarText {
                        visible: root.winTitle !== ""
                        text: "·  " + root.winTitle
                        elide: Text.ElideRight
                        width: Math.min(implicitWidth, win.narrow ? 160 : 320)
                    }
                }
            }

            // center
            Row {
                anchors { horizontalCenter: parent.horizontalCenter; verticalCenter: parent.verticalCenter }
                spacing: 8
                BarPill {
                    clickable: true
                    pad: 8
                    onClicked: if (root.drawer) root.drawer.toggle()
                    LIcon { name: "search"; size: 15; tint: Theme.barPillText; anchors.verticalCenter: parent.verticalCenter }
                }
                BarPill {
                    BarText { text: Qt.formatDateTime(clk.date, "h:mm AP  ·  ddd d") }
                }
            }

            // right
            Row {
                anchors { right: parent.right; verticalCenter: parent.verticalCenter }
                spacing: 8
                BarPill {
                    clickable: true
                    pad: 8
                    active: root.quick !== null && root.quick.open
                    onClicked: if (root.quick) root.quick.toggle()
                    LIcon { dir: (root.quick && root.quick.open) ? "bar" : "lucide"; name: root.quick && root.quick.open ? "chevron-up" : "chevron-down"; size: 15; tint: (root.quick && root.quick.open) ? Theme.surface : Theme.barPillText; anchors.verticalCenter: parent.verticalCenter }
                }
                BarPill {
                    visible: root.stats !== null && root.stats.ready && !win.narrow
                    BarText { text: "CPU " + (root.stats ? root.stats.pct(root.stats.d.cpu) : "") }
                }
                BarPill {
                    visible: root.stats !== null && root.stats.ready && !win.narrow
                    BarText { text: "MEM " + (root.stats ? root.stats.pct(root.stats.d.memPct) : "") }
                }
                BarPill {
                    visible: root.hasBattery
                    Row {
                        spacing: 5
                        anchors.verticalCenter: parent.verticalCenter
                        LIcon { dir: "bar"; name: root.charging ? "battery-charging" : "battery"; size: 15; tint: Theme.barPillText; anchors.verticalCenter: parent.verticalCenter }
                        BarText { text: root.hasBattery ? Math.round(root.battery.percentage * 100) + "%" : "" }
                    }
                }
                BarPill {
                    visible: root.stats !== null && root.stats.ready && !win.narrow
                    BarText { text: "↓ " + (root.stats ? root.stats.rate(root.stats.d.netDown) : "") }
                    BarText { text: "↑ " + (root.stats ? root.stats.rate(root.stats.d.netUp) : ""); color: Theme.color("marigold") }
                }
                BarPill {
                    clickable: true
                    onClicked: if (root.sinkReady) root.sink.audio.muted = !root.sink.audio.muted
                    onWheeled: dy => {
                        if (root.sinkReady)
                            root.sink.audio.volume = Math.max(0, Math.min(1, root.sink.audio.volume + (dy > 0 ? 0.05 : -0.05)))
                    }
                    LIcon { name: "wifi"; size: 15; opacity: root.wifiUp ? 1 : 0.4; tint: Theme.barPillText; anchors.verticalCenter: parent.verticalCenter }
                    LIcon { dir: "lucide"; name: "bluetooth"; size: 15; opacity: (root.adapter !== null && root.adapter.enabled) ? 1 : 0.4; tint: Theme.barPillText; anchors.verticalCenter: parent.verticalCenter }
                    LIcon { dir: "lucide"; name: root.muted ? "volume-x" : "volume-2"; size: 15; tint: Theme.barPillText; anchors.verticalCenter: parent.verticalCenter }
                }
            }
        }
    }
}
