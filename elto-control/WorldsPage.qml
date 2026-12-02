// Worlds section of ElTo Control: the Worlds store pages (Discover, Installed, Updates, Downloads, Customize, Taskbar)
// from elto-worlds/manager/ui, shown inside this window and styled by WorldsStyle (the Control theme).
import QtQuick

Item {
    id: page
    property string tab: "discover"
    property string category: "worlds"
    property string query: ""
    WorldsStyle { id: wStyle }
    StoreBridge { id: wBridge }

    readonly property var tabs: [
        { id: "discover", t: Lang.t("store.tab.discover", "Discover") },
        { id: "installed", t: Lang.t("store.tab.installed", "Installed") },
        { id: "updates", t: Lang.t("store.tab.updates", "Updates") },
        { id: "downloads", t: Lang.t("store.tab.downloads", "Downloads") },
        { id: "taskbar", t: Lang.t("nav.taskbar", "Taskbar and notch") },
        { id: "customize", t: Lang.t("store.tab.customize", "Customize") }
    ]
    readonly property var cats: [
        { id: "worlds", t: Lang.t("nav.worlds", "Worlds") },
        { id: "rices", t: Lang.t("nav.rices", "Rices") },
        { id: "window-frame", t: Lang.t("nav.frames", "Window frames") },
        { id: "color-scheme", t: Lang.t("nav.colors", "Color schemes") },
        { id: "icons", t: Lang.t("nav.icons", "Icons") },
        { id: "cursor", t: Lang.t("nav.cursors", "Cursors") },
        { id: "fonts", t: Lang.t("nav.fonts", "Fonts") },
        { id: "wallpapers", t: Lang.t("nav.wallpapers", "Wallpapers") },
        { id: "sounds", t: Lang.t("nav.sounds", "Sounds") }
    ]

    Column {
        anchors.fill: parent
        spacing: 0
        // tab strip + search
        Item {
            width: parent.width; height: 44
            Row {
                x: 28; anchors.verticalCenter: parent.verticalCenter; spacing: 4
                Repeater {
                    model: page.tabs
                    Rectangle {
                        required property var modelData
                        readonly property bool cur: page.tab === modelData.id
                        height: 30; width: lbl.implicitWidth + 24; radius: Theme.radiusCard
                        color: cur ? Theme.selection : "transparent"
                        Text { id: lbl; anchors.centerIn: parent; text: modelData.t; color: cur ? Theme.text : Theme.textMuted; font.family: Theme.sans; font.pixelSize: 13; font.weight: cur ? Font.DemiBold : Font.Normal }
                        MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: page.tab = modelData.id }
                    }
                }
            }
            Rectangle {
                visible: page.tab === "discover"
                anchors { right: parent.right; rightMargin: 28; verticalCenter: parent.verticalCenter }
                width: 220; height: 30; radius: Theme.radiusCard; color: Theme.surface
                border.width: sIn.activeFocus ? 2 : 1; border.color: sIn.activeFocus ? Theme.focusRing : Theme.borderStrong
                TextInput {
                    id: sIn
                    anchors { fill: parent; leftMargin: 10; rightMargin: 10 }
                    verticalAlignment: TextInput.AlignVCenter; clip: true
                    font.family: Theme.sans; font.pixelSize: 13; color: Theme.text
                    onTextChanged: page.query = text
                    Text { visible: sIn.text === ""; anchors.verticalCenter: parent.verticalCenter; text: "Search worlds and parts"; color: Theme.textMuted; font: sIn.font }
                }
            }
        }
        // category chips (Discover only)
        Flow {
            visible: page.tab === "discover"
            x: 28; width: parent.width - 56; spacing: 6
            height: visible ? implicitHeight + 8 : 0
            Repeater {
                model: page.cats
                Rectangle {
                    required property var modelData
                    readonly property bool cur: page.category === modelData.id
                    height: 26; width: cl.implicitWidth + 20; radius: 13
                    color: cur ? Theme.accent : "transparent"; border.width: cur ? 0 : 1; border.color: Theme.divider
                    Text { id: cl; anchors.centerIn: parent; text: modelData.t; color: cur ? Theme.surface : Theme.text; font.family: Theme.sans; font.pixelSize: 12 }
                    MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: { sIn.text = ""; page.category = modelData.id } }
                }
            }
        }
        Loader {
            width: parent.width
            height: parent.height - 44 - (page.tab === "discover" ? 34 * Math.max(1, Math.ceil(page.cats.length / 8)) : 0)
            sourceComponent: page.tab === "discover" ? discoverC : page.tab === "installed" ? installedC
                : page.tab === "updates" ? updatesC : page.tab === "downloads" ? downloadsC
                : page.tab === "taskbar" ? taskbarC : customizeC
        }
    }
    Component { id: discoverC; DiscoverPage { st: wStyle; bridge: wBridge; category: page.category; query: page.query } }
    Component { id: installedC; InstalledPage { st: wStyle; bridge: wBridge } }
    Component { id: updatesC; UpdatesPage { st: wStyle; bridge: wBridge } }
    Component { id: downloadsC; DownloadsPage { st: wStyle; bridge: wBridge } }
    Component { id: taskbarC; TaskbarPage { st: wStyle; bridge: wBridge } }
    Component { id: customizeC; CustomizePage { st: wStyle; bridge: wBridge } }
}
