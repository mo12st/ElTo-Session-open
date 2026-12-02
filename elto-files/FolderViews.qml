// SPDX-FileCopyrightText: 2026 mo12st
// SPDX-License-Identifier: GPL-3.0-or-later
// The cut-entry dimming follows the cut-clipboard model adapted from KDE Dolphin's
// src/kitemviews/private/kfileitemclipboard.cpp, GPL-2.0-or-later; see NOTICE.
// Folder contents in the arrangement of the world's era (shape.folderView): list, details, content, tiles, cards, ls, names.
// wdetails is the user-picked Windows Explorer Details view: full-width rows under a sortable column header.
// The default look (icons) stays in TrailWindow. Same model, same open and select behaviour in every mode.
import Quickshell
import QtQuick
import Qt.labs.folderlistmodel

Item {
    id: fv
    required property var win
    required property var fm
    readonly property var th: win.th
    readonly property string mode: win.fview
    property int current: -1
    readonly property bool bandSel: th.cardArt === "band"
    readonly property color selFill: bandSel ? th.selection : th.accent
    readonly property color selText: bandSel ? th.text : (th.lum(th.accent) < 0.5 ? th.surface : th.text)
    onModeChanged: { current = -1; win.selSet = [] }
    onCurrentChanged: if (!win.selLock && current >= 0) win.selSet = [current]
    Connections { target: fv.win; function onPathChanged() { fv.current = -1; fv.win.selSet = [] } }

    function size(b, dir) {
        if (dir) return ""
        if (b < 1024) return b + " B"
        if (b < 1048576) return Math.round(b / 1024) + " KB"
        if (b < 1073741824) return (Math.round(b / 104857.6) / 10) + " MB"
        return (Math.round(b / 107374182.4) / 10) + " GB"
    }
    function kind(dir, suf) { return dir ? Lang.t("trail.kind.folder", "Folder") : (suf !== "" ? suf.toUpperCase() + " file" : "File") }
    // Grouping (Windows Explorer "Group by"). The model is already sorted by the same
    // key, so groups are contiguous: a delegate draws a header when its bucket differs
    // from the previous row's. Grid-style views (list/tiles/cards/icons) stay ungrouped.
    function groupOf(i) {
        if (fm.get(i, "fileIsDir")) return "Folders"
        if (win.groupBy === "name") {
            var n = fm.get(i, "fileName")
            var c = n.length > 0 ? n.charAt(0).toUpperCase() : "#"
            return (c >= "A" && c <= "Z") ? c : ((c >= "0" && c <= "9") ? "0-9" : "#")
        }
        if (win.groupBy === "time") return win.timeBucket(fm.get(i, "fileModified"))
        if (win.groupBy === "size") {
            var b = fm.get(i, "fileSize")
            return b <= 0 ? Lang.t("trail.size.empty", "Empty") : b < 1048576 ? Lang.t("trail.size.small", "Small (under 1 MB)") : b < 104857600 ? Lang.t("trail.size.medium", "Medium (1-100 MB)") : Lang.t("trail.size.large", "Large (over 100 MB)")
        }
        if (win.groupBy === "type") {
            var suf = fm.get(i, "fileSuffix")
            return suf !== "" ? suf.toUpperCase() + " files" : "Files"
        }
        return ""
    }
    function groupLabel(i) {
        if (win.groupBy === "none" || i < 0) return ""
        var g = groupOf(i)
        return (i === 0 || groupOf(i - 1) !== g) ? g : ""
    }
    component GroupHead: Text {
        property string g
        visible: g !== ""
        x: 38; y: 4; height: 18
        text: g; color: fv.th.textMuted; font.family: fv.th.sans; font.pixelSize: 11; font.bold: true
    }
    function when(d) { return Qt.formatDate(d, "yyyy-MM-dd") }
    function open(i) { win.openEntry(fm.get(i, "filePath"), fm.get(i, "fileIsDir")) }
    function pad(s, n) { s = String(s); return s.length >= n ? s.substring(0, n - 1) + " " : s + " ".repeat(n - s.length) }
    function lpad(s, n) { s = String(s); return s.length >= n ? s : " ".repeat(n - s.length) + s }

    // icon used by every mode
    component Ico: Item {
        id: ic
        property bool dir
        property string nm
        property real s: 32
        property bool sel
        // s is the 100% size; the toolbar zoom slider scales it (Dolphin's icon size).
        width: Math.round(s * fv.win.zoom); height: Math.round(s * fv.win.zoom)
        FolderArt { visible: ic.dir; th: fv.th; width: ic.width; height: ic.width * 0.875; anchors.centerIn: parent; nm: ic.nm }
        Image {
            visible: !ic.dir && fv.th.qpOn; anchors.centerIn: parent; width: ic.width; height: ic.width
            source: visible ? "file://" + Quickshell.shellPath("icons/qp/" + win.qpFileArt(ic.nm) + ".svg") : ""
            sourceSize.width: Math.max(1, Math.round(width * 2)); sourceSize.height: Math.max(1, Math.round(height * 2))
            fillMode: Image.PreserveAspectFit; smooth: true
        }
        LIcon { visible: !ic.dir && !fv.th.qpOn; th: fv.th; size: Math.round(ic.width * 0.6); anchors.centerIn: parent; name: win.fileIcon(ic.nm); tint: ic.sel ? th.onSel() : th.text }
    }
    component Hit: MouseArea {
        property int idx
        property alias hov: self.containsMouse
        id: self
        anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
        acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
        onClicked: function (mouse) {
            fv.forceActiveFocus()
            if (mouse.button === Qt.RightButton) {
                if (!fv.win.isSel(idx)) { fv.win.selLock = true; fv.current = idx; fv.win.selSet = [idx]; fv.win.selLock = false }
                fv.win.entryMenu(self, mouse.x, mouse.y, fv.fm.get(idx, "filePath"), fv.fm.get(idx, "fileName"), fv.fm.get(idx, "fileIsDir"))
            } else if (mouse.button === Qt.MiddleButton && fv.fm.get(idx, "fileIsDir")) {
                fv.win.newTab(fv.fm.get(idx, "filePath"))
            } else {
                // Selection first (Shift ranges from the old cursor), then the cursor.
                fv.win.selLock = true
                fv.win.clickSel(idx, mouse.modifiers)
                fv.current = idx
                fv.win.selLock = false
            }
        }
        onDoubleClicked: function (mouse) { if (mouse.button === Qt.LeftButton) fv.open(idx) }
    }
    Keys.onReturnPressed: if (current >= 0) open(current)

    // ---- list: Win95 style, small icons in columns, status bar ----
    GridView {
        id: vList
        visible: fv.mode === "list"
        anchors { fill: parent; bottomMargin: 28 }
        clip: true; model: visible ? fm : null; flow: GridView.FlowTopToBottom
        cellWidth: 192; cellHeight: Math.max(18, Math.round(24 * fv.win.zoom)); boundsBehavior: Flickable.StopAtBounds
        delegate: Item {
            id: d1
            required property int index
            required property string fileName
            required property bool fileIsDir
            required property string filePath
            opacity: fv.win.isCut(filePath) ? 0.55 : 1
            readonly property bool sel: fv.win.isSel(index)
            width: vList.cellWidth; height: vList.cellHeight
            Ico { x: 2; y: 2; s: 20; dir: d1.fileIsDir; nm: d1.fileName; sel: d1.sel }
            Rectangle {
                x: 6 + Math.round(24 * fv.win.zoom); anchors.verticalCenter: parent.verticalCenter; width: lab.width + 6; height: 18
                color: d1.sel ? th.selection : "transparent"; border.width: d1.sel ? 1 : 0; border.color: th.text
                Text { id: lab; anchors.centerIn: parent; text: fv.win.displayName(d1.fileName, d1.fileIsDir); color: d1.sel ? th.onSel() : th.text; font.family: th.sans; font.pixelSize: 11 }
            }
            Hit { idx: d1.index }
        }
    }
    Rectangle {
        visible: fv.mode === "list"
        anchors { left: parent.left; right: parent.right; bottom: parent.bottom }
        height: 24; color: "transparent"
        Bevel { th: fv.th; raised: false }
        Text { x: 8; anchors.verticalCenter: parent.verticalCenter; text: fm.count + " object(s)"; color: th.text; font.family: th.sans; font.pixelSize: 11 }
    }

    // ---- details: header strip and columns (retro95 window look; QP spec list when qpOn) ----
    Item {
        visible: fv.mode === "details"; anchors.fill: parent
        readonly property bool qp: fv.th.qpOn
        // QP spec: header 32 (12/600 textSecondary, sort column text + chevron-down 12),
        // rows 32 padding 0/16, icon 24, columns 1fr / 150 / 80 / 110, selected row radius 6 accent fill.
        function dSort(k) { if (fv.win.sortKey === k) fv.win.sortDesc = !fv.win.sortDesc; else { fv.win.sortKey = k; fv.win.sortDesc = false } }
        component DHead: Item {
            property string label
            property string k
            height: parent.height
            Text { id: dhl; x: 0; anchors.verticalCenter: parent.verticalCenter; text: label
                color: fv.win.sortKey === k ? fv.th.text : fv.th.textMuted; font.family: fv.th.sans; font.pixelSize: 12; font.weight: Font.DemiBold }
            LIcon { visible: fv.win.sortKey === k; th: fv.th; size: 12; name: "chev-left"; tint: fv.th.text; rotation: fv.win.sortDesc ? -90 : 90
                anchors.verticalCenter: parent.verticalCenter; x: Math.min(dhl.contentWidth + 6, parent.width - 14) }
            MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: parent.parent.parent.dSort(k) }
        }
        Rectangle {
            id: dh
            width: parent.width; height: parent.qp ? 32 : 24
            gradient: Gradient {
                orientation: fv.bandSel ? Gradient.Vertical : Gradient.Horizontal
                GradientStop { position: 0; color: parent.qp ? th.surface : (fv.bandSel ? Qt.lighter(th.surface, 1.2) : th.accent) }
                GradientStop { position: 1; color: parent.qp ? th.surface : (fv.bandSel ? th.surfaceAlt : th.selection) } }
            border.width: fv.bandSel && !parent.qp ? 1 : 0; border.color: th.divider
            Rectangle { visible: parent.qp; y: parent.height - 1; width: parent.width; height: 1; color: th.divider }
            Row { visible: !fv.bandSel && !parent.qp; anchors { right: parent.right; rightMargin: 6; verticalCenter: parent.verticalCenter } spacing: 4
                Repeater { model: 3; Rectangle { width: 8; height: 8; color: th.surface; border.width: 1; border.color: th.text } } }
            Repeater { model: fv.bandSel && !parent.qp ? [parent.width - 262, parent.width - 152, 36] : []; Rectangle { required property real modelData; x: modelData - 8; width: 1; height: parent.height - 6; y: 3; color: th.divider } }
            DHead { visible: parent.qp; x: 16 + 24 + 10; width: parent.width - 16 - 24 - 10 - 150 - 80 - 110 - 24; label: Lang.t("trail.sort.name", "Name"); k: "name" }
            DHead { visible: parent.qp; x: parent.width - 150 - 80 - 110 - 16; width: 138; label: Lang.t("trail.sort.type", "Type"); k: "type" }
            DHead { visible: parent.qp; x: parent.width - 80 - 110 - 16; width: 70; label: Lang.t("trail.sort.size", "Size"); k: "size" }
            DHead { visible: parent.qp; x: parent.width - 110 - 16; width: 102; label: Lang.t("trail.sort.date", "Modified"); k: "time" }
            Text { visible: !parent.qp; x: 38; anchors.verticalCenter: parent.verticalCenter; text: Lang.t("trail.sort.name", "Name"); color: fv.bandSel ? th.text : (win.th.lum(th.accent) < 0.5 ? th.surface : th.text); font.family: fv.bandSel ? th.sans : th.mono; font.bold: true; font.pixelSize: 11 }
            Text { visible: !parent.qp; x: parent.width - 260; anchors.verticalCenter: parent.verticalCenter; text: Lang.t("trail.sort.size", "Size"); color: fv.bandSel ? th.text : (win.th.lum(th.accent) < 0.5 ? th.surface : th.text); font.family: fv.bandSel ? th.sans : th.mono; font.bold: true; font.pixelSize: 11 }
            Text { visible: !parent.qp; x: parent.width - 150; anchors.verticalCenter: parent.verticalCenter; text: "Modified"; color: fv.bandSel ? th.text : (win.th.lum(th.accent) < 0.5 ? th.surface : th.text); font.family: fv.bandSel ? th.sans : th.mono; font.bold: true; font.pixelSize: 11 }
        }
        ListView {
            anchors { top: dh.bottom; left: parent.left; right: parent.right; bottom: parent.bottom }
            clip: true; model: parent.visible ? fm : null; boundsBehavior: Flickable.StopAtBounds
            delegate: Rectangle {
                id: d2
                required property int index
                required property string fileName
                required property bool fileIsDir
                required property double fileSize
                required property string fileSuffix
                required property date fileModified
                required property string filePath
                opacity: fv.win.isCut(filePath) ? 0.55 : 1
                readonly property bool sel: fv.win.isSel(index)
                readonly property string gh: fv.groupLabel(index)
                readonly property bool qp: fv.th.qpOn
                readonly property color onAcc: fv.th.qpDark ? "#171B19" : "#FFFFFF"
                width: ListView.view.width; height: (d2.qp ? 32 : Math.round(32 * fv.win.zoom)) + (d2.gh !== "" ? 22 : 0)
                radius: d2.qp ? 6 : 0
                color: sel ? (d2.qp ? th.accent : th.selection) : (index % 2 && !d2.qp ? Qt.alpha(th.text, 0.05) : (d2hov.hov && d2.qp ? th.selection : "transparent"))
                GroupHead { g: d2.gh }
                Ico { x: d2.qp ? 16 : 10; y: (d2.qp ? 4 : Math.round(8 * fv.win.zoom)) + (d2.gh !== "" ? 22 : 0); s: d2.qp ? 24 : 20; dir: d2.fileIsDir; nm: d2.fileName; sel: d2.sel }
                Text { x: d2.qp ? 16 + 24 + 10 : 18 + Math.round(24 * fv.win.zoom); width: d2.qp ? parent.width - 16 - 24 - 10 - 150 - 80 - 110 - 24 : implicitWidth; elide: Text.ElideRight; anchors.verticalCenter: parent.verticalCenter; anchors.verticalCenterOffset: d2.gh !== "" ? 11 : 0; text: fv.win.displayName(d2.fileName, d2.fileIsDir); color: d2.sel ? (d2.qp ? d2.onAcc : th.onSel()) : th.text; font.family: fv.bandSel && !d2.qp ? th.sans : (d2.qp ? th.sans : th.mono); font.pixelSize: 12 }
                Text { visible: d2.qp; x: parent.width - 150 - 80 - 110 - 16; width: 138; elide: Text.ElideRight; anchors.verticalCenter: parent.verticalCenter; anchors.verticalCenterOffset: d2.gh !== "" ? 11 : 0; text: fv.kind(d2.fileIsDir, d2.fileSuffix); color: d2.sel ? d2.onAcc : th.textMuted; font.family: th.sans; font.pixelSize: 11 }
                Text { x: d2.qp ? parent.width - 80 - 110 - 16 : parent.width - 260; width: d2.qp ? 70 : implicitWidth; elide: Text.ElideRight; anchors.verticalCenter: parent.verticalCenter; anchors.verticalCenterOffset: d2.gh !== "" ? 11 : 0; text: fv.size(d2.fileSize, d2.fileIsDir); color: d2.sel ? (d2.qp ? d2.onAcc : th.onSel()) : th.textMuted; font.family: fv.bandSel && !d2.qp ? th.sans : (d2.qp ? th.sans : th.mono); font.pixelSize: 11 }
                Text { x: d2.qp ? parent.width - 110 - 16 : parent.width - 150; width: d2.qp ? 102 : implicitWidth; elide: Text.ElideRight; anchors.verticalCenter: parent.verticalCenter; anchors.verticalCenterOffset: d2.gh !== "" ? 11 : 0; text: fv.when(d2.fileModified); color: d2.sel ? (d2.qp ? d2.onAcc : th.onSel()) : th.textMuted; font.family: fv.bandSel && !d2.qp ? th.sans : (d2.qp ? th.sans : th.mono); font.pixelSize: 11 }
                Hit { id: d2hov; idx: d2.index }
            }
        }
    }

    // ---- wdetails: Windows Explorer Details. Full-width rows; columns Name, Type, Size,
    // Date modified; the header row sorts (click toggles direction, like Explorer). ----
    Item {
        id: vWide
        visible: fv.mode === "wdetails"; anchors.fill: parent
        readonly property real typeX: Math.max(200, width - 410)
        readonly property real sizeX: typeX + 150
        readonly property real dateX: sizeX + 110
        function colSort(k) { if (fv.win.sortKey === k) fv.win.sortDesc = !fv.win.sortDesc; else { fv.win.sortKey = k; fv.win.sortDesc = false } }
        component WCol: Item {   // one header cell; click sorts by its column
            property string label
            property string k
            property bool alignRight: false
            height: parent.height
            Rectangle { x: 0; y: 4; width: 1; height: parent.height - 8; color: fv.th.divider }
            Text {
                id: hlab
                x: 8; width: parent.width - (alignRight ? 30 : 12); anchors.verticalCenter: parent.verticalCenter
                horizontalAlignment: alignRight ? Text.AlignRight : Text.AlignLeft
                elide: Text.ElideRight
                text: label; color: fv.th.text; font.family: fv.th.sans; font.pixelSize: 11; font.bold: true
            }
            LIcon {   // sort arrow: after the label text, or at the cell edge for right-aligned columns
                visible: fv.win.sortKey === k
                th: fv.th; size: 8; name: "chev-left"; tint: fv.th.textMuted
                rotation: fv.win.sortDesc ? -90 : 90
                anchors.verticalCenter: parent.verticalCenter
                x: alignRight ? parent.width - 16 : Math.min(hlab.x + hlab.contentWidth + 6, parent.width - 12)
            }
            MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: vWide.colSort(k) }
        }
        Rectangle {   // header row
            id: wh
            width: parent.width; height: 24; color: fv.th.surfaceAlt
            Rectangle { y: parent.height - 1; width: parent.width; height: 1; color: fv.th.divider }
            WCol { x: 0; width: vWide.typeX; label: Lang.t("trail.sort.name", "Name"); k: "name" }
            WCol { x: vWide.typeX; width: 150; label: Lang.t("trail.sort.type", "Type"); k: "type" }
            WCol { x: vWide.sizeX; width: 102; label: Lang.t("trail.sort.size", "Size"); k: "size"; alignRight: true }
            WCol { x: vWide.dateX; width: parent.width - vWide.dateX; label: Lang.t("trail.sort.date", "Date modified"); k: "time" }
        }
        ListView {
            anchors { top: wh.bottom; left: parent.left; right: parent.right; bottom: parent.bottom }
            clip: true; model: vWide.visible ? fm : null; boundsBehavior: Flickable.StopAtBounds
            delegate: Rectangle {
                id: w5
                required property int index
                required property string fileName
                required property bool fileIsDir
                required property double fileSize
                required property string fileSuffix
                required property date fileModified
                required property string filePath
                opacity: fv.win.isCut(filePath) ? 0.55 : 1
                readonly property bool sel: fv.win.isSel(index)
                readonly property string gh: fv.groupLabel(index)
                readonly property real rowY: w5.gh !== "" ? 22 : 0
                width: ListView.view.width; height: Math.round(24 * fv.win.zoom) + rowY
                color: sel ? th.selection : (whit.hov ? Qt.alpha(th.accent, 0.1) : (index % 2 ? Qt.alpha(th.text, 0.05) : "transparent"))
                GroupHead { g: w5.gh }
                Ico { x: 10; y: w5.rowY + Math.round(4 * fv.win.zoom); s: 18; dir: w5.fileIsDir; nm: w5.fileName; sel: w5.sel }
                Text { x: 18 + Math.round(16 * fv.win.zoom); y: w5.rowY; width: vWide.typeX - 26 - Math.round(16 * fv.win.zoom); height: w5.height - w5.rowY; verticalAlignment: Text.AlignVCenter; elide: Text.ElideRight
                    text: fv.win.displayName(w5.fileName, w5.fileIsDir); color: w5.sel ? th.onSel() : th.text; font.family: th.sans; font.pixelSize: 12 }
                Text { x: vWide.typeX + 8; y: w5.rowY; width: 138; height: w5.height - w5.rowY; verticalAlignment: Text.AlignVCenter; elide: Text.ElideRight
                    text: fv.kind(w5.fileIsDir, w5.fileSuffix); color: w5.sel ? th.onSel() : th.textMuted; font.family: th.sans; font.pixelSize: 11 }
                Text { x: vWide.sizeX; y: w5.rowY; width: 94; height: w5.height - w5.rowY; verticalAlignment: Text.AlignVCenter; horizontalAlignment: Text.AlignRight; elide: Text.ElideRight
                    text: fv.size(w5.fileSize, w5.fileIsDir); color: w5.sel ? th.onSel() : th.textMuted; font.family: th.sans; font.pixelSize: 11 }
                Text { x: vWide.dateX + 8; y: w5.rowY; width: parent.width - vWide.dateX - 12; height: w5.height - w5.rowY; verticalAlignment: Text.AlignVCenter; elide: Text.ElideRight
                    text: fv.when(w5.fileModified); color: w5.sel ? th.onSel() : th.textMuted; font.family: th.sans; font.pixelSize: 11 }
                Hit { id: whit; idx: w5.index }
            }
        }
    }

    // ---- content: Win7 style, icon, name, then type, size and date on a second line ----
    ListView {
        id: vContent
        visible: fv.mode === "content"; anchors.fill: parent
        clip: true; model: visible ? fm : null; boundsBehavior: Flickable.StopAtBounds; spacing: 2
        delegate: Rectangle {
            id: d3
            required property int index
            required property string fileName
            required property bool fileIsDir
            required property double fileSize
            required property date fileModified
            required property string fileSuffix
            required property string filePath
            opacity: fv.win.isCut(filePath) ? 0.55 : 1
            readonly property bool sel: fv.win.isSel(index)
            readonly property string gh: fv.groupLabel(index)
            width: vContent.width - 6; height: Math.round(48 * fv.win.zoom) + (d3.gh !== "" ? 22 : 0); radius: 4
            color: sel ? Qt.alpha(th.accent, 0.22) : (hit3.hov ? Qt.alpha(th.accent, 0.1) : "transparent")
            border.width: sel || hit3.hov ? 1 : 0; border.color: Qt.alpha(th.accent, sel ? 0.6 : 0.3)
            Rectangle { visible: d3.sel || hit3.hov; anchors { fill: parent; margins: 1 } radius: 3; color: "transparent"; border.width: 1; border.color: Qt.alpha("white", 0.5) }
            GroupHead { g: d3.gh; x: 58 }
            Ico { x: 8; y: Math.round(8 * fv.win.zoom) + (d3.gh !== "" ? 22 : 0); s: 40; dir: d3.fileIsDir; nm: d3.fileName }
            Text { x: 18 + Math.round(48 * fv.win.zoom); y: Math.round(8 * fv.win.zoom) + (d3.gh !== "" ? 22 : 0); text: fv.win.displayName(d3.fileName, d3.fileIsDir); color: th.text; font.family: th.sans; font.pixelSize: 13 }
            Text { x: 18 + Math.round(48 * fv.win.zoom); y: Math.round(24 * fv.win.zoom) + (d3.gh !== "" ? 22 : 0); text: fv.kind(d3.fileIsDir, d3.fileSuffix) + (d3.fileIsDir ? "" : "   " + fv.size(d3.fileSize, false)) + "   " + fv.when(d3.fileModified); color: th.textMuted; font.family: th.sans; font.pixelSize: 11 }
            Hit { id: hit3; idx: d3.index }
        }
    }

    // ---- tiles: Luna style, two columns, icon left, name and type/size beside it ----
    GridView {
        id: vTiles
        visible: fv.mode === "tiles"; anchors.fill: parent
        clip: true; model: visible ? fm : null; boundsBehavior: Flickable.StopAtBounds
        cellWidth: Math.floor(width / 2); cellHeight: Math.round(62 * fv.win.zoom)
        delegate: Item {
            id: d4
            required property int index
            required property string fileName
            required property bool fileIsDir
            required property double fileSize
            required property string fileSuffix
            required property string filePath
            opacity: fv.win.isCut(filePath) ? 0.55 : 1
            readonly property bool sel: fv.win.isSel(index)
            width: vTiles.cellWidth; height: vTiles.cellHeight
            Rectangle {
                anchors { fill: parent; margins: 3 } radius: 12
                color: d4.sel ? fv.selFill : (hit4.hov ? Qt.alpha(th.accent, 0.15) : "transparent")
                border.width: d4.sel ? 2 : 0; border.color: Qt.alpha("white", 0.9)
                Ico { x: 8; y: 5; s: 44; dir: d4.fileIsDir; nm: d4.fileName }
                Text { x: 18 + Math.round(48 * fv.win.zoom); y: Math.round(8 * fv.win.zoom); width: parent.width - 26 - Math.round(48 * fv.win.zoom); elide: Text.ElideRight; text: fv.win.displayName(d4.fileName, d4.fileIsDir); font.bold: true; font.family: th.sans; font.pixelSize: 13
                    color: d4.sel ? fv.selText : th.text }
                Text { x: 18 + Math.round(48 * fv.win.zoom); y: Math.round(32 * fv.win.zoom); text: fv.kind(d4.fileIsDir, d4.fileSuffix) + (d4.fileIsDir ? "" : ", " + fv.size(d4.fileSize, false)); font.family: th.sans; font.pixelSize: 11
                    color: d4.sel ? fv.selText : th.textMuted }
            }
            Hit { id: hit4; idx: d4.index }
        }
    }

    // ---- cards: chrome style, angular cards with an accent edge ----
    GridView {
        id: vCards
        visible: fv.mode === "cards"; anchors.fill: parent
        clip: true; model: visible ? fm : null; boundsBehavior: Flickable.StopAtBounds
        cellWidth: Math.round(132 * fv.win.zoom); cellHeight: Math.round(104 * fv.win.zoom)
        delegate: Item {
            id: d5
            required property int index
            required property string fileName
            required property bool fileIsDir
            required property double fileSize
            required property string filePath
            opacity: fv.win.isCut(filePath) ? 0.55 : 1
            readonly property bool sel: fv.win.isSel(index)
            width: vCards.cellWidth; height: vCards.cellHeight
            Rectangle {
                anchors { fill: parent; margins: 4 } radius: 2
                gradient: Gradient {
                    GradientStop { position: 0; color: Qt.lighter(th.surface, d5.sel ? 2 : 1.5) }
                    GradientStop { position: 1; color: Qt.darker(th.surface, 1.5) } }
                border.width: 1; border.color: d5.sel || hit5.hov ? th.accent : Qt.alpha(th.accent, 0.35)
                Rectangle { width: 4; height: parent.height; color: th.accent; visible: d5.sel }
                Rectangle { width: parent.width; height: 2; y: parent.height - 2; color: th.accent; opacity: d5.sel ? 1 : 0.4 }
                Ico { anchors.horizontalCenter: parent.horizontalCenter; y: Math.round(8 * fv.win.zoom); s: 44; dir: d5.fileIsDir; nm: d5.fileName }
                Text { anchors { horizontalCenter: parent.horizontalCenter; top: parent.top; topMargin: Math.round(58 * fv.win.zoom) } width: parent.width - 10; horizontalAlignment: Text.AlignHCenter; elide: Text.ElideMiddle
                    text: fv.win.displayName(d5.fileName, d5.fileIsDir).toUpperCase(); color: th.text; font.family: th.sans; font.bold: true; font.letterSpacing: 1; font.pixelSize: 11 }
                Text { anchors { horizontalCenter: parent.horizontalCenter; top: parent.top; topMargin: Math.round(74 * fv.win.zoom) } text: d5.fileIsDir ? "FOLDER" : fv.size(d5.fileSize, false).toUpperCase()
                    color: th.accent; font.family: th.sans; font.pixelSize: 11; font.letterSpacing: 1 }
            }
            Hit { id: hit5; idx: d5.index }
        }
    }

    // ---- ls: terminal style, ls -l lines in monospace ----
    ListView {
        id: vLs
        visible: fv.mode === "ls"; anchors.fill: parent
        clip: true; model: visible ? fm : null; boundsBehavior: Flickable.StopAtBounds
        header: Text { text: "total " + fm.count; color: th.textMuted; font.family: th.mono; font.pixelSize: 12; height: 24 }
        delegate: Item {
            id: d6
            required property int index
            required property string fileName
            required property bool fileIsDir
            required property double fileSize
            required property date fileModified
            required property string filePath
            opacity: fv.win.isCut(filePath) ? 0.55 : 1
            readonly property bool sel: fv.win.isSel(index)
            readonly property string gh: fv.groupLabel(index)
            width: vLs.width; height: 24 + (d6.gh !== "" ? 22 : 0)
            Rectangle { anchors.fill: parent; color: d6.sel ? th.text : (hit6.hov ? Qt.alpha(th.accent, 0.15) : "transparent") }
            GroupHead { g: d6.gh; x: 4 }
            Text {
                anchors.verticalCenter: parent.verticalCenter; anchors.verticalCenterOffset: d6.gh !== "" ? 11 : 0
                text: (d6.fileIsDir ? "drwxr-xr-x" : "-rw-r--r--") + "  " + fv.lpad(d6.fileIsDir ? "-" : fv.size(d6.fileSize, false), 9) + "  " + fv.when(d6.fileModified) + "  " + fv.win.displayName(d6.fileName, d6.fileIsDir) + (d6.fileIsDir ? "/" : "")
                color: d6.sel ? th.surface : (d6.fileIsDir ? th.accent : th.text); font.family: th.mono; font.pixelSize: 12
            }
            Hit { id: hit6; idx: d6.index }
        }
    }

    // ---- names: mono style, large light names with size on the right, no icons ----
    ListView {
        id: vNames
        visible: fv.mode === "names"; anchors.fill: parent
        clip: true; model: visible ? fm : null; boundsBehavior: Flickable.StopAtBounds
        delegate: Item {
            id: d7
            required property int index
            required property string fileName
            required property bool fileIsDir
            required property double fileSize
            required property string filePath
            opacity: fv.win.isCut(filePath) ? 0.55 : 1
            readonly property bool sel: fv.win.isSel(index)
            readonly property string gh: fv.groupLabel(index)
            width: vNames.width; height: 48 + (d7.gh !== "" ? 22 : 0)
            Rectangle { width: parent.width; height: 1; y: parent.height - 1; color: th.divider }
            Rectangle { visible: d7.sel; width: 2; height: parent.height - 8; y: 4; color: th.text }
            GroupHead { g: d7.gh; x: 14 }
            Text { x: 14; anchors.verticalCenter: parent.verticalCenter; anchors.verticalCenterOffset: d7.gh !== "" ? 11 : 0; text: fv.win.displayName(d7.fileName, d7.fileIsDir) + (d7.fileIsDir ? "  /" : ""); color: th.text
                font.family: th.sans; font.pixelSize: 16; font.weight: d7.sel || hit7.hov ? Font.Normal : Font.Light; font.underline: hit7.hov }
            Text { anchors { right: parent.right; rightMargin: 6; verticalCenter: parent.verticalCenter } text: fv.size(d7.fileSize, d7.fileIsDir); color: th.textMuted; font.family: th.sans; font.pixelSize: 11 }
            Hit { id: hit7; idx: d7.index }
        }
    }
}
