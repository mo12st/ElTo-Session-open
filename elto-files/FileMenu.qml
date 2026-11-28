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

    // ---- context menu ----
    property var menuItems: []
    property real menuX: 0
    property real menuY: 0
    function openMenu(x, y, items) { confirmPath = ""; inputMode = ""; menuItems = items; menuX = x; menuY = y }
    function closeAll() { menuItems = []; confirmPath = ""; inputMode = "" }

    // ---- confirm (Move to Trash) ----
    property string confirmPath: ""
    property string confirmName: ""
    function askTrash(path, name) { menuItems = []; inputMode = ""; confirmPath = path; confirmName = name }

    // ---- name dialog (rename / new folder) ----
    property string inputMode: ""   // "rename" | "mkdir"
    property string inputPath: ""
    function askRename(path, name) {
        menuItems = []; confirmPath = ""; inputMode = "rename"; inputPath = path
        nameEdit.text = name
        // Like Dolphin's inline rename: preselect the base name, not the extension.
        var dot = name.lastIndexOf(".")
        nameEdit.select(0, dot > 0 && dot < name.length - 1 ? dot : name.length)
    }
    function askMkdir() { menuItems = []; confirmPath = ""; inputMode = "mkdir"; inputPath = ""; nameEdit.text = "New folder"; nameEdit.selectAll() }
    function askExtractTo(path) { menuItems = []; confirmPath = ""; inputMode = "extractto"; inputPath = path; nameEdit.text = win.path; nameEdit.selectAll() }
    function submitName() {
        var t = nameEdit.text.trim()
        if (t === "") return
        if (inputMode === "rename") win.runOp("rename", [inputPath, t])
        else if (inputMode === "mkdir") win.runOp("mkdir", [win.path, t])
        else if (inputMode === "extractto") win.extractTo(inputPath, t)
        inputMode = ""
    }

    // Click-off layer for the menu.
    MouseArea {
        anchors.fill: parent
        visible: fx.menuItems.length > 0
        acceptedButtons: Qt.LeftButton | Qt.RightButton
        onPressed: fx.menuItems = []
    }
    Rectangle {
        id: menuBox
        visible: fx.menuItems.length > 0
        x: Math.max(4, Math.min(fx.menuX, fx.width - width - 8))
        y: Math.max(4, Math.min(fx.menuY, fx.height - height - 8))
        width: 190; height: menuCol.height + 8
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
                    width: menuCol.width; height: 28; radius: 4
                    opacity: mi.off ? 0.45 : 1
                    color: mma.containsMouse && !mi.off ? Qt.alpha(fx.th.accent, 0.18) : "transparent"
                    Text {
                        x: 10; anchors.verticalCenter: parent.verticalCenter
                        text: mi.modelData.label; color: fx.th.text
                        font.family: fx.th.sans; font.pixelSize: 12
                    }
                    MouseArea {
                        id: mma
                        anchors.fill: parent; hoverEnabled: true; enabled: !mi.off
                        cursorShape: Qt.PointingHandCursor
                        onClicked: { var a = mi.modelData.act; fx.menuItems = []; a() }
                    }
                }
            }
        }
    }

    // ---- modal dialogs ----
    Rectangle {   // dim; a click cancels (safe: cancel is the non-destructive side)
        anchors.fill: parent
        visible: fx.confirmPath !== "" || fx.inputMode !== ""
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
                text: "Move '" + fx.confirmName + "' to Trash?"
                color: fx.th.text; font.family: fx.th.sans; font.pixelSize: 14; font.bold: true
            }
            Text {
                width: parent.width; wrapMode: Text.Wrap
                text: "You can put it back from Trash."
                color: fx.th.textMuted; font.family: fx.th.sans; font.pixelSize: 12
            }
            Row {
                anchors.right: parent.right; spacing: 8
                DialogButton { label: "Cancel"; onPicked: fx.closeAll() }
                DialogButton { label: "Move to Trash"; primary: true
                    onPicked: { var p = fx.confirmPath; fx.closeAll(); fx.win.runOp("trash", [p]) } }
            }
        }
    }
    Rectangle {
        id: inputBox
        visible: fx.inputMode !== ""
        anchors.centerIn: parent
        width: 370; height: inputCol.height + 28
        radius: fx.th.radiusCard; color: fx.th.surface
        border.width: 1; border.color: fx.th.divider
        Bevel { th: fx.th }
        Column {
            id: inputCol
            x: 14; y: 14; width: parent.width - 28; spacing: 10
            Text {
                text: fx.inputMode === "rename" ? "Rename" : fx.inputMode === "extractto" ? "Extract to..." : "New folder"
                color: fx.th.text; font.family: fx.th.sans; font.pixelSize: 14; font.bold: true
            }
            Rectangle {
                width: parent.width; height: 30; radius: 4
                color: fx.th.surfaceAlt; border.width: 1; border.color: fx.th.divider
                TextInput {
                    id: nameEdit
                    anchors { fill: parent; leftMargin: 8; rightMargin: 8 }
                    verticalAlignment: TextInput.AlignVCenter; clip: true
                    color: fx.th.text; font.family: fx.th.sans; font.pixelSize: 13; selectByMouse: true
                    focus: fx.inputMode !== ""
                    onAccepted: fx.submitName()
                    Keys.onEscapePressed: fx.closeAll()
                }
            }
            Row {
                anchors.right: parent.right; spacing: 8
                DialogButton { label: "Cancel"; onPicked: fx.closeAll() }
                DialogButton { label: fx.inputMode === "rename" ? "Rename" : fx.inputMode === "extractto" ? "Extract" : "Create"; primary: true; onPicked: fx.submitName() }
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
