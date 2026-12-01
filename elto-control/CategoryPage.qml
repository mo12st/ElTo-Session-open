// One category: a list of rows from the settings table. Native pages open inside this app; rare ones
// are labelled "Advanced" and open the matching KDE panel (greyed with "Not installed" when the module is absent).
import QtQuick

Item {
    id: page
    readonly property var cat: Nav.category(Nav.current)
    Flickable {
        anchors { fill: parent; leftMargin: 28; rightMargin: 28 }
        contentHeight: col.implicitHeight + 24
        clip: true
        Column {
            id: col
            width: parent.width
            spacing: 6
            Repeater {
                model: page.cat ? page.cat.items : []
                delegate: Rectangle {
                    id: row
                    required property var modelData
                    readonly property bool ok: Nav.ok(modelData)
                    width: col.width; height: 60; radius: Theme.radiusCard; color: Theme.surface
                    border.width: row.activeFocus ? 2 : 1; border.color: row.activeFocus ? Theme.focusRing : (ma.containsMouse && ok ? Theme.accent : Theme.border)
                    activeFocusOnTab: ok
                    Keys.onReturnPressed: Nav.activate(Nav.current, modelData)
                    Keys.onSpacePressed: Nav.activate(Nav.current, modelData)
                    opacity: (ok || modelData.kind === "planned" || modelData.kind === "info") ? 1 : 0.55
                    Column {
                        anchors { left: parent.left; leftMargin: 16; right: btn.left; rightMargin: 12; verticalCenter: parent.verticalCenter }
                        spacing: 3
                        Text { width: parent.width; elide: Text.ElideRight; text: Nav.tr(row.modelData.label); color: Theme.text; font.family: Theme.sans; font.pixelSize: 14 }
                        Text { width: parent.width; elide: Text.ElideRight; text: (row.modelData.kind === "planned" || row.modelData.kind === "info") ? Nav.tr(row.modelData.desc) : (row.ok ? Nav.tr(row.modelData.desc) : I18n.t("notInstalled")); color: Theme.textMuted; font.family: Theme.sans; font.pixelSize: 12 }
                    }
                    Rectangle {
                        id: btn
                        visible: row.modelData.kind !== "planned" && row.modelData.kind !== "info"
                        anchors { right: parent.right; rightMargin: 14; verticalCenter: parent.verticalCenter }
                        width: 118; height: 32; radius: 6
                        color: row.modelData.kind === "page" ? Theme.accent : Theme.surface
                        border.width: row.modelData.kind === "page" ? 0 : 1; border.color: Theme.accent
                        Text {
                            anchors.centerIn: parent
                            text: row.modelData.kind === "page" ? I18n.t("open") : I18n.t("advancedOpen")
                            color: row.modelData.kind === "page" ? Theme.surface : Theme.accent
                            font.family: Theme.sans; font.pixelSize: 13
                        }
                    }
                    MouseArea { id: ma; anchors.fill: parent; hoverEnabled: true; enabled: row.ok; cursorShape: Qt.PointingHandCursor; onClicked: Nav.activate(Nav.current, row.modelData) }
                }
            }
            Text {
                visible: Nav.lastError !== ""
                width: parent.width; wrapMode: Text.WordWrap
                text: Nav.lastError
                color: Theme.accent; font.family: Theme.sans; font.pixelSize: 12
            }
        }
    }
}
