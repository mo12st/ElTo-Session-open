// Home: the device card first (from /proc, no polling: read once), then one card per category that is built.
// Study calls: Windows Settings Home layout; macOS "good defaults" means Home shows facts and shortcuts, not a wall of options.
import Quickshell.Io
import QtQuick

Item {
    id: page
    property string host: ""
    property string cpu: ""
    property string ram: ""
    Process {
        command: ["sh", "-c", "hostname; grep -m1 'model name' /proc/cpuinfo | cut -d: -f2; awk '/MemTotal/{printf \"%.1f GB\\n\", $2/1048576}' /proc/meminfo"]
        running: true
        stdout: StdioCollector {
            onStreamFinished: { var l = text.split("\n"); page.host = l[0] || ""; page.cpu = (l[1] || "").trim(); page.ram = l[2] || "" }
        }
    }
    Flickable {
        anchors { fill: parent; leftMargin: 28; rightMargin: 28 }
        contentHeight: col.implicitHeight + 24
        clip: true
        Column {
            id: col
            width: parent.width
            spacing: 14
            Rectangle {
                width: parent.width; height: 96; radius: Theme.radiusCard; color: Theme.surface; border.width: 1; border.color: Theme.divider
                Column {
                    anchors { left: parent.left; leftMargin: 18; verticalCenter: parent.verticalCenter }
                    spacing: 5
                    Text { text: page.host; color: Theme.text; font.family: Theme.sans; font.pixelSize: 17; font.weight: Font.DemiBold }
                    Text { text: page.cpu + (page.ram !== "" ? "   |   " + page.ram + " RAM" : ""); color: Theme.textMuted; font.family: Theme.sans; font.pixelSize: 13 }
                }
                Text {
                    anchors { right: parent.right; rightMargin: 18; verticalCenter: parent.verticalCenter }
                    text: I18n.t("about"); color: Theme.accent; font.family: Theme.sans; font.pixelSize: 13
                    MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: Nav.go("about", "about") }
                }
            }
            Text { text: I18n.t("categories"); color: Theme.text; font.family: Theme.sans; font.pixelSize: 14; font.weight: Font.DemiBold }
            Flow {
                width: parent.width
                spacing: 12
                Repeater {
                    model: Nav.categories
                    delegate: Rectangle {
                        id: card
                        required property var modelData
                        width: (col.width - 24) / 3; height: 84; radius: Theme.radiusCard; color: Theme.surface
                        border.width: 1; border.color: ma.containsMouse ? Theme.accent : Theme.divider
                        Column {
                            anchors { left: parent.left; leftMargin: 16; right: parent.right; rightMargin: 12; verticalCenter: parent.verticalCenter }
                            spacing: 4
                            Text { width: parent.width; elide: Text.ElideRight; text: Nav.tr(card.modelData.label); color: Theme.text; font.family: Theme.sans; font.pixelSize: 14; font.weight: Font.DemiBold }
                            Text { width: parent.width; elide: Text.ElideRight; text: card.modelData.items.length + " " + I18n.t("settingsCount"); color: Theme.textMuted; font.family: Theme.sans; font.pixelSize: 12 }
                        }
                        MouseArea { id: ma; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: Nav.go(card.modelData.id, "") }
                    }
                }
            }
        }
    }
}
