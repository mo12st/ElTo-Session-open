//@ pragma AppId elto-control

// ElTo Control: one window, one style, six pages. Deep link: `elto-control <page>`
// (wrapper exports ELTO_CONTROL_PAGE; unknown pages fall back to appearance).
// The themes page embeds the implementer's panel-widgets/ThemesPage.qml whole.
// Pages load lazily: a broken page shows an error card and cannot break the rest.
import Quickshell
import Quickshell.Io
import QtQuick

ShellRoot {
    id: app
    Component.onCompleted: Nav.route(Quickshell.env("ELTO_CONTROL_PAGE") || "home")

    // ---- world bundle import (theme-tool install-bundle -> elto-world install, PR #40)
    property string bundleStatus: ""
    property bool bundleStatusIsError: false
    function installBundle(path) {
        if (!path || bundleRunner.running) return
        bundleStatus = ""
        bundleStatusIsError = false
        bundleRunner.command = ["python3", Quickshell.shellPath("theme-tool.py"), "install-bundle", path]
        bundleRunner.running = true
    }

    FloatingWindow {
        id: win
        title: I18n.t("appTitle")
        implicitWidth: 1180
        implicitHeight: 700
        minimumSize: Qt.size(900, 600)
        color: "transparent"

        Rectangle {
            anchors.fill: parent
            radius: Theme.radiusCard
            color: Theme.surface
            clip: true
            border.width: 1
            border.color: Theme.divider
            LayoutMirroring.enabled: I18n.rtl
            LayoutMirroring.childrenInherit: true

            // ---------- sidebar
            Rectangle {
                id: side
                width: 200
                height: parent.height
                color: Theme.surfaceAlt

                Text {
                    x: 20; y: 20
                    text: I18n.t("appTitle")
                    color: Theme.text
                    font.family: Theme.serif
                    font.pixelSize: 24
                    renderType: Text.NativeRendering
                }

                Rectangle {
                    x: 12; y: 64; width: side.width - 24; height: 36
                    radius: Theme.radiusCard; color: Theme.surface; border.width: query.activeFocus ? 2 : 1; border.color: query.activeFocus ? Theme.focusRing : Theme.borderStrong
                    TextInput {
                        id: query
                        text: Nav.query
                        onTextChanged: if (Nav.query !== text) Nav.query = text
                        anchors { fill: parent; leftMargin: 12; rightMargin: 12 }
                        verticalAlignment: TextInput.AlignVCenter
                        font.family: Theme.sans; font.pixelSize: 13; color: Theme.text; clip: true
                        Text { visible: Nav.query === ""; anchors.verticalCenter: parent.verticalCenter; text: I18n.t("searchSettings"); color: Theme.textMuted; font: query.font }
                        Keys.onEscapePressed: Nav.query = ""
                    }
                }
                Shortcut { sequence: "Ctrl+K"; onActivated: query.forceActiveFocus() }

                Column {
                    x: 12; y: 112; spacing: 1
                    width: side.width - 24
                    Repeater {
                        model: Nav.navItems
                        Rectangle {
                            required property var modelData
                            readonly property bool cur: Nav.current === modelData.id
                            width: parent.width
                            height: 34
                            radius: Theme.radiusCard
                            color: cur ? Theme.selection : "transparent"
                            Row {
                                x: 14
                                anchors.verticalCenter: parent.verticalCenter
                                spacing: 10
                                LIcon { name: Nav.navIcons[modelData.id] || "settings"; size: 18; tint: cur ? Theme.accent : Theme.textMuted; anchors.verticalCenter: parent.verticalCenter }
                                                                Text {
                                    text: modelData.id === "home" ? I18n.t("home") : Nav.catLabel(modelData.id)
                                    color: Theme.text
                                    font.family: Theme.sans
                                    font.pixelSize: 15
                                    anchors.verticalCenter: parent.verticalCenter
                                }
                            }
                            MouseArea {
                                anchors.fill: parent
                                cursorShape: Qt.PointingHandCursor
                                onClicked: Nav.go(modelData.id, "")
                            }
                        }
                    }
                }
            }

            // ---------- header (the themes page draws its own, pixel-identical to Customize)
            Text {
                visible: Nav.sub !== "themes"
                x: side.width + 28; y: 22
                text: Nav.query !== "" ? I18n.t("searchResults") : Nav.title
                color: Theme.text
                font.family: Theme.serif
                font.pixelSize: 24
                renderType: Text.NativeRendering
            }

            // ---------- page content (lazy; error degrades to a card, never breaks the app)
            Loader {
                id: pageLoader
                x: side.width
                y: 84
                width: parent.width - side.width
                height: parent.height - 84
                visible: Nav.query === ""
                source: {
                    if (Nav.sub === "themes") return ""
                    if (Nav.sub !== "") return Nav.sub.charAt(0).toUpperCase() + Nav.sub.slice(1) + "Page.qml"
                    if (Nav.current === "welcome") return "WelcomePage.qml"
                    if (Nav.current === "worlds") return "WorldsPage.qml"
                    return Nav.current === "home" ? "HomePage.qml" : "CategoryPage.qml"
                }
                asynchronous: false
                
            }

            // back to the category when a native page is open inside it
            Text {
                visible: Nav.sub !== "" && Nav.query === ""
                x: parent.width - width - 28; y: 32
                text: "\u2190 " + Nav.catLabel(Nav.current)
                color: Theme.accent; font.family: Theme.sans; font.pixelSize: 13
                MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: Nav.go(Nav.current, "") }
            }

            SearchResults {
                visible: Nav.query !== ""
                x: side.width; y: 84
                width: parent.width - side.width; height: parent.height - 84
                results: Nav.results(Nav.query)
            }

            // Themes page: the implementer's own component (panel-widgets/ThemesPage.qml,
            // VM-proven in Customize), embedded whole. It draws its own header at the same
            // metrics as ours, shifted down by a 56px strip that reserves room for the
            // Import world bundle button: a bottom placement was covered by the dock in the
            // VM test, so the button lives in this top strip where nothing can cover it.
            // Its UI strings are English-only for now; localizing them means editing the
            // implementer's file, tracked as a follow-up.
            ThemesPage {
                visible: Nav.sub === "themes" && Nav.query === ""
                x: side.width
                y: 56
                width: parent.width - side.width
                height: parent.height - 56
            }

            // ---- import a world bundle (.elworld) from the themes page.
            // Runs theme-tool install-bundle, which calls elto-world install: verify + staged
            // unpack, never overwrites, does NOT apply the world. Errors show inline (condition 3).
            Process {
                id: bundleRunner
                stdout: StdioCollector {
                    onStreamFinished: {
                        var o, errs
                        try {
                            o = JSON.parse(text)
                            if (o.ok) {
                                app.bundleStatusIsError = false
                                app.bundleStatus = I18n.t("bundleInstalled") + ": " + (o.label || o.world || o.installed || "")
                            } else {
                                app.bundleStatusIsError = true
                                errs = o.errors || [o.error || "?"]
                                app.bundleStatus = I18n.t("bundleFailed") + ": " + errs.join("; ")
                            }
                        } catch (e) {
                            app.bundleStatusIsError = true
                            app.bundleStatus = I18n.t("bundleFailed") + ": " + text.trim().substring(0, 200)
                        }
                    }
                }
                stderr: StdioCollector {
                    onStreamFinished: {
                        if (text.trim() !== "") {
                            app.bundleStatusIsError = true
                            app.bundleStatus = I18n.t("bundleFailed") + ": " + text.trim().substring(0, 200)
                        }
                    }
                }
            }

            ElButton {
                visible: Nav.sub === "themes" && Nav.query === ""
                x: side.width + 28
                y: 12
                text: I18n.t("importBundle")
                onClicked: bundlePanel.visible = !bundlePanel.visible
            }

            Rectangle {
                id: bundlePanel
                visible: false
                z: 20
                x: side.width + 28
                y: 56
                width: 540
                height: 108
                radius: Theme.radiusCard
                color: Theme.surface
                border.width: 1
                border.color: Theme.divider

                Rectangle {
                    x: 14; y: 12
                    width: parent.width - 28 - 118
                    height: 36
                    radius: Theme.pillR(height)
                    color: Theme.surfaceAlt
                    border.width: 1
                    border.color: Theme.borderStrong
                    clip: true
                    TextInput {
                        id: bundlePath
                        anchors.fill: parent
                        anchors.leftMargin: 14
                        anchors.rightMargin: 14
                        verticalAlignment: TextInput.AlignVCenter
                        font.family: Theme.sans
                        font.pixelSize: 13
                        color: Theme.text
                        clip: true
                        onAccepted: app.installBundle(text)
                        Text {
                            visible: parent.text === ""
                            anchors.verticalCenter: parent.verticalCenter
                            text: I18n.t("bundlePathHint")
                            color: Theme.disabled
                            font.family: Theme.sans
                            font.pixelSize: 13
                        }
                    }
                }
                ElButton {
                    x: parent.width - 14 - 104
                    y: 12
                    width: 104
                    text: bundleRunner.running ? I18n.t("bundleInstalling") : I18n.t("bundleInstall")
                    busy: bundleRunner.running
                    onClicked: app.installBundle(bundlePath.text)
                }
                Text {
                    x: 14; y: 58
                    width: parent.width - 28
                    text: app.bundleStatus
                    visible: app.bundleStatus !== ""
                    color: app.bundleStatusIsError ? Theme.color("rust") : Theme.textMuted
                    font.family: Theme.sans
                    font.pixelSize: 13
                    wrapMode: Text.Wrap
                    maximumLineCount: 3
                    elide: Text.ElideRight
                }
            }

            Rectangle {
                visible: pageLoader.status === Loader.Error
                x: side.width + 28; y: 120
                width: parent.width - side.width - 56
                height: 60
                radius: Theme.radiusCard
                color: Theme.surfaceAlt
                Text {
                    anchors.centerIn: parent
                    text: I18n.t("pageError")
                    color: Theme.textMuted
                    font.family: Theme.sans
                    font.pixelSize: 14
                }
            }
        }
    }
}
