// System page: opens the real KDE settings modules that ship with the ISO (kcmshell6) for the things
// ElTo Control has no page of its own for. No daemon, no new state. A module that is missing or fails
// shows its error text on the row instead of doing nothing.
import Quickshell
import Quickshell.Io
import QtQuick

Item {
    id: page
    anchors.fill: parent

    property string lastError: ""
    Process {
        id: run
        stderr: StdioCollector { onStreamFinished: { if (text.trim() !== "") page.lastError = text.trim().split("\n").slice(-2).join(" ") } }
    }
    function open(mod) { page.lastError = ""; run.command = ["kcmshell6", mod]; run.running = true }

    readonly property var rows: [
        { key: "sysLanguage", mod: "kcm_regionandlang" },
        { key: "sysUsers",    mod: "kcm_users" },
        { key: "sysDefaults", mod: "kcm_componentchooser" },
        { key: "sysFonts",    mod: "kcm_fonts" }
    ]

    Column {
        x: 28; y: 4; width: parent.width - 56; spacing: 10
        Repeater {
            model: page.rows
            delegate: Rectangle {
                required property var modelData
                width: parent.width; height: 52; radius: Theme.radiusCard; color: Theme.surfaceAlt
                Text {
                    anchors { left: parent.left; leftMargin: 18; verticalCenter: parent.verticalCenter }
                    text: I18n.t(modelData.key)
                    color: Theme.text; font.family: Theme.sans; font.pixelSize: 14
                }
                Rectangle {
                    anchors { right: parent.right; rightMargin: 12; verticalCenter: parent.verticalCenter }
                    width: 84; height: 30; radius: 15; color: ma.containsMouse ? Theme.selection : Theme.divider
                    Text { anchors.centerIn: parent; text: I18n.t("open"); color: Theme.text; font.family: Theme.sans; font.pixelSize: 13 }
                    MouseArea { id: ma; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: page.open(modelData.mod) }
                }
            }
        }
        Text {
            visible: page.lastError !== ""
            width: parent.width; wrapMode: Text.WordWrap
            text: page.lastError
            color: Theme.accent; font.family: Theme.sans; font.pixelSize: 12
        }
    }
}
