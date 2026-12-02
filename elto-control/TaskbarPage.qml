// Taskbar and notch: the options the shell really reads today (options.dock,
// options.notchMode, options.notchAutoHideMs, options.notchRespectFullscreen).
// Every change is written to the user overlay through elto-world setoption and
// the shell picks it up live. Styles that are only concepts are shown as "soon".
import QtQuick

Flickable {
    id: page
    property var st: ManagerStyle {}
    property StoreBridge bridge: null

    property var opts: ({})
    property string notice: ""
    contentWidth: width; contentHeight: col.height + 40
    clip: true; boundsBehavior: Flickable.StopAtBounds

    readonly property var styles: [
        { id: "island", t: "Island", d: "Floating pill, centred" },
        { id: "bar", t: "Bar", d: "Full-width strip" },
        { id: "paper-ribbon", t: "Paper Ribbon", d: "Ribbon along the top" },
        { id: "floating-islands", t: "Floating Islands", d: "Separate islands" },
        { id: "bottom-dock", t: "Bottom Dock-Bar", d: "Dock bar at the bottom" },
        { id: "side-rail", t: "Side Rail", d: "Rail at the screen side" },
        { id: "ridge-shelf", t: "Ridge shelf", d: "soon", soon: true },
        { id: "hidden-thread", t: "Hidden thread", d: "soon", soon: true }
    ]
    readonly property bool taskbarOn: (opts.taskbarMode || "show") !== "hidden"
    readonly property bool notchOn: (opts.notchMode || "show") !== "hidden"
    readonly property string curStyle: (opts.dock || "island")
    readonly property string curMode: (opts.notchMode || "show")
    readonly property int curDelay: (typeof opts.notchAutoHideMs === "number" ? opts.notchAutoHideMs : 400)
    readonly property bool curFs: opts.notchRespectFullscreen === true
    // taskbar backend: ElTo dock unless the overlay says "waybar" (same rule as taskbar/elto-taskbar-backend)
    readonly property bool waybarOn: opts.taskbarBackend === "waybar"
    readonly property string curPos: (typeof opts.waybarPosition === "string" ? opts.waybarPosition : "")
    readonly property bool wbFs: opts.waybarHideOnFullscreen !== false
    readonly property bool wbButtons: opts.waybarWindowButtons !== false

    function reload() {
        if (!bridge) return
        bridge.status(function (o) { if (o.ok) page.opts = o.options || {} })
    }
    function set(key, value) {
        bridge.setOption(key, value, function (o) {
            page.notice = o.ok ? "Saved. The shell applies it live." : (o.error || "could not save")
        })
    }
    Component.onCompleted: reload()
    Connections { target: page.bridge; function onStatusChanged() { page.reload() } }

    component Chip: Rectangle {
        id: chip
        property string label: ""
        property string sub: ""
        property bool on: false
        property bool soon: false
        signal clicked()
        width: Math.max(150, lt.implicitWidth + 28); height: 52; radius: 12
        color: on ? page.st.accent : (soon ? "transparent" : page.st.cream)
        border.width: 1; border.color: on ? page.st.accent : page.st.line
        Column {
            anchors.centerIn: parent; spacing: 2
            Text { id: lt; anchors.horizontalCenter: parent.horizontalCenter; text: chip.label
                color: chip.on ? page.st.cream : (chip.soon ? page.st.muted : page.st.ink); font.pixelSize: 13; font.bold: true }
            Text { anchors.horizontalCenter: parent.horizontalCenter; text: chip.sub
                color: chip.on ? page.st.paper2 : page.st.muted; font.pixelSize: 10 }
        }
        MouseArea { anchors.fill: parent; enabled: !chip.soon; cursorShape: Qt.PointingHandCursor; onClicked: chip.clicked() }
    }

    component Switch: Rectangle {
        id: sw
        property bool on: false
        signal toggled()
        width: 46; height: 26; radius: 13
        color: on ? page.st.accent : page.st.line
        Rectangle { width: 20; height: 20; radius: 10; y: 3; x: sw.on ? 23 : 3; color: page.st.cream
            Behavior on x { NumberAnimation { duration: 120 } } }
        MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: sw.toggled() }
    }

    Column {
        id: col
        x: 24; y: 20; width: page.width - 48; spacing: 14
        Text { text: Lang.t("nav.taskbar", "Taskbar and notch"); color: page.st.ink; font.pixelSize: 20; font.bold: true }
        Text { text: "TASKBAR BACKEND"; color: page.st.muted; font.pixelSize: 10; font.bold: true; font.letterSpacing: 1.2 }
        Flow {
            width: parent.width; spacing: 10
            Chip { label: "Waybar"; sub: "bar with window buttons"; on: page.waybarOn; onClicked: page.set("taskbarBackend", "waybar") }
            Chip { label: "ElTo dock"; sub: "the Quickshell dock styles (default)"; on: !page.waybarOn; onClicked: page.set("taskbarBackend", "elto") }
        }
        Text { visible: page.waybarOn; text: "WAYBAR POSITION"; color: page.st.muted; font.pixelSize: 10; font.bold: true; font.letterSpacing: 1.2 }
        Flow {
            visible: page.waybarOn
            width: parent.width; spacing: 10
            Repeater {
                model: [ { id: "top", t: "Top" }, { id: "bottom", t: "Bottom" }, { id: "left", t: "Left" }, { id: "right", t: "Right" } ]
                Chip {
                    required property var modelData
                    label: modelData.t; on: page.curPos === modelData.id
                    onClicked: page.set("waybarPosition", modelData.id)
                }
            }
        }
        Text { visible: page.waybarOn && page.curPos === ""; text: "Position not set: bottom while the notch is shown, otherwise top."; color: page.st.muted; font.pixelSize: 11 }
        Rectangle {
            visible: page.waybarOn
            width: parent.width; height: 96; radius: 12; color: page.st.cream; border.width: 1; border.color: page.st.line
            Column {
                x: 16; y: 12; spacing: 12
                Row {
                    spacing: 14
                    Switch { on: page.wbFs; onToggled: page.set("waybarHideOnFullscreen", !page.wbFs) }
                    Column { Text { text: "Hide the bar on fullscreen windows"; color: page.st.ink; font.pixelSize: 13; font.bold: true }
                             Text { text: page.wbFs ? "on" : "off"; color: page.st.muted; font.pixelSize: 11 } }
                }
                Row {
                    spacing: 14
                    Switch { on: page.wbButtons; onToggled: page.set("waybarWindowButtons", !page.wbButtons) }
                    Column { Text { text: "Window buttons"; color: page.st.ink; font.pixelSize: 13; font.bold: true }
                             Text { text: page.wbButtons ? "shown" : "hidden"; color: page.st.muted; font.pixelSize: 11 } }
                }
            }
        }
        Text { visible: page.waybarOn; text: "The dock settings below are not in use while Waybar is the taskbar."; color: page.st.gold; font.pixelSize: 12 }
        Text { text: "VISIBILITY"; color: page.st.muted; font.pixelSize: 10; font.bold: true; font.letterSpacing: 1.2 }
        Rectangle {
            width: parent.width; height: 96; radius: 12; color: page.st.cream; border.width: 1; border.color: page.st.line
            Column {
                x: 16; y: 12; spacing: 12
                Row {
                    spacing: 14
                    opacity: page.waybarOn ? 0.45 : 1
                    Switch { on: page.taskbarOn; onToggled: page.set("taskbarMode", page.taskbarOn ? "hidden" : "show") }
                    Column { Text { text: "Taskbar"; color: page.st.ink; font.pixelSize: 13; font.bold: true }
                             Text { text: page.waybarOn ? "dock: not in use while Waybar is the taskbar" : (page.taskbarOn ? "shown (the style below is kept while hidden)" : "hidden"); color: page.st.muted; font.pixelSize: 11 } }
                }
                Row {
                    spacing: 14
                    Switch { on: page.notchOn; onToggled: page.set("notchMode", page.notchOn ? "hidden" : "show") }
                    Column { Text { text: "Notch"; color: page.st.ink; font.pixelSize: 13; font.bold: true }
                             Text { text: page.notchOn ? "shown" : "hidden"; color: page.st.muted; font.pixelSize: 11 } }
                }
            }
        }
        Text { text: page.waybarOn ? "TASKBAR STYLE (dock, not in use with Waybar)" : "TASKBAR STYLE"; color: page.st.muted; font.pixelSize: 10; font.bold: true; font.letterSpacing: 1.2 }
        Flow {
            opacity: page.waybarOn ? 0.45 : 1
            width: parent.width; spacing: 10
            Repeater {
                model: page.styles
                Chip {
                    required property var modelData
                    label: modelData.t; sub: modelData.d; soon: modelData.soon === true
                    on: page.curStyle === modelData.id
                    onClicked: page.set("dock", modelData.id)
                }
            }
        }
        Text { text: "NOTCH MODE"; color: page.st.muted; font.pixelSize: 10; font.bold: true; font.letterSpacing: 1.2 }
        Flow {
            width: parent.width; spacing: 10
            Repeater {
                model: [ { id: "show", t: "Always shown" }, { id: "hidden", t: "Hidden" }, { id: "auto-hide", t: "Auto-hide" } ]
                Chip {
                    required property var modelData
                    label: modelData.t; on: page.curMode === modelData.id
                    onClicked: page.set("notchMode", modelData.id)
                }
            }
        }
        Text { visible: page.curMode === "auto-hide"; text: "AUTO-HIDE DELAY"; color: page.st.muted; font.pixelSize: 10; font.bold: true; font.letterSpacing: 1.2 }
        Flow {
            visible: page.curMode === "auto-hide"
            width: parent.width; spacing: 10
            Repeater {
                model: [200, 400, 800, 1500]
                Chip {
                    required property var modelData
                    label: modelData + " ms"; on: page.curDelay === modelData
                    onClicked: page.set("notchAutoHideMs", modelData)
                }
            }
        }
        Chip {
            label: page.curFs ? "Respect fullscreen: on" : "Respect fullscreen: off"
            sub: "keeps the notch out of fullscreen windows"; width: 300; on: page.curFs
            onClicked: page.set("notchRespectFullscreen", !page.curFs)
        }
        Text { text: "Notch content (clock only), tint, and per-monitor placement: soon"; color: page.st.muted; font.pixelSize: 12 }
        Text { visible: page.notice !== ""; text: page.notice; color: page.st.gold; font.pixelSize: 12 }
    }
}
