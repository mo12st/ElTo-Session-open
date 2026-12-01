// SPDX-FileCopyrightText: 2006 Peter Penz (peter.penz@gmx.at) and Cvetoslav Ludmiloff
// SPDX-FileCopyrightText: 2026 mo12st
// SPDX-License-Identifier: GPL-2.0-or-later
//
// FileMenu.qml: right-click entry and background menus, the Trash confirm dialog,
// the rename/new-folder name dialog, and a short status toast for Trail file operations.
// The entry menu structure (Open, Cut, Copy, Rename, Move to Trash on items;
// New Folder, Paste on the background) is adapted from KDE Dolphin's
// src/dolphincontextmenu.cpp (see NOTICE). All colours, radii and fonts come from
// the ElTo theme tokens (win.th); no hex here.
import QtQuick

Item {
    id: fx
    required property var win
    readonly property var th: win.th
    anchors.fill: parent
    z: 60

    function accentText() { return th.lum(th.accent) < 0.5 ? th.surface : th.text }

    // The confirm dialog has no text field, so the keyboard has to be aimed at it:
    // it takes the focus while open; Return accepts, Escape cancels. Same for the
    // properties panel (read-only, so any of Return/Escape closes it).
    focus: fx.confirmPath !== "" || fx.props !== null || fx.openWithDlg !== null
    function acceptConfirm() {
        if (fx.confirmMode === "empty") { fx.closeAll(); fx.win.emptyTrash() }
        else { var l = fx.confirmPaths; fx.closeAll(); fx.win.runOp("trash", l) }
    }
    Keys.onReturnPressed: { if (fx.confirmPath !== "") fx.acceptConfirm(); else if (fx.openWithDlg !== null) fx.submitOpenWith(); else if (fx.props !== null) { fx.props = null; win.refocusKeys() } }
    Keys.onEnterPressed: { if (fx.confirmPath !== "") fx.acceptConfirm(); else if (fx.openWithDlg !== null) fx.submitOpenWith(); else if (fx.props !== null) { fx.props = null; win.refocusKeys() } }
    Keys.onEscapePressed: fx.closeAll()

    // ---- context menu ----
    property var menuItems: []
    property real menuX: 0
    property real menuY: 0
    // One level of submenus, for the toolbar's menu button (Sort, View, Settings).
    // A row whose item carries `sub` opens that list beside the parent menu.
    property var subItems: []
    property real subX: 0
    property real subY: 0
    function openMenu(x, y, items) { confirmPath = ""; inputMode = ""; props = null; menuItems = items; menuX = x; menuY = y; subItems = [] }
    function openSub(row) {
        var items = row.modelData.sub !== undefined ? row.modelData.sub : row.modelData.subFn()
        var p = row.mapToItem(fx, 0, 0)
        var x = menuBox.x + menuBox.width + 2
        if (x + 240 > fx.width - 4) x = menuBox.x - 242
        subX = Math.max(4, x)
        subY = Math.max(4, Math.min(p.y, fx.height - (items.length * 29 + 8) - 8))
        subItems = items
    }
    function closeAll() {
        menuItems = []; subItems = []; confirmPath = ""; inputMode = ""; props = null; openWithDlg = null
        win.refocusKeys()
    }

    // ---- properties (item menu / Alt+Enter): read-only facts about one entry,
    // like the General tab of Dolphin's Properties dialog ----
    property var props: null
    function showProps(s) { menuItems = []; confirmPath = ""; inputMode = ""; props = s; fx.forceActiveFocus() }
    function propsKind() {
        if (props === null) return ""
        if (props.dir) return Lang.t("trail.kind.folder", "Folder")
        var n = props.name, i = n.lastIndexOf(".")
        return i > 0 && i < n.length - 1 ? n.slice(i + 1).toUpperCase() + " file" : "File"
    }
    function propsWhere() {
        if (props === null) return ""
        var p = props.path, i = p.lastIndexOf("/")
        return i <= 0 ? "/" : p.slice(0, i)
    }

    // ---- confirm (Move to Trash / Empty Trash) ----
    property string confirmPath: ""
    property var confirmPaths: []
    property string confirmName: ""
    property string confirmMode: "trash"   // "trash" | "empty"
    // entries: [{path, name}, ...] - one or many, from the selection.
    function askTrash(entries) {
        menuItems = []; inputMode = ""; confirmMode = "trash"; confirmPath = "trash"
        confirmPaths = entries.map(function (e) { return e.path })
        confirmName = entries.length > 1 ? entries.length + " items" : "'" + entries[0].name + "'"
    }
    function askEmptyTrash() { menuItems = []; inputMode = ""; confirmMode = "empty"; confirmPath = "empty"; confirmName = "" }

    // ---- name dialog (rename / new folder) ----
    property string inputMode: ""   // "rename" | "mkdir"
    property string inputPath: ""
    property var inputPaths: []
    function askRename(path, name) {
        menuItems = []; confirmPath = ""; inputMode = "rename"; inputPath = path
        nameEdit.text = name
        // Like Dolphin's inline rename: preselect the base name, not the extension.
        var dot = name.lastIndexOf(".")
        nameEdit.select(0, dot > 0 && dot < name.length - 1 ? dot : name.length)
    }
    function askMkdir() { menuItems = []; confirmPath = ""; inputMode = "mkdir"; inputPath = ""; nameEdit.text = "New folder"; nameEdit.selectAll() }
    function askMkfile() { menuItems = []; confirmPath = ""; inputMode = "mkfile"; inputPath = ""; nameEdit.text = "New file.txt"; nameEdit.select(0, 8) }
    function askGoto() { menuItems = []; confirmPath = ""; inputMode = "goto"; inputPath = ""; nameEdit.text = win.path; nameEdit.selectAll() }
    function askExtractTo(path) { menuItems = []; confirmPath = ""; inputMode = "extractto"; inputPath = path; nameEdit.text = win.path; nameEdit.selectAll() }
    // Password prompt for encrypted archives (submit goes to the window, which
    // retries the listing or the extraction that asked).
    function askPassword() { menuItems = []; confirmPath = ""; inputMode = "password"; inputPath = ""; nameEdit.text = "" }
    // Compress dialog: archive name, format (extension decides, like Ark's
    // filename-based filter), optional password (zip/7z only).
    property int compressFmt: 0
    readonly property var compressExts: ["zip", "tar.gz", "tar.xz", "7z"]
    // entries: [{path, name}, ...] - one or many, from the selection.
    function askCompress(entries) {
        menuItems = []; confirmPath = ""; inputMode = "compress"
        inputPaths = entries.map(function (e) { return e.path })
        var name = entries.length > 1 ? "Archive" : entries[0].name
        var dot = name.lastIndexOf(".")
        nameEdit.text = entries.length > 1 ? name : (dot > 0 ? name.slice(0, dot) : name)
        nameEdit.selectAll()
        pwEdit.text = ""
        compressFmt = 0
    }
    function submitName() {
        var t = nameEdit.text.trim()
        if (t === "") return
        if (inputMode === "rename") win.runOp("rename", [inputPath, t])
        else if (inputMode === "mkdir") win.runOp("mkdir", [win.path, t])
        else if (inputMode === "mkfile") win.runOp("mkfile", [win.path, t])
        else if (inputMode === "goto") win.goTyped(t)
        else if (inputMode === "extractto") win.extractTo(inputPath, t)
        else if (inputMode === "password") win.submitArchivePassword(t)
        else if (inputMode === "compress") {
            var ext = compressExts[compressFmt]
            var pw = pwEdit.text
            if (pw !== "" && ext !== "zip" && ext !== "7z") { win.statusMsg = "Passwords need the zip or 7z format"; return }
            win.compress(inputPaths, win.path + "/" + t + "." + ext, pw)
        }
        inputMode = ""
        win.refocusKeys()
    }

    // Click-off layer for the menu.
    MouseArea {
        anchors.fill: parent
        visible: fx.menuItems.length > 0
        acceptedButtons: Qt.LeftButton | Qt.RightButton
        onPressed: { fx.menuItems = []; fx.subItems = [] }
    }
    Rectangle {
        id: menuBox
        visible: fx.menuItems.length > 0
        x: Math.max(4, Math.min(fx.menuX, fx.width - width - 8))
        y: Math.max(4, Math.min(fx.menuY, fx.height - height - 8))
        width: 240; height: menuCol.height + 8
        radius: th.cardArt === "paper" || th.cardArt === "aero" ? th.radiusCard : 2
        color: th.surface; border.width: 1; border.color: th.divider
        Bevel { th: fx.th }
        Column {
            id: menuCol
            x: 4; y: 4; width: parent.width - 8; spacing: 1
            Repeater {
                model: fx.menuItems
                delegate: Rectangle {
                    id: mi
                    required property var modelData
                    readonly property bool off: modelData.off === true
                    readonly property bool hasSub: modelData.sub !== undefined || modelData.subFn !== undefined
                    width: menuCol.width; height: 28; radius: 4
                    opacity: mi.off ? 0.45 : 1
                    color: mma.containsMouse && !mi.off ? Qt.alpha(fx.th.accent, 0.18) : "transparent"
                    Text {
                        x: 10; width: parent.width - (miHint.visible || miSub.visible ? miHint.implicitWidth + 30 : 20); anchors.verticalCenter: parent.verticalCenter
                        elide: Text.ElideRight
                        text: mi.modelData.label; color: fx.th.text
                        font.family: fx.th.sans; font.pixelSize: 12
                    }
                    Text {
                        id: miSub
                        visible: mi.hasSub
                        anchors { right: parent.right; rightMargin: 10; verticalCenter: parent.verticalCenter }
                        text: "\u203A"; color: Qt.alpha(fx.th.text, 0.65); font.family: fx.th.sans; font.pixelSize: 12
                    }
                    Text {
                        id: miHint
                        visible: mi.modelData.hint !== undefined
                        anchors { right: parent.right; rightMargin: 10; verticalCenter: parent.verticalCenter }
                        text: visible ? mi.modelData.hint : ""
                        color: Qt.alpha(fx.th.text, 0.65); font.family: fx.th.sans; font.pixelSize: 12
                    }
                    MouseArea {
                        id: mma
                        anchors.fill: parent; hoverEnabled: true; enabled: !mi.off
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            if (mi.hasSub) { fx.openSub(mi); return }
                            var a = mi.modelData.act; fx.menuItems = []; fx.subItems = []; a()
                        }
                        onEntered: if (!mi.hasSub) fx.subItems = []
                    }
                }
            }
        }
    }

    // The submenu list, drawn beside the parent menu (same row look).
    Rectangle {
        id: subBox
        visible: fx.subItems.length > 0
        x: fx.subX
        y: fx.subY
        width: 240; height: subCol.height + 8
        radius: th.cardArt === "paper" || th.cardArt === "aero" ? th.radiusCard : 2
        color: th.surface; border.width: 1; border.color: th.divider
        Bevel { th: fx.th }
        Column {
            id: subCol
            x: 4; y: 4; width: parent.width - 8; spacing: 1
            Repeater {
                model: fx.subItems
                delegate: Rectangle {
                    id: si
                    required property var modelData
                    readonly property bool off: modelData.off === true
                    width: subCol.width; height: 28; radius: 4
                    opacity: si.off ? 0.45 : 1
                    color: sma.containsMouse && !si.off ? Qt.alpha(fx.th.accent, 0.18) : "transparent"
                    Text {
                        x: 10; width: parent.width - (siHint.visible ? siHint.implicitWidth + 30 : 20); anchors.verticalCenter: parent.verticalCenter
                        elide: Text.ElideRight
                        text: si.modelData.label; color: fx.th.text
                        font.family: fx.th.sans; font.pixelSize: 12
                    }
                    Text {
                        id: siHint
                        visible: si.modelData.hint !== undefined
                        anchors { right: parent.right; rightMargin: 10; verticalCenter: parent.verticalCenter }
                        text: visible ? si.modelData.hint : ""
                        color: Qt.alpha(fx.th.text, 0.65); font.family: fx.th.sans; font.pixelSize: 12
                    }
                    MouseArea {
                        id: sma
                        anchors.fill: parent; hoverEnabled: true; enabled: !si.off
                        cursorShape: Qt.PointingHandCursor
                        onClicked: { var a = si.modelData.act; fx.menuItems = []; fx.subItems = []; a() }
                    }
                }
            }
        }
    }

    // Open with... dialog: the registered apps for one file's type (win.openWithApps,
    // filled by the openwith helper command from the xdg registry), a "default" mark on
    // the current default, and an Always checkbox that writes the same mimeapps.list
    // default the Settings default-apps page writes.
    property var openWithDlg: null   // {path, name} while the dialog is up
    property int openWithSel: -1
    property bool openWithAlways: false
    function askOpenWith(path, name) {
        menuItems = []; subItems = []; confirmPath = ""; inputMode = ""; props = null
        openWithSel = -1; openWithAlways = false
        openWithDlg = { path: path, name: name }
        fx.forceActiveFocus()
    }
    function submitOpenWith() {
        var apps = win.openWithApps
        if (openWithDlg === null || openWithSel < 0 || openWithSel >= apps.length) return
        var a = apps[openWithSel]
        if (openWithAlways && win.openWithMime !== "") win.setDefaultApp(win.openWithMime, a.id)
        win.launchWith(a.id, openWithDlg.path)
        closeAll()
    }

    // ---- modal dialogs ----
    Rectangle {   // dim; a click cancels (safe: cancel is the non-destructive side)
        anchors.fill: parent
        visible: fx.confirmPath !== "" || fx.inputMode !== "" || fx.props !== null || fx.openWithDlg !== null
        color: Qt.alpha(fx.th.text, 0.18)
        MouseArea { anchors.fill: parent; onClicked: fx.closeAll() }
    }
    Rectangle {
        id: confirmBox
        visible: fx.confirmPath !== ""
        anchors.centerIn: parent
        width: 370; height: confirmCol.height + 28
        radius: fx.th.radiusCard; color: fx.th.surface
        border.width: 1; border.color: fx.th.divider
        Bevel { th: fx.th }
        Column {
            id: confirmCol
            x: 14; y: 14; width: parent.width - 28; spacing: 10
            Text {
                width: parent.width; wrapMode: Text.Wrap
                text: fx.confirmMode === "empty" ? Lang.t("trail.confirm.empty", "Empty the Trash?") : "Move " + fx.confirmName + " to Trash?"
                color: fx.th.text; font.family: fx.th.sans; font.pixelSize: 14; font.bold: true
            }
            Text {
                width: parent.width; wrapMode: Text.Wrap
                text: fx.confirmMode === "empty" ? Lang.t("trail.confirm.empty.body", "Everything in the Trash is gone for good. There is no undo.") : Lang.t("trail.confirm.trash.body", "You can put it back from Trash.")
                color: fx.th.textMuted; font.family: fx.th.sans; font.pixelSize: 12
            }
            Row {
                anchors.right: parent.right; spacing: 8
                DialogButton { label: Lang.t("trail.cancel", "Cancel"); onPicked: fx.closeAll() }
                DialogButton { label: fx.confirmMode === "empty" ? Lang.t("trail.emptytrash", "Empty Trash") : Lang.t("trail.trash.move", "Move to Trash"); primary: true
                    onPicked: fx.acceptConfirm() }
            }
        }
    }
    Rectangle {
        id: propsBox
        visible: fx.props !== null
        onVisibleChanged: if (visible) fx.forceActiveFocus()
        anchors.centerIn: parent
        width: 370; height: propsCol.height + 28
        radius: fx.th.radiusCard; color: fx.th.surface
        border.width: 1; border.color: fx.th.divider
        Bevel { th: fx.th }
        Column {
            id: propsCol
            x: 14; y: 14; width: parent.width - 28; spacing: 8
            Text {
                width: parent.width; elide: Text.ElideMiddle
                text: fx.props !== null ? fx.props.name : ""
                color: fx.th.text; font.family: fx.th.sans; font.pixelSize: 14; font.bold: true
            }
            PropRow { label: "Kind"; value: fx.propsKind() }
            PropRow { label: Lang.t("trail.sort.size", "Size"); value: fx.props !== null && !fx.props.dir ? fx.win.fmtSize(fx.props.size) : "\u2014" }
            PropRow { label: "Modified"; value: fx.props !== null ? Qt.formatDateTime(fx.props.modified, "d MMM yyyy, hh:mm") : "" }
            PropRow { label: "Location"; value: fx.propsWhere() }
            Row {
                anchors.right: parent.right; spacing: 8
                DialogButton { label: "OK"; primary: true; onPicked: { fx.props = null; fx.win.refocusKeys() } }
            }
        }
    }
    component PropRow: Item {
        property string label
        property string value
        width: propsCol.width; height: Math.max(prl.implicitHeight, prv.implicitHeight)
        Text { id: prl; width: 90; text: parent.label; color: fx.th.textMuted; font.family: fx.th.sans; font.pixelSize: 12 }
        Text { id: prv; x: 98; width: parent.width - 98; wrapMode: Text.Wrap; text: parent.value; color: fx.th.text; font.family: fx.th.sans; font.pixelSize: 12 }
    }
    Rectangle {
        id: inputBox
        visible: fx.inputMode !== ""
        // The focus binding alone can lose the race with the dialog appearing;
        // aim the field again once it is visible, or the typing lands nowhere.
        onVisibleChanged: if (visible) nameEdit.forceActiveFocus()
        anchors.centerIn: parent
        width: 370; height: inputCol.height + 28
        radius: fx.th.radiusCard; color: fx.th.surface
        border.width: 1; border.color: fx.th.divider
        Bevel { th: fx.th }
        Column {
            id: inputCol
            x: 14; y: 14; width: parent.width - 28; spacing: 10
            Text {
                text: fx.inputMode === "rename" ? Lang.t("trail.rename", "Rename") : fx.inputMode === "extractto" ? "Extract to..."
                    : fx.inputMode === "password" ? Lang.t("trail.password", "Password required")
                    : fx.inputMode === "mkfile" ? "New text file"
                    : fx.inputMode === "goto" ? "Go to folder"
                    : fx.inputMode === "compress" ? Lang.t("trail.compress", "Compress") : "New folder"
                color: fx.th.text; font.family: fx.th.sans; font.pixelSize: 14; font.bold: true
            }
            Text {
                visible: fx.inputMode === "password"
                width: parent.width; wrapMode: Text.Wrap
                text: Lang.t("trail.password.body", "This archive is protected. Enter its password to continue.")
                color: fx.th.textMuted; font.family: fx.th.sans; font.pixelSize: 12
            }
            Rectangle {
                width: parent.width; height: 30; radius: 4
                color: fx.th.surfaceAlt; border.width: 1; border.color: fx.th.divider
                TextInput {
                    id: nameEdit
                    anchors { fill: parent; leftMargin: 8; rightMargin: 8 }
                    verticalAlignment: TextInput.AlignVCenter; clip: true
                    echoMode: fx.inputMode === "password" ? TextInput.Password : TextInput.Normal
                    color: fx.th.text; font.family: fx.th.sans; font.pixelSize: 13; selectByMouse: true
                    focus: fx.inputMode !== ""
                    onAccepted: fx.submitName()
                    Keys.onEscapePressed: fx.closeAll()
                }
            }
            Row {
                visible: fx.inputMode === "compress"
                spacing: 6
                Repeater {
                    model: fx.compressExts
                    delegate: Rectangle {
                        id: fmtChip
                        required property int index
                        required property var modelData
                        width: fmtText.implicitWidth + 16; height: 26; radius: fx.th.radiusPill
                        color: fx.compressFmt === fmtChip.index ? fx.th.accent : fx.th.surfaceAlt
                        border.width: 1; border.color: fx.th.divider
                        Text {
                            id: fmtText
                            anchors.centerIn: parent; text: fmtChip.modelData
                            color: fx.compressFmt === fmtChip.index ? fx.accentText() : fx.th.text
                            font.family: fx.th.sans; font.pixelSize: 12
                        }
                        MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: fx.compressFmt = fmtChip.index }
                    }
                }
            }
            Rectangle {
                visible: fx.inputMode === "compress"
                width: parent.width; height: 30; radius: 4
                color: fx.th.surfaceAlt; border.width: 1; border.color: fx.th.divider
                TextInput {
                    id: pwEdit
                    anchors { fill: parent; leftMargin: 8; rightMargin: 8 }
                    verticalAlignment: TextInput.AlignVCenter; clip: true
                    echoMode: TextInput.Password
                    color: fx.th.text; font.family: fx.th.sans; font.pixelSize: 13; selectByMouse: true
                    onAccepted: fx.submitName()
                    Keys.onEscapePressed: fx.closeAll()
                }
                Text {
                    anchors { left: parent.left; leftMargin: 8; verticalCenter: parent.verticalCenter }
                    visible: pwEdit.text === ""
                    text: "Password (optional, zip and 7z only)"
                    color: fx.th.textMuted; font.family: fx.th.sans; font.pixelSize: 12
                }
            }
            Row {
                anchors.right: parent.right; spacing: 8
                DialogButton { label: Lang.t("trail.cancel", "Cancel"); onPicked: fx.closeAll() }
                DialogButton { label: fx.inputMode === "rename" ? Lang.t("trail.rename", "Rename") : fx.inputMode === "extractto" ? "Extract"
                    : fx.inputMode === "password" ? "OK" : fx.inputMode === "goto" ? "Go" : fx.inputMode === "compress" ? Lang.t("trail.compress", "Compress") : "Create"; primary: true; onPicked: fx.submitName() }
                // mkfile shares "Create".
            }
        }
    }
    Rectangle {
        id: openWithBox
        visible: fx.openWithDlg !== null
        anchors.centerIn: parent
        width: 370; height: owCol.height + 28
        radius: fx.th.radiusCard; color: fx.th.surface
        border.width: 1; border.color: fx.th.divider
        Bevel { th: fx.th }
        Column {
            id: owCol
            x: 14; y: 14; width: parent.width - 28; spacing: 8
            Text { text: Lang.t("trail.openwith.title", "Open with"); color: fx.th.text; font.family: fx.th.sans; font.pixelSize: 14; font.bold: true }
            Text { width: parent.width; elide: Text.ElideMiddle; text: fx.openWithDlg !== null ? fx.openWithDlg.name : ""; color: fx.th.textMuted; font.family: fx.th.sans; font.pixelSize: 12 }
            Text { visible: fx.win.openWithApps.length === 0; text: Lang.t("trail.openwith.none", "No apps registered"); color: fx.th.textMuted; font.family: fx.th.sans; font.pixelSize: 12 }
            Column {
                width: parent.width; spacing: 2
                Repeater {
                    model: fx.openWithDlg !== null ? fx.win.openWithApps : []
                    delegate: Rectangle {
                        id: owRow
                        required property int index
                        required property var modelData
                        width: owCol.width; height: 28; radius: fx.th.radiusCard / 2
                        color: fx.openWithSel === owRow.index ? Qt.alpha(fx.th.accent, 0.15) : (owMa.containsMouse ? Qt.alpha(fx.th.accent, 0.08) : "transparent")
                        Rectangle {
                            x: 6; anchors.verticalCenter: parent.verticalCenter
                            width: 12; height: 12; radius: 6
                            color: "transparent"; border.width: 1
                            border.color: fx.openWithSel === owRow.index ? fx.th.accent : fx.th.textMuted
                            Rectangle { visible: fx.openWithSel === owRow.index; anchors.centerIn: parent; width: 6; height: 6; radius: 3; color: fx.th.accent }
                        }
                        Text { x: 26; width: parent.width - 90; anchors.verticalCenter: parent.verticalCenter; elide: Text.ElideRight; text: owRow.modelData.name; color: fx.th.text; font.family: fx.th.sans; font.pixelSize: 12 }
                        Text { visible: owRow.modelData.id === fx.win.openWithDefault; anchors { right: parent.right; rightMargin: 8; verticalCenter: parent.verticalCenter } text: Lang.t("trail.openwith.default", "default"); color: fx.th.textMuted; font.family: fx.th.sans; font.pixelSize: 11 }
                        MouseArea { id: owMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: fx.openWithSel = owRow.index }
                    }
                }
            }
            Item {
                width: parent.width; height: 20
                Row {
                    spacing: 8; anchors.fill: parent
                    Rectangle {
                        width: 14; height: 14; radius: 3; anchors.verticalCenter: parent.verticalCenter
                        color: fx.openWithAlways ? fx.th.accent : "transparent"
                        border.width: 1; border.color: fx.openWithAlways ? fx.th.accent : fx.th.textMuted
                        Text { visible: fx.openWithAlways; anchors.centerIn: parent; text: "\u2713"; color: fx.accentText(); font.pixelSize: 11 }
                    }
                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        text: Lang.t("trail.openwith.always", "Always use this app for this file type")
                        color: fx.th.text; font.family: fx.th.sans; font.pixelSize: 12
                    }
                }
                MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: fx.openWithAlways = !fx.openWithAlways }
            }
            Row {
                anchors.right: parent.right; spacing: 8
                DialogButton { label: Lang.t("trail.cancel", "Cancel"); onPicked: fx.closeAll() }
                DialogButton { label: Lang.t("trail.open", "Open"); primary: true; onPicked: fx.submitOpenWith() }
            }
        }
    }
    component DialogButton: Rectangle {
        id: db
        property string label
        property bool primary: false
        signal picked()
        width: dbl.implicitWidth + 24; height: 28; radius: fx.th.radiusCard / 2
        color: db.primary ? fx.th.accent : fx.th.surfaceAlt
        border.width: db.primary ? 0 : 1; border.color: fx.th.divider
        Text {
            id: dbl
            anchors.centerIn: parent; text: db.label
            color: db.primary ? fx.accentText() : fx.th.text
            font.family: fx.th.sans; font.pixelSize: 12; font.bold: db.primary
        }
        MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: db.picked() }
    }

    // ---- toast ----
    Rectangle {
        id: toast
        visible: fx.win.statusMsg !== ""
        anchors { bottom: parent.bottom; horizontalCenter: parent.horizontalCenter; bottomMargin: 16 }
        width: Math.min(toastText.implicitWidth + 28, fx.width - 40); height: 32
        radius: fx.th.radiusPill
        color: fx.th.surfaceAlt; border.width: 1; border.color: fx.th.divider
        Bevel { th: fx.th }
        Text {
            id: toastText
            anchors.centerIn: parent; width: parent.width - 24; elide: Text.ElideRight
            horizontalAlignment: Text.AlignHCenter
            text: fx.win.statusMsg; color: fx.th.text; font.family: fx.th.sans; font.pixelSize: 12
        }
    }
    Timer { id: toastTimer; interval: 2800; onTriggered: fx.win.statusMsg = "" }
    Connections {
        target: fx.win
        function onStatusMsgChanged() { if (fx.win.statusMsg !== "") toastTimer.restart() }
    }
}
