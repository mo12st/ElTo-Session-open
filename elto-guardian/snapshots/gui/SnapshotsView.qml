// ElTo Snapshots — the view. Pure QtQuick on purpose: no Quickshell imports,
// so it renders in any Qt 6 QML runtime. Main.qml (Quickshell) feeds it real
// data from `elto-snapshots --tsv`; previewMode fills sample rows so the page
// can be rendered and checked without a live snapper.
//
// Colors default to the ElTo soft-paper palette; Main.qml rebinds them to the
// live Theme singleton when running inside the ElTo shell.
import QtQuick

Rectangle {
    id: view

    // ---- data fed by Main.qml (or previewMode) ----
    property var snapshots: []        // {num, type, pre, date, user, cleanup, description, userdata}
    property string statusLine: ""
    property bool busy: false
    property string busyText: ""
    property string notice: ""        // last backend message (error or info)
    property bool rollbackStaged: false
    property bool previewMode: false

    // ---- i18n: Main.qml injects tr(); English fallback keeps the view standalone ----
    property var en: ({
        "appTitle": "ElTo Snapshots",
        "subtitle": "System snapshots and rollback (btrfs + snapper)",
        "refresh": "Refresh",
        "newSnapshot": "New snapshot",
        "descPlaceholder": "Description (optional)",
        "create": "Create",
        "rollback": "Roll back to #%1",
        "rollbackIdle": "Roll back to a snapshot",
        "rollbackConfirm": "Confirm rollback to #%1",
        "cancel": "Cancel",
        "rebootNow": "Reboot now",
        "rebootHint": "Rollback is staged. It takes effect after a reboot.",
        "grubHint": "You can also boot any snapshot read-only: pick \"ElTo snapshots\" in the GRUB boot menu.",
        "emptyList": "No snapshots yet. They appear automatically around system updates, or create one now.",
        "current": "current system",
        "busyWorking": "Working...",
        "statusOff": "Snapshots are not configured on this installation.",
        "snapshotsWord": "snapshot(s)"
    })
    property var tr: function (k) { return en[k] !== undefined ? en[k] : k }
    function t(k, arg) {
        var s = tr(k)
        return arg !== undefined ? s.replace("%1", arg) : s
    }

    // ---- theme (soft-paper defaults; Main.qml binds the live Theme tokens) ----
    property color cSurface: "#f6f1e4"
    property color cSurfaceAlt: "#efe9d8"
    property color cText: "#283a32"
    property color cTextMuted: "#4c7860"
    property color cAccent: "#a05040"
    property color cSelection: "#cfe3d4"
    property color cDivider: "#e0d9c4"
    property color cDanger: "#a05040"
    property int radiusCard: 14

    signal refreshRequested()
    signal createRequested(string desc)
    signal rollbackRequested(int num)
    signal rebootRequested()

    property int selectedNum: -1
    property bool confirmingRollback: false

    color: "transparent"
    implicitWidth: 740
    implicitHeight: 540

    Component.onCompleted: {
        if (previewMode) {
            statusLine = "4 " + t("snapshotsWord") + " · cleanup timer: enabled"
            snapshots = [
                { num: 0,  type: "single", pre: "",  date: "",                          user: "root", cleanup: "",       description: t("current"), userdata: "" },
                { num: 12, type: "post",   pre: "11", date: "Tue 01 Dec 2026 09:41",    user: "root", cleanup: "number", description: "pacman -Syu",  userdata: "" },
                { num: 11, type: "pre",    pre: "",   date: "Tue 01 Dec 2026 09:40",    user: "root", cleanup: "number", description: "pacman -Syu",  userdata: "" },
                { num: 9,  type: "single", pre: "",   date: "Sun 29 Nov 2026 18:02",    user: "root", cleanup: "number", description: "before theme test", userdata: "elto=manual" }
            ]
            selectedNum = 11
        }
    }

    function applyTsv(text, exitCode) {
        var rows = []
        var lines = text.split("\n")
        for (var i = 0; i < lines.length; i++) {
            var line = lines[i]
            if (!line || line.trim() === "") continue
            var f = line.split("\t")
            if (f.length < 7) continue
            rows.push({
                num: parseInt(f[0]) || 0, type: f[1], pre: f[2], date: f[3],
                user: f[4], cleanup: f[5], description: f[6] || (parseInt(f[0]) === 0 ? t("current") : ""),
                userdata: f[7] || ""
            })
        }
        snapshots = rows
        if (rows.length > 0) selectedNum = rows[0].num
    }

    Rectangle {
        anchors.fill: parent
        anchors.margins: 10
        radius: view.radiusCard
        color: view.cSurface
        border.width: 1
        border.color: view.cDivider
        clip: true

        Column {
            anchors.fill: parent
            anchors.margins: 18
            spacing: 12

            // ---------- header ----------
            Item {
                width: parent.width
                height: 52
                Column {
                    anchors.left: parent.left
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 2
                    Text {
                        text: view.t("appTitle")
                        color: view.cText
                        font.pixelSize: 20
                        font.bold: true
                    }
                    Text {
                        text: view.statusLine !== "" ? view.statusLine : view.t("subtitle")
                        color: view.cTextMuted
                        font.pixelSize: 12
                    }
                }
                Rectangle {
                    anchors.right: parent.right
                    anchors.verticalCenter: parent.verticalCenter
                    width: 96; height: 30
                    radius: 15
                    color: refreshMouse.containsMouse ? view.cSelection : view.cSurfaceAlt
                    border.width: 1; border.color: view.cDivider
                    Text { anchors.centerIn: parent; text: view.t("refresh"); color: view.cText; font.pixelSize: 13 }
                    MouseArea {
                        id: refreshMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        onClicked: view.refreshRequested()
                    }
                }
            }

            Rectangle { width: parent.width; height: 1; color: view.cDivider }

            // ---------- snapshot list ----------
            Rectangle {
                width: parent.width
                height: parent.height - 52 - 12 - 1 - 12 - 84 - 12 - 34 - 12 - 12
                radius: view.radiusCard
                color: view.cSurfaceAlt
                border.width: 1; border.color: view.cDivider
                clip: true

                ListView {
                    id: list
                    anchors.fill: parent
                    anchors.margins: 6
                    spacing: 4
                    model: view.snapshots
                    delegate: Rectangle {
                        width: list.width
                        height: 46
                        radius: 10
                        color: view.selectedNum === modelData.num ? view.cSelection
                             : rowMouse.containsMouse ? Qt.rgba(view.cSelection.r, view.cSelection.g, view.cSelection.b, 0.45)
                             : "transparent"
                        Rectangle {
                            id: badge
                            anchors.left: parent.left
                            anchors.leftMargin: 10
                            anchors.verticalCenter: parent.verticalCenter
                            width: 62; height: 22
                            radius: 11
                            color: modelData.num === 0 ? view.cSelection : view.cDivider
                            Text {
                                anchors.centerIn: parent
                                text: modelData.num === 0 ? "now" : modelData.type
                                color: view.cText
                                font.pixelSize: 11
                            }
                        }
                        Column {
                            anchors.left: badge.right
                            anchors.leftMargin: 12
                            anchors.right: parent.right
                            anchors.rightMargin: 10
                            anchors.verticalCenter: parent.verticalCenter
                            spacing: 1
                            Text {
                                text: modelData.num === 0 ? view.t("current")
                                    : "#" + modelData.num + "  " + modelData.description
                                color: view.cText
                                font.pixelSize: 13
                                elide: Text.ElideRight
                                width: parent.width
                            }
                            Text {
                                text: modelData.num === 0 ? ""
                                    : (modelData.date + (modelData.pre !== "" ? "  ·  pre #" + modelData.pre : ""))
                                color: view.cTextMuted
                                font.pixelSize: 11
                                elide: Text.ElideRight
                                width: parent.width
                                visible: text !== ""
                            }
                        }
                        MouseArea {
                            id: rowMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            onClicked: {
                                view.selectedNum = modelData.num
                                view.confirmingRollback = false
                            }
                        }
                    }
                }
                Text {
                    anchors.centerIn: parent
                    visible: view.snapshots.length === 0
                    text: view.t("emptyList")
                    color: view.cTextMuted
                    font.pixelSize: 13
                    width: parent.width - 40
                    wrapMode: Text.WordWrap
                    horizontalAlignment: Text.AlignHCenter
                }
            }

            // ---------- create row ----------
            Item {
                width: parent.width
                height: 34
                Rectangle {
                    anchors.left: parent.left
                    anchors.verticalCenter: parent.verticalCenter
                    width: parent.width - 190
                    height: 34
                    radius: 10
                    color: view.cSurfaceAlt
                    border.width: 1
                    border.color: descInput.activeFocus ? view.cAccent : view.cDivider
                    TextInput {
                        id: descInput
                        anchors.fill: parent
                        anchors.leftMargin: 10
                        anchors.rightMargin: 10
                        verticalAlignment: Text.AlignVCenter
                        color: view.cText
                        font.pixelSize: 13
                        clip: true
                        Text {
                            anchors.left: parent.left
                            anchors.verticalCenter: parent.verticalCenter
                            visible: descInput.text === ""
                            text: view.t("descPlaceholder")
                            color: view.cTextMuted
                            font.pixelSize: 13
                        }
                    }
                }
                Rectangle {
                    anchors.right: parent.right
                    anchors.verticalCenter: parent.verticalCenter
                    width: 180; height: 34
                    radius: 17
                    color: createMouse.containsMouse ? Qt.darker(view.cAccent, 1.08) : view.cAccent
                    Text { anchors.centerIn: parent; text: view.t("newSnapshot"); color: "#ffffff"; font.pixelSize: 13 }
                    MouseArea {
                        id: createMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        onClicked: {
                            view.createRequested(descInput.text)
                            descInput.text = ""
                        }
                    }
                }
            }

            // ---------- rollback / reboot row ----------
            Item {
                width: parent.width
                height: 84
                visible: true
                Column {
                    anchors.fill: parent
                    spacing: 8

                    Rectangle {
                        width: parent.width
                        height: 36
                        radius: 10
                        color: view.rollbackStaged ? view.cSelection : view.cSurfaceAlt
                        border.width: 1; border.color: view.cDivider
                        Text {
                            anchors.centerIn: parent
                            width: parent.width - 20
                            horizontalAlignment: Text.AlignHCenter
                            wrapMode: Text.WordWrap
                            font.pixelSize: 12
                            color: view.cTextMuted
                            text: view.notice !== "" ? view.notice
                                : view.rollbackStaged ? view.t("rebootHint")
                                : view.t("grubHint")
                        }
                    }

                    Item {
                        width: parent.width
                        height: 34
                        // rollback button (danger) — two-step confirm
                        Rectangle {
                            anchors.right: parent.right
                            anchors.verticalCenter: parent.verticalCenter
                            width: view.rollbackStaged ? 130 : (view.confirmingRollback ? 230 : 200)
                            height: 34
                            radius: 17
                            color: view.rollbackStaged ? Qt.darker(view.cDanger, 1.1)
                                 : view.confirmingRollback ? view.cDanger
                                 : (rollbackMouse.containsMouse ? view.cSurfaceAlt : "transparent")
                            border.width: 1
                            border.color: view.cDanger
                            enabled: view.rollbackStaged || (view.selectedNum > 0 && !view.busy)
                            opacity: enabled ? 1 : 0.45
                            Text {
                                anchors.centerIn: parent
                                font.pixelSize: 13
                                color: (view.rollbackStaged || view.confirmingRollback) ? "#ffffff" : view.cDanger
                                text: view.rollbackStaged ? view.t("rebootNow")
                                    : view.confirmingRollback ? view.t("rollbackConfirm", view.selectedNum)
                                    : view.selectedNum > 0 ? view.t("rollback", view.selectedNum)
                                    : view.t("rollbackIdle")
                            }
                            MouseArea {
                                id: rollbackMouse
                                anchors.fill: parent
                                hoverEnabled: true
                                onClicked: {
                                    if (view.rollbackStaged) { view.rebootRequested(); return }
                                    if (!view.confirmingRollback) { view.confirmingRollback = true; return }
                                    view.confirmingRollback = false
                                    view.rollbackRequested(view.selectedNum)
                                }
                            }
                        }
                        // cancel confirm
                        Text {
                            anchors.right: parent.right
                            anchors.rightMargin: (view.confirmingRollback ? 240 : 0)
                            anchors.verticalCenter: parent.verticalCenter
                            visible: view.confirmingRollback && !view.rollbackStaged
                            text: view.t("cancel")
                            color: view.cTextMuted
                            font.pixelSize: 12
                            MouseArea {
                                anchors.fill: parent
                                onClicked: view.confirmingRollback = false
                            }
                        }
                    }
                }
            }
        }

        // ---------- busy veil ----------
        Rectangle {
            anchors.fill: parent
            visible: view.busy
            color: Qt.rgba(view.cSurface.r, view.cSurface.g, view.cSurface.b, 0.75)
            Text {
                anchors.centerIn: parent
                text: view.busyText !== "" ? view.busyText : view.t("busyWorking")
                color: view.cText
                font.pixelSize: 14
            }
        }
    }
}
