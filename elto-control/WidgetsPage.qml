// Widgets page: switches for the desktop widgets (panel-widgets/DesktopWidgets.qml reads the same options live).
import QtQuick

Item {
    id: page
    anchors.fill: parent

    function isOn(key, dflt) { var v = Theme.optionsT[key]; return v === undefined ? dflt : v === "on" }
    function flip(key, dflt) { UserTheme.set("options", key, page.isOn(key, dflt) ? "off" : "on") }

    readonly property var rows: [
        { key: "widgetClock", dflt: true, t: "wClock", s: "wClockSub" },
        { key: "widgetCalendar", dflt: false, t: "wCalendar", s: "wCalendarSub" },
        { key: "widgetNote", dflt: false, t: "wNote", s: "wNoteSub" },
        { key: "widgetPlugins", dflt: false, t: "wPlugins", s: "wPluginsSub" }
    ]

    Column {
        x: 28; y: 4; width: parent.width - 56; spacing: 10

        Text {
            text: I18n.t("widgets")
            color: Theme.text; font.family: Theme.sans; font.pixelSize: 22
            renderType: Text.NativeRendering
        }

        Repeater {
            model: page.rows
            ElRow {
                id: row
                required property var modelData
                width: parent.width
                title: I18n.t(modelData.t)
                subtitle: I18n.t(modelData.s)
                ElToggle {
                    anchors.verticalCenter: parent.verticalCenter
                    checked: page.isOn(row.modelData.key, row.modelData.dflt)
                    onToggled: page.flip(row.modelData.key, row.modelData.dflt)
                }
            }
        }

        Text {
            width: parent.width; wrapMode: Text.Wrap
            text: I18n.t("wPluginHelp")
            color: Theme.textMuted; font.family: Theme.sans; font.pixelSize: 13
        }
    }
}
