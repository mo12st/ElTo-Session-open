// SPDX-FileCopyrightText: 2026 mo12st
// SPDX-License-Identifier: GPL-3.0-or-later
//
// ArchivePane.qml: browse an archive like a folder (zip, tar.*, 7z, rar where the
// tools exist). Intermediate folders are synthesised from entry paths, like Ark's
// folder view. All colours, radii and fonts come from the ElTo theme tokens (win.th);
// no hex here.
import QtQuick

Item {
    id: ap
    required property var win
    readonly property var th: win.th

    function size(b) {
        if (b < 1024) return b + " B"
        if (b < 1048576) return Math.round(b / 1024) + " KB"
        if (b < 1073741824) return (Math.round(b / 104857.6) / 10) + " MB"
        return (Math.round(b / 107374182.4) / 10) + " GB"
    }
    // Entries (folders synthesised) directly inside the current inner directory.
    readonly property var items: {
        var inner = win.archiveInner
        var prefix = inner === "" ? "" : inner + "/"
        var dirs = {}, files = []
        var es = win.archiveEntries
        for (var k = 0; k < es.length; k++) {
            var p = es[k].path
            if (prefix !== "" && p.indexOf(prefix) !== 0) continue
            var rest = p.slice(prefix.length)
            if (rest === "") continue
            var slash = rest.indexOf("/")
            if (slash < 0) {
                if (es[k].dir) dirs[rest] = prefix + rest
                else files.push({ name: rest, path: prefix + rest, dir: false, size: es[k].size })
            } else {
                dirs[rest.slice(0, slash)] = prefix + rest.slice(0, slash)
            }
        }
        var out = []
        var names = []
        for (var d in dirs) names.push(d)
        names.sort()
        for (var i = 0; i < names.length; i++) out.push({ name: names[i], path: dirs[names[i]], dir: true, size: 0 })
        files.sort(function (a, b) { return a.name < b.name ? -1 : a.name > b.name ? 1 : 0 })
        return out.concat(files)
    }

    ListView {
        id: arcList
        anchors.fill: parent
        clip: true
        model: ap.items
        currentIndex: -1
        boundsBehavior: Flickable.StopAtBounds
        Keys.onReturnPressed: if (currentIndex >= 0) ap.openItem(model[currentIndex])
        delegate: Rectangle {
            id: row
            required property int index
            required property var modelData
            readonly property bool sel: arcList.currentIndex === index
            width: arcList.width; height: 32; radius: 4
            color: row.sel ? th.selection : (rowMa.containsMouse ? Qt.alpha(th.accent, 0.1) : "transparent")
            Item {
                x: 8; anchors.verticalCenter: parent.verticalCenter; width: 24; height: 24
                FolderArt { visible: row.modelData.dir; th: ap.th; anchors.fill: parent }
                LIcon { visible: !row.modelData.dir; th: ap.th; anchors.centerIn: parent; size: 14; name: ap.win.fileIcon(row.modelData.name); tint: row.sel ? th.onSel() : th.text }
            }
            Text {
                x: 42; anchors.verticalCenter: parent.verticalCenter; width: parent.width - 160; elide: Text.ElideMiddle
                text: row.modelData.name; color: row.sel ? th.onSel() : th.text
                font.family: th.sans; font.pixelSize: 13
            }
            Text {
                anchors { right: parent.right; rightMargin: 10; verticalCenter: parent.verticalCenter }
                text: row.modelData.dir ? "" : ap.size(row.modelData.size)
                color: row.sel ? th.onSel() : th.textMuted; font.family: th.sans; font.pixelSize: 11
            }
            MouseArea {
                id: rowMa
                anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                onClicked: { arcList.currentIndex = row.index; arcList.forceActiveFocus() }
                onDoubleClicked: ap.openItem(row.modelData)
            }
        }
    }
    function openItem(it) {
        if (it.dir) win.go("archive:" + win.archiveFile + "!/" + it.path)
        else win.openFromArchive(it.path)
    }
    Text {
        visible: win.archiveLoading
        anchors.centerIn: parent; text: Lang.t("trail.archive.reading", "Reading the archive...")
        color: th.textMuted; font.family: th.serif; font.italic: true; font.pixelSize: 14
    }
    Text {
        visible: !win.archiveLoading && arcList.count === 0
        anchors.centerIn: parent; text: Lang.t("trail.archive.empty", "Empty archive")
        color: th.textMuted; font.family: th.serif; font.italic: true; font.pixelSize: 14
    }
}
