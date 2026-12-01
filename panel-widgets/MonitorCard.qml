// Desktop monitor card (Step 4): CPU, memory, network and disk with 60 s graphs, pinned top right under the bar.
// Shell code; a world only turns it on (options.monitorCard) and may name four optional graph colors.
import Quickshell
import Quickshell.Wayland
import QtQuick

Scope {
    id: root
    property var stats: null
    readonly property bool on: Theme.monitorCard

    Variants {
        model: root.on ? Quickshell.screens : []
        PanelWindow {
            id: win
            required property var modelData
            screen: modelData
            WlrLayershell.layer: WlrLayer.Bottom
            WlrLayershell.namespace: "elto-monitor"
            exclusionMode: ExclusionMode.Ignore
            anchors { top: true; right: true }
            margins { top: Theme.topBarOn ? Theme.barPillHeight + 20 : Theme.qpOn ? Theme.panelHeight + 12 : 12; right: 12 }
            implicitWidth: 450
            implicitHeight: card.height
            color: "transparent"
            mask: Region { item: card }

            Rectangle {
                id: card
                width: 450
                height: 28 + 2 * 104 + 8 + 24
                radius: Theme.radiusCard + 4
                color: Qt.rgba(Theme.surface.r, Theme.surface.g, Theme.surface.b, 0.80)
                border.width: 1
                border.color: Qt.rgba(Theme.barPillText.r, Theme.barPillText.g, Theme.barPillText.b, 0.28)

                Text {
                    x: 14; y: 10
                    width: 300
                    elide: Text.ElideRight
                    color: Theme.textMuted
                    font.family: Theme.mono
                    font.pixelSize: 12
                    text: root.stats && root.stats.ready && root.stats.d.model
                        ? root.stats.d.model + "  ·  " + Lang.t("monitor.cores", "{n} cores", {n: root.stats.d.cores}) : Lang.t("drawer.na", "n/a")
                }
                Text {
                    anchors { right: parent.right; rightMargin: 14 }
                    y: 10
                    color: Theme.textMuted
                    font.family: Theme.mono
                    font.pixelSize: 12
                    text: Lang.t("monitor.up", "up {t}", {t: (root.stats ? root.stats.up(root.stats.d.uptime) : Lang.t("drawer.na", "n/a"))})
                }

                Grid {
                    x: 12; y: 32
                    columns: 2
                    spacing: 8
                    Repeater {
                        model: [
                            { k: "cpu", label: "CPU", col: "monitorCpu" },
                            { k: "mem", label: "MEM", col: "monitorMem" },
                            { k: "net", label: Lang.t("monitor.net", "NET"), col: "monitorNet" },
                            { k: "disk", label: Lang.t("monitor.disk", "DISK"), col: "monitorDisk" }
                        ]
                        Rectangle {
                            id: cell
                            required property var modelData
                            width: 210; height: 104
                            radius: 10
                            color: Qt.rgba(Theme.surfaceAlt.r, Theme.surfaceAlt.g, Theme.surfaceAlt.b, 0.55)
                            readonly property var s: root.stats
                            readonly property color lc: Theme.monitorColor(modelData.col)
                            readonly property var d: s ? s.d : ({})
                            readonly property string big: !s || !s.ready ? "n/a"
                                : modelData.k === "cpu" ? s.pct(d.cpu)
                                : modelData.k === "mem" ? s.pct(d.memPct)
                                : modelData.k === "net" ? s.rate(d.netDown)
                                : "R " + s.rate(d.diskRead)
                            readonly property string sub: !s || !s.ready ? ""
                                : modelData.k === "cpu" ? (d.temp !== null && d.temp !== undefined ? Math.round(d.temp) + " C" : "")
                                : modelData.k === "mem" ? s.gb(d.memUsed)
                                : modelData.k === "net" ? "up " + s.rate(d.netUp)
                                : "W " + s.rate(d.diskWrite)
                            Text {
                                x: 12; y: 8
                                color: cell.lc
                                font.family: Theme.mono; font.pixelSize: 11; font.weight: Font.DemiBold
                                text: cell.modelData.label
                            }
                            Text {
                                x: 12; y: 24
                                color: Theme.text
                                font.family: Theme.sans; font.pixelSize: 26; font.weight: Font.Bold
                                text: cell.big
                            }
                            Text {
                                anchors { right: parent.right; rightMargin: 12 }
                                y: 40
                                color: Theme.textMuted
                                font.family: Theme.mono; font.pixelSize: 11
                                text: cell.sub
                            }
                            Sparkline {
                                x: 10; y: 66
                                width: parent.width - 20; height: 30
                                lineColor: cell.lc
                                maxValue: cell.modelData.k === "cpu" || cell.modelData.k === "mem" ? 100 : 0
                                values: !cell.s ? [] : cell.modelData.k === "cpu" ? cell.s.cpuHist
                                      : cell.modelData.k === "mem" ? cell.s.memHist
                                      : cell.modelData.k === "net" ? cell.s.netHist : cell.s.diskHist
                            }
                        }
                    }
                }
            }
        }
    }
}
