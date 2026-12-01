// Quiet Precision panel (concept 01): a 40 px full-width bar. Solid surface, 1 px bottom border, no blur, no shadow, one accent.
// Left: ElTo (opens the launcher), workspaces. Center: clock and date. Right: wifi, volume, battery, quick settings chevron.
// Shown when Theme.qpOn. The notification bell is left out until the notification center exists (no dead buttons).
import Quickshell
import Quickshell.Wayland
import Quickshell.Services.UPower
import Quickshell.Services.Pipewire
import Quickshell.Networking
import QtQuick

Scope {
    id: root
    property var drawer: null
    property var quick: null

    DockSpaces { id: spaces; enabled: Theme.qpOn }
    WindowList { id: wl; enabled: Theme.qpOn }
    readonly property bool fsBlock: wl.fullscreenActive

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
    readonly property bool hasWifi: {
        if (Networking.backend === NetworkBackendType.None) return false
        var list = Networking.devices.values
        for (var i = 0; i < list.length; i++) if (list[i].type === DeviceType.Wifi) return true
        return false
    }
    SystemClock { id: clk; precision: SystemClock.Minutes }

    Variants {
        model: Theme.qpOn ? Quickshell.screens : []
        PanelWindow {
            id: win
            required property var modelData
            screen: modelData
            visible: !root.fsBlock
            WlrLayershell.layer: WlrLayer.Top
            WlrLayershell.namespace: "elto-panel"
            anchors { top: true; left: true; right: true }
            implicitHeight: Theme.panelHeight
            exclusiveZone: Theme.panelHeight
            color: Theme.qpSurface

            Rectangle {   // 1 px bottom border
                anchors { left: parent.left; right: parent.right; bottom: parent.bottom }
                height: 1
                color: Theme.qpBorder
            }

            // left
            Row {
                anchors { left: parent.left; leftMargin: 12; verticalCenter: parent.verticalCenter }
                spacing: 8
                QpButton {
                    pad: 6
                    onClicked: if (root.drawer) root.drawer.toggle()
                    Text { text: "ElTo"; font.family: Theme.sans; font.pixelSize: 13; font.weight: Font.DemiBold; color: Theme.qpText; anchors.verticalCenter: parent.verticalCenter }
                }
                Rectangle { width: 1; height: 16; color: Theme.qpBorder; anchors.verticalCenter: parent.verticalCenter; visible: spaces.count > 0 }
                Row {
                    spacing: 4
                    anchors.verticalCenter: parent.verticalCenter
                    Repeater {
                        model: spaces.count
                        QpButton {
                            required property int index
                            readonly property bool cur: index === spaces.currentIndex
                            pad: 0
                            minW: 24
                            active: cur
                            onClicked: spaces.switchTo(index)
                            Text { text: (index + 1).toString(); font.family: Theme.sans; font.pixelSize: 12; font.weight: parent.parent.cur ? Font.DemiBold : Font.Normal; color: parent.parent.cur ? Theme.qpText : Theme.qpTextSecondary; anchors.verticalCenter: parent.verticalCenter }
                        }
                    }
                }
            }

            // center
            Row {
                anchors { horizontalCenter: parent.horizontalCenter; verticalCenter: parent.verticalCenter }
                spacing: 8
                Text { text: Qt.formatDateTime(clk.date, "HH:mm"); font.family: Theme.sans; font.pixelSize: 13; font.weight: Font.DemiBold; color: Theme.qpText; anchors.verticalCenter: parent.verticalCenter }
                Text { text: Qt.formatDateTime(clk.date, "ddd d MMM"); font.family: Theme.sans; font.pixelSize: 12; color: Theme.qpTextSecondary; anchors.verticalCenter: parent.verticalCenter }
            }

            // right
            Row {
                anchors { right: parent.right; rightMargin: 12; verticalCenter: parent.verticalCenter }
                spacing: 4
                QpButton {
                    visible: root.hasWifi
                    pad: 6
                    LIcon { name: "wifi"; size: 16; opacity: root.wifiUp ? 1 : 0.45; tint: Theme.qpText; anchors.verticalCenter: parent.verticalCenter }
                }
                QpButton {
                    pad: 6
                    onClicked: if (root.sinkReady) root.sink.audio.muted = !root.sink.audio.muted
                    onWheeled: dy => { if (root.sinkReady) root.sink.audio.volume = Math.max(0, Math.min(1, root.sink.audio.volume + (dy > 0 ? 0.05 : -0.05))) }
                    LIcon { dir: "lucide"; name: root.muted ? "volume-x" : "volume-2"; size: 16; tint: Theme.qpText; anchors.verticalCenter: parent.verticalCenter }
                }
                QpButton {
                    visible: root.hasBattery
                    pad: 6
                    Row {
                        spacing: 4
                        anchors.verticalCenter: parent.verticalCenter
                        LIcon { dir: "bar"; name: root.charging ? "battery-charging" : "battery"; size: 16; tint: Theme.qpText; anchors.verticalCenter: parent.verticalCenter }
                        Text { text: root.hasBattery ? Math.round(root.battery.percentage * 100) + "%" : ""; font.family: Theme.sans; font.pixelSize: 12; color: Theme.qpTextSecondary; anchors.verticalCenter: parent.verticalCenter }
                    }
                }
                Rectangle { width: 1; height: 16; color: Theme.qpBorder; anchors.verticalCenter: parent.verticalCenter }
                QpButton {
                    pad: 6
                    active: root.quick !== null && root.quick.open
                    onClicked: if (root.quick) root.quick.toggle()
                    LIcon { dir: (root.quick && root.quick.open) ? "lucide" : "bar"; name: (root.quick && root.quick.open) ? "chevron-down" : "chevron-up"; size: 16; tint: Theme.qpText; anchors.verticalCenter: parent.verticalCenter }
                }
            }
        }
    }
}
