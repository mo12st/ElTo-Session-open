// Store sidebar (turquoise concept): LOOKS / PARTS OF A LOOK / SYSTEM / YOURS.
// Rows with no backing feature yet are greyed ("soon"); list-only rows carry a "link" tag.
// Picking a YOURS row emits "tab:<id>" so the window can switch its header tab.
import QtQuick

Flickable {
    id: nav
    property var st: ManagerStyle {}
    property string selected: "worlds"
    property int updatesCount: 0
    signal picked(string id)

    contentWidth: width; contentHeight: col.height + 16
    clip: true; boundsBehavior: Flickable.StopAtBounds

    readonly property var groups: [
        { h: "LOOKS", rows: [
            { id: "worlds", t: Lang.t("nav.worlds", "Worlds"), i: "worlds" },
            { id: "rices", t: Lang.t("nav.rices", "Rices - GitHub"), i: "rices" },
            { id: "functions", t: Lang.t("nav.functions", "Functions - GitHub"), i: "functions", tag: "link" } ] },
        { h: "PARTS OF A LOOK", rows: [
            { id: "window-frame", t: Lang.t("nav.frames", "Window frames"), i: "window-frame" },
            { id: "color-scheme", t: Lang.t("nav.colors", "Color schemes"), i: "color-scheme" },
            { id: "icons", t: Lang.t("nav.icons", "Icons"), i: "icons" },
            { id: "cursor", t: Lang.t("nav.cursors", "Cursors"), i: "cursor" },
            { id: "fonts", t: Lang.t("nav.fonts", "Fonts"), i: "fonts" },
            { id: "wallpapers", t: Lang.t("nav.wallpapers", "Wallpapers"), i: "wallpapers" },
            { id: "sounds", t: Lang.t("nav.sounds", "Sounds"), i: "sounds" },
            { id: "widgets", t: Lang.t("nav.kvantum", "Kvantum"), i: "widgets" },
            { id: "taskbar", t: Lang.t("nav.taskbar", "Taskbar and notch"), i: "taskbar" } ] },
        { h: "SYSTEM", rows: [
            { id: "greeter", t: Lang.t("nav.greeter", "Greeter"), i: "greeter", tag: "link" },
            { id: "lockscreen", t: Lang.t("nav.lock", "Lock screen"), i: "lock", tag: "link" },
            { id: "boot-menu", t: Lang.t("nav.grub", "GRUB menu"), i: "boot-menu" },
            { id: "boot", t: Lang.t("nav.boot", "Boot and splash"), i: "boot" },
            { id: "animations", t: Lang.t("nav.animations", "Animations"), i: "animations", tag: "link" },
            { id: "filemanager", t: Lang.t("nav.filemanager", "File manager"), i: "filemanager", soon: true, tag: "soon" } ] },
        { h: "YOURS", rows: [
            { id: "tab:installed", t: Lang.t("store.tab.installed", "Installed"), i: "installed" },
            { id: "tab:updates", t: Lang.t("store.tab.updates", "Updates"), i: "updates", badge: true },
            { id: "tab:downloads", t: Lang.t("store.tab.downloads", "Downloads"), i: "downloads" } ] }
    ]

    Column {
        id: col
        width: nav.width; spacing: 0
        Repeater {
            model: nav.groups
            Column {
                required property var modelData
                width: col.width
                Text {
                    x: 12; topPadding: 12; bottomPadding: 4
                    text: modelData.h; color: nav.st.muted; opacity: 0.8
                    font.pixelSize: 10; font.bold: true; font.letterSpacing: 1.2
                }
                Repeater {
                    model: modelData.rows
                    Rectangle {
                        id: row
                        required property var modelData
                        readonly property bool sel: nav.selected === modelData.id
                        readonly property bool dim: modelData.soon === true
                        width: col.width; height: 29; radius: 15
                        color: sel ? nav.st.accent : "transparent"
                        MIcon {
                            x: 12; anchors.verticalCenter: parent.verticalCenter; size: 17
                            name: row.modelData.i
                            tint: row.sel ? "#ffffff" : (row.dim ? nav.st.muted : nav.st.accent)
                            opacity: row.dim ? 0.55 : 1
                        }
                        Text {
                            x: 39; anchors.verticalCenter: parent.verticalCenter
                            text: row.modelData.t
                            color: row.sel ? "#ffffff" : (row.dim ? nav.st.muted : nav.st.ink)
                            opacity: row.dim ? 0.7 : 1
                            font.pixelSize: 13; font.bold: row.sel
                        }
                        Text {
                            visible: (row.modelData.tag || "") !== ""
                            anchors { right: parent.right; rightMargin: 12; verticalCenter: parent.verticalCenter }
                            text: row.modelData.tag || ""; color: nav.st.muted; opacity: 0.8; font.pixelSize: 10
                        }
                        Rectangle {
                            visible: row.modelData.badge === true && nav.updatesCount > 0
                            anchors { right: parent.right; rightMargin: 10; verticalCenter: parent.verticalCenter }
                            width: 20; height: 18; radius: 9; color: nav.st.gold
                            Text { anchors.centerIn: parent; text: nav.updatesCount; color: "#ffffff"; font.pixelSize: 10; font.bold: true }
                        }
                        MouseArea {
                            anchors.fill: parent; enabled: !row.dim
                            cursorShape: row.dim ? Qt.ArrowCursor : Qt.PointingHandCursor
                            onClicked: nav.picked(row.modelData.id)
                        }
                    }
                }
            }
        }
    }
}
