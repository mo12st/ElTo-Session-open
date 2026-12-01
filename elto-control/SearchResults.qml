// Search over the whole settings table. Click opens the setting where it lives (a native page inside the app, or a KDE panel).
import QtQuick

Item {
    id: root
    property var results: []
    Text {
        visible: root.results.length === 0
        x: 28; y: 8
        text: I18n.t("noResults")
        color: Theme.textMuted; font.family: Theme.sans; font.pixelSize: 14
    }
    Flickable {
        anchors { fill: parent; leftMargin: 28; rightMargin: 28 }
        contentHeight: col.implicitHeight + 24
        clip: true
        Column {
            id: col
            width: parent.width
            spacing: 6
            Repeater {
                model: root.results
                delegate: Rectangle {
                    id: r
                    required property var modelData
                    width: col.width; height: 56; radius: Theme.radiusCard; color: Theme.surface
                    border.width: 1; border.color: ma.containsMouse ? Theme.accent : Theme.divider
                    Column {
                        anchors { left: parent.left; leftMargin: 16; right: tag.left; rightMargin: 12; verticalCenter: parent.verticalCenter }
                        spacing: 2
                        Text { width: parent.width; elide: Text.ElideRight; text: Nav.tr(r.modelData.item.label); color: Theme.text; font.family: Theme.sans; font.pixelSize: 14 }
                        Text { width: parent.width; elide: Text.ElideRight; text: Nav.catLabel(r.modelData.cat) + "  >  " + Nav.tr(r.modelData.item.desc); color: Theme.textMuted; font.family: Theme.sans; font.pixelSize: 12 }
                    }
                    Text {
                        id: tag
                        anchors { right: parent.right; rightMargin: 16; verticalCenter: parent.verticalCenter }
                        text: r.modelData.item.kind === "page" ? I18n.t("builtIn") : I18n.t("advanced")
                        color: Theme.accent; font.family: Theme.sans; font.pixelSize: 11
                    }
                    MouseArea { id: ma; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: Nav.activate(r.modelData.cat, r.modelData.item) }
                }
            }
        }
    }
}
