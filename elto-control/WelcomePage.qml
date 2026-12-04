// Welcome section of ElTo Control: what ElTo is, three things to know, and where to go next.
// Replaces the standalone first-run tour window; the tour's text is kept, the app picker is not ported yet.
import Quickshell
import QtQuick

Item {
    id: page
    Flickable {
        anchors { fill: parent; leftMargin: 28; rightMargin: 28 }
        contentHeight: col.implicitHeight + 24
        clip: true
        Column {
            id: col
            width: parent.width
            spacing: 16
            Row {
                spacing: 16
                Image {
                    width: 56; height: 56; fillMode: Image.PreserveAspectFit; asynchronous: true
                    anchors.verticalCenter: parent.verticalCenter
                    source: "file://" + Quickshell.shellPath("../lock/assets/snail.png")
                }
                Column {
                    anchors.verticalCenter: parent.verticalCenter; spacing: 4
                    Text { text: I18n.t("wcTitle"); color: Theme.text; font.family: Theme.sans; font.weight: Font.DemiBold; font.pixelSize: 26 }
                    Text { text: I18n.t("wcTag"); color: Theme.textMuted; font.family: Theme.sans; font.pixelSize: 14 }
                }
            }
            Text {
                width: parent.width; wrapMode: Text.WordWrap; lineHeight: 1.3
                text: I18n.t("wcIntro")
                color: Theme.text; font.family: Theme.sans; font.pixelSize: 14
            }
            Text { text: I18n.t("wcThree"); color: Theme.text; font.family: Theme.sans; font.pixelSize: 14; font.weight: Font.DemiBold }
            Repeater {
                model: [
                    { i: "panels-top-left", h: I18n.t("wcPanelH"), b: I18n.t("wcPanelB") },
                    { i: "layout-grid", h: I18n.t("wcDockH"), b: I18n.t("wcDockB") },
                    { i: "search", h: I18n.t("wcLauncherH"), b: I18n.t("wcLauncherB") }
                ]
                Rectangle {
                    required property var modelData
                    width: col.width; height: 76; radius: Theme.radiusCard; color: Theme.surface; border.width: 1; border.color: Theme.divider
                    Rectangle {   // icon chip: one flat surface, no shadow, the icon carries the accent
                        width: 36; height: 36; radius: Theme.qpOn ? 8 : Theme.radiusCard
                        color: Theme.surfaceAlt
                        anchors { left: parent.left; leftMargin: 16; verticalCenter: parent.verticalCenter }
                        LIcon { anchors.centerIn: parent; name: modelData.i; size: 20; tint: Theme.accent }
                    }
                    Column {
                        x: 64; width: parent.width - 84; anchors.verticalCenter: parent.verticalCenter; spacing: 3
                        Text { text: modelData.h; color: Theme.text; font.family: Theme.sans; font.pixelSize: 14; font.weight: Font.DemiBold }
                        Text { width: parent.width; text: modelData.b; wrapMode: Text.WordWrap; color: Theme.textMuted; font.family: Theme.sans; font.pixelSize: 13 }
                    }
                }
            }
            Text { text: I18n.t("wcMake"); color: Theme.text; font.family: Theme.sans; font.pixelSize: 14; font.weight: Font.DemiBold }
            Row {
                spacing: 10
                PillBtn { label: I18n.t("wcOpenWorlds"); icon: "globe"; primary: true; onClicked: Nav.go("worlds", "") }
                PillBtn { label: I18n.t("wcAppearance"); icon: "palette"; onClicked: Nav.go("personalization", "appearance") }
                PillBtn { label: I18n.t("wcAllSettings"); icon: "layout-grid"; onClicked: Nav.go("home", "") }
            }
            Text { text: I18n.t("wcNote"); color: Theme.textMuted; font.family: Theme.sans; font.pixelSize: 13 }
        }
    }
}
