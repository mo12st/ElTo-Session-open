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
                    width: 64; height: 64; fillMode: Image.PreserveAspectFit; asynchronous: true
                    source: "file://" + Quickshell.shellPath("../lock/assets/snail.png")
                }
                Column {
                    anchors.verticalCenter: parent.verticalCenter; spacing: 4
                    Text { text: "Welcome to ElTo"; color: Theme.text; font.family: Theme.serif; font.pixelSize: 30 }
                    Text { text: "Calm, quick, and yours to change."; color: Theme.textMuted; font.family: Theme.sans; font.pixelSize: 14 }
                }
            }
            Text {
                width: parent.width; wrapMode: Text.WordWrap; lineHeight: 1.3
                text: "ElTo is a desktop shaped like a small world of its own. Everything you need to set it up is in this one window: Settings on the left, Worlds for looks, and this page for a start."
                color: Theme.text; font.family: Theme.sans; font.pixelSize: 14
            }
            Text { text: "Three things to know"; color: Theme.text; font.family: Theme.sans; font.pixelSize: 14; font.weight: Font.DemiBold }
            Repeater {
                model: [
                    { i: "panels-top-left", h: "The panel", b: "At the top: your workspaces, the clock, and the quick controls for sound, network and battery." },
                    { i: "layout-grid", h: "The dock", b: "At the bottom: your pinned apps. Every open window appears there too." },
                    { i: "search", h: "The launcher", b: "Press the Super key to open every installed app in one grid, with search." }
                ]
                Rectangle {
                    required property var modelData
                    width: col.width; height: 72; radius: Theme.radiusCard; color: Theme.surface; border.width: 1; border.color: Theme.divider
                    LIcon { x: 18; anchors.verticalCenter: parent.verticalCenter; name: modelData.i; size: 22; tint: Theme.accent }
                    Column {
                        x: 58; width: parent.width - 76; anchors.verticalCenter: parent.verticalCenter; spacing: 3
                        Text { text: modelData.h; color: Theme.text; font.family: Theme.sans; font.pixelSize: 14; font.weight: Font.DemiBold }
                        Text { width: parent.width; text: modelData.b; wrapMode: Text.WordWrap; color: Theme.textMuted; font.family: Theme.sans; font.pixelSize: 13 }
                    }
                }
            }
            Text { text: "Make it yours"; color: Theme.text; font.family: Theme.sans; font.pixelSize: 14; font.weight: Font.DemiBold }
            Row {
                spacing: 10
                PillBtn { label: "Open Worlds"; icon: "globe"; primary: true; onClicked: Nav.go("worlds", "") }
                PillBtn { label: "Appearance"; icon: "palette"; onClicked: Nav.go("personalization", "appearance") }
                PillBtn { label: "All settings"; icon: "layout-grid"; onClicked: Nav.go("home", "") }
            }
            Text { text: "Nothing here is permanent. Try things; ElTo forgives."; color: Theme.textMuted; font.family: Theme.sans; font.pixelSize: 13 }
        }
    }
}
