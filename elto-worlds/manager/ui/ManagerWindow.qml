//@ pragma AppId elto-worlds

// ElTo Worlds manager: the store front-end. Standalone:
//   quickshell -p ManagerWindow.qml
// Five tabs on the approved lapis/amber design; every action goes through
// StoreBridge into store.py / elto-world (data-only, no root). When the
// privileged helper (separate PR) is absent, everything here still works
// at user level.
import Quickshell
import QtQuick
import QtQuick.Effects

ShellRoot {
    id: app

    ManagerStyle { id: style }
    StoreBridge { id: storeBridge }

    readonly property var tabs: [
        { id: "discover", t: Lang.t("store.tab.discover", "Discover") },
        { id: "installed", t: Lang.t("store.tab.installed", "Installed") },
        { id: "updates", t: Lang.t("store.tab.updates", "Updates") },
        { id: "downloads", t: Lang.t("store.tab.downloads", "Downloads") },
        { id: "customize", t: Lang.t("store.tab.customize", "Customize") }
    ]
    property string tab: "discover"
    property string category: "worlds"
    property string query: ""

    FloatingWindow {
        id: win
        title: Lang.t("store.title", "ElTo Worlds")
        implicitWidth: 1180; implicitHeight: 760
        minimumSize: Qt.size(980, 620)
        visible: true
        color: style.paper

        Rectangle {
            anchors.fill: parent; radius: style.radius; color: style.paper
            border.width: 1; border.color: style.line; clip: true

            // ---------- header
            Rectangle {
                id: header
                width: parent.width; height: 64; color: style.bar
                Rectangle { y: parent.height - 1; width: parent.width; height: 1; color: style.line }
                Item {
                    id: brand
                    x: 22; anchors.verticalCenter: parent.verticalCenter; width: 130; height: 40
                    Image {
                        id: logoImg; visible: false
                        width: 40; height: 30; anchors.verticalCenter: parent.verticalCenter
                        source: "file://" + Quickshell.shellPath("assets/elto-logo.png")
                        sourceSize.width: 80; sourceSize.height: 60; fillMode: Image.PreserveAspectFit
                    }
                    MultiEffect {
                        anchors.fill: logoImg; source: logoImg
                        colorization: 1.0; colorizationColor: style.accent
                    }
                    Text {
                        x: 56; anchors.verticalCenter: parent.verticalCenter
                        text: Lang.t("store.themes", "Themes"); color: style.ink; font.pixelSize: 18; font.bold: true
                    }
                }
                Rectangle {
                    id: searchPill
                    x: 168; anchors.verticalCenter: parent.verticalCenter
                    width: parent.width - 168 - tabsRow.width - 48; height: 38; radius: 19
                    color: style.tint
                    border.width: searchIn.activeFocus ? 1 : 0; border.color: style.accent
                    MIcon { x: 14; anchors.verticalCenter: parent.verticalCenter; size: 16; name: "search"; tint: style.muted }
                    TextInput {
                        id: searchIn
                        x: 40; width: parent.width - 56; anchors.verticalCenter: parent.verticalCenter
                        color: style.ink; font.pixelSize: 14; clip: true
                        onTextChanged: app.query = text
                        Text {
                            anchors.fill: parent; visible: searchIn.text === ""
                            text: app.tab === "discover" ? "Search themes, rices, wallpapers" : "Search is on the Discover tab"
                            color: style.muted; font.pixelSize: 14; verticalAlignment: Text.AlignVCenter
                        }
                    }
                }
                Row {
                    id: tabsRow
                    anchors { right: parent.right; rightMargin: 24; verticalCenter: parent.verticalCenter }
                    spacing: 6
                    Repeater {
                        model: app.tabs
                        Rectangle {
                            required property var modelData
                            width: ttxt.implicitWidth + 28; height: 34; radius: 17
                            color: app.tab === modelData.id ? style.accent : "transparent"
                            Text {
                                id: ttxt; anchors.centerIn: parent; text: modelData.t
                                color: app.tab === modelData.id ? "#ffffff" : style.ink
                                font.pixelSize: 14; font.bold: app.tab === modelData.id
                            }
                            MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: app.tab = modelData.id }
                        }
                    }
                }
            }

            // ---------- body
            Item {
                y: header.height; width: parent.width; height: parent.height - header.height

                Rectangle {
                    id: side
                    width: 214; height: parent.height; color: style.side
                    visible: true
                    SidebarNav {
                        x: 8; y: 4; width: parent.width - 16; height: parent.height - 8
                        st: style
                        selected: app.tab === "discover" ? app.category : (app.tab === "taskbar" ? "taskbar" : "tab:" + app.tab)
                        onPicked: function (id) {
                            if (id.indexOf("tab:") === 0) { app.tab = id.slice(4) }
                            else if (id === "taskbar") { app.tab = "taskbar" }
                            else { searchIn.text = ""; app.category = id; app.tab = "discover" }
                        }
                    }
                }
                Rectangle {
                    visible: side.visible
                    x: side.width; width: 1; height: parent.height; color: style.line
                }

                Loader {
                    x: side.visible ? side.width + 1 : 0
                    width: parent.width - x; height: parent.height
                    sourceComponent: app.tab === "discover" ? discoverC
                        : app.tab === "installed" ? installedC
                        : app.tab === "updates" ? updatesC
                        : app.tab === "downloads" ? downloadsC
                        : app.tab === "taskbar" ? taskbarC : customizeC
                }
            }
        }
    }

    Component { id: discoverC; DiscoverPage { st: style; bridge: storeBridge; category: app.category; query: app.query } }
    Component { id: installedC; InstalledPage { st: style; bridge: storeBridge } }
    Component { id: updatesC; UpdatesPage { st: style; bridge: storeBridge } }
    Component { id: downloadsC; DownloadsPage { st: style; bridge: storeBridge } }
    Component { id: taskbarC; TaskbarPage { st: style; bridge: storeBridge } }
    Component { id: customizeC; CustomizePage { st: style; bridge: storeBridge } }
}
