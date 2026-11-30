// SPDX-FileCopyrightText: 2026 mo12st
// SPDX-License-Identifier: GPL-3.0-or-later
//
// SearchPane.qml: results list for the folder search. Rows show the era folder/file
// art, the name and the containing folder; Enter or a double click opens the result.
// All colours, radii and fonts come from the ElTo theme tokens (win.th); no hex here.
import QtQuick

Item {
    id: sp
    required property var win
    readonly property var th: win.th

    function parentDir(p) {
        var i = p.lastIndexOf("/")
        return i <= 0 ? "/" : p.slice(0, i)
    }

    ListView {
        id: resList
        anchors.fill: parent
        clip: true
        model: sp.win.searchResults
        currentIndex: -1
        boundsBehavior: Flickable.StopAtBounds
        Keys.onReturnPressed: if (currentIndex >= 0) sp.win.openEntry(model[currentIndex].path, model[currentIndex].dir)
        delegate: Rectangle {
            id: res
            required property int index
            required property var modelData
            readonly property bool sel: resList.currentIndex === index
            width: resList.width; height: 40; radius: 4
            color: res.sel ? th.selection : (resMa.containsMouse ? Qt.alpha(th.accent, 0.1) : "transparent")
            Item {
                x: 8; anchors.verticalCenter: parent.verticalCenter; width: 26; height: 26
                FolderArt { visible: res.modelData.dir; th: sp.th; anchors.fill: parent }
                LIcon { visible: !res.modelData.dir; th: sp.th; anchors.centerIn: parent; size: 15; name: sp.win.fileIcon(res.modelData.name); tint: res.sel ? th.onSel() : th.text }
            }
            Text {
                x: 44; y: 5; width: parent.width - 220; elide: Text.ElideMiddle
                text: res.modelData.name; color: res.sel ? th.onSel() : th.text
                font.family: th.sans; font.pixelSize: 13
            }
            Text {
                x: 44; y: 22; width: parent.width - 220; elide: Text.ElideMiddle
                text: sp.parentDir(res.modelData.path); color: res.sel ? th.onSel() : th.textMuted
                font.family: th.sans; font.pixelSize: 10
            }
            Text {
                anchors { right: parent.right; rightMargin: 10; verticalCenter: parent.verticalCenter }
                text: res.modelData.dir ? Lang.t("trail.kind.folder", "Folder") : ""
                color: res.sel ? th.onSel() : th.textMuted; font.family: th.sans; font.pixelSize: 10
            }
            MouseArea {
                id: resMa
                anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                onClicked: { resList.currentIndex = res.index; resList.forceActiveFocus() }
                onDoubleClicked: sp.win.openEntry(res.modelData.path, res.modelData.dir)
            }
        }
    }
    Text {
        visible: sp.win.searching
        anchors.centerIn: parent; text: "Searching..."
        color: th.textMuted; font.family: th.serif; font.italic: true; font.pixelSize: 15
    }
    Text {
        visible: !sp.win.searching && resList.count === 0 && sp.win.searchMode
        anchors.centerIn: parent; text: Lang.t("trail.nomatch", "No matches")
        color: th.textMuted; font.family: th.serif; font.italic: true; font.pixelSize: 15
    }
}
