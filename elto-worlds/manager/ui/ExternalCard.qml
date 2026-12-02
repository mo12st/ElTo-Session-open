// Listing-only card for an outside project (functions.json item with external: true).
// Link only: no Install, Apply or Remove. Clicking the card opens its details; the button opens the project page.
import QtQuick

Rectangle {
    id: card
    property var st: ManagerStyle {}
    property var item: ({})
    signal clicked(var item)

    width: 284; height: 132; radius: st.radius
    color: st.paper2; border.width: 1; border.color: st.line

    MouseArea { anchors.fill: parent; z: -1; onClicked: card.clicked(card.item) }

    Row {
        x: 14; y: 12; width: parent.width - 28; spacing: 12
        // ElTo's own neutral tile: nothing from the project is shown here
        Rectangle {
            width: 56; height: 56; radius: card.st.radiusSmall
            color: card.st.cream; border.width: 1; border.color: card.st.line
            MIcon { anchors.centerIn: parent; size: 24; name: "functions"; tint: card.st.muted }
        }
        Column {
            width: parent.width - 68; spacing: 3
            Text { text: card.item.title || ""; color: card.st.ink; font.pixelSize: 15; font.bold: true; width: parent.width; elide: Text.ElideRight }
            Text { text: "by " + (card.item.author || ""); color: card.st.muted; font.pixelSize: 11; width: parent.width; elide: Text.ElideRight }
            Row {
                spacing: 5
                Rectangle {
                    width: p1.implicitWidth + 12; height: 18; radius: 9; color: card.st.cream; border.width: 1; border.color: card.st.line
                    Text { id: p1; anchors.centerIn: parent; text: Lang.t("store.external", "External project"); color: card.st.ink; font.pixelSize: 9; font.bold: true }
                }
                Rectangle {
                    width: p2.implicitWidth + 12; height: 18; radius: 9; color: card.st.paper2; border.width: 1; border.color: card.st.gold
                    Text { id: p2; anchors.centerIn: parent; text: Lang.t("store.code", "Contains code"); color: card.st.gold; font.pixelSize: 9; font.bold: true }
                }
                Rectangle {
                    id: licPill
                    width: p3.implicitWidth + 12; height: 18; radius: 9; color: card.st.cream; border.width: 1; border.color: card.st.line
                    Text { id: p3; anchors.centerIn: parent; text: card.item.license || ""; color: card.st.muted; font.pixelSize: 9; font.bold: true }
                    MouseArea { id: licMa; anchors.fill: parent; hoverEnabled: true }
                    Rectangle {
                        visible: licMa.containsMouse && (card.item.licenseTip || "") !== ""
                        z: 5; x: 0; y: -24; width: tip.implicitWidth + 12; height: 20; radius: 6
                        color: card.st.ink
                        Text { id: tip; anchors.centerIn: parent; text: card.item.licenseTip || ""; color: card.st.cream; font.pixelSize: 10 }
                    }
                }
            }
        }
    }
    Text {
        x: 14; y: 74; width: parent.width - 28; height: 30
        text: card.item.summary || ""
        color: card.st.muted; font.pixelSize: 11; wrapMode: Text.WordWrap; maximumLineCount: 2; elide: Text.ElideRight
    }
    Rectangle {
        x: parent.width - 134; y: parent.height - 34; width: 120; height: 26; radius: 13
        color: "transparent"; border.width: 1; border.color: card.st.line
        Text { anchors.centerIn: parent; text: Lang.t("store.github", "Open on GitHub"); color: card.st.ink; font.pixelSize: 11; font.bold: true }
        MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: Qt.openUrlExternally(card.item.url || "") }
    }
}
