// The dock "Segmented Islands" variant: the approved n1 concept. Three floating pills on the
// bottom edge instead of one island. Left pill: the launcher mark and the system area's
// Settings entry (the clock is drawn in the right pill instead). Center island: pinned apps,
// then the running-window tasks - grouped icon tiles when taskStyle is "icon", text pills
// otherwise, both with the same right-click menu and click-to-focus/minimize as the island.
// Right pill: the clock. Contents and tokens are the island's; only the layout is new.
// Bottom edge only: the n1 concept has no top-edge form.
import Quickshell
import Quickshell.Wayland
import Quickshell.Widgets
import QtQuick

PanelWindow {
    id: win
    required property var dock
    readonly property var dk: Theme.dockT
    property var menu: null   // { x, id, pinned }
    property var tip: null    // { x, text } hover tooltip: app name / window title

    // the variant this file draws; Dock.qml loads it only for this id, the check is the second lock
    readonly property string style: "segments"

    WlrLayershell.layer: WlrLayer.Top
    WlrLayershell.namespace: "elto-dock"
    exclusionMode: ExclusionMode.Ignore
    anchors { left: true; right: true; bottom: true }
    // transparent headroom above the pills so the right-click menu has room to open
    implicitHeight: win.dock.look.height + win.dk.bottomMargin + 8 + 184
    color: "transparent"
    mask: Region { regions: [ Region { item: leftPill }, Region { item: centerPill }, Region { item: rightPill }, Region { item: menuBox } ] }
    visible: win.dock.style === win.style

    readonly property int pillHeight: win.dock.look.height
    readonly property int pillY: win.height - win.dk.bottomMargin - win.pillHeight
    readonly property real pillAlpha: win.dk.glass ? win.dk.opacity : 1

    // the island's stacked paper shadow, one per pill
    component PillShadow: Repeater {
        property Item target
        model: 5
        Rectangle {
            required property int index
            x: target.x - index * 2
            y: target.y + Theme.shadowOffsetY / 3 - index
            width: target.width + index * 4; height: target.height + index * 4
            radius: target.radius + index * 2
            color: Qt.rgba(0, 0, 0, Theme.shadowAlpha / 18 * (win.dk.glass ? 0.6 : 1))
        }
    }
    PillShadow { target: leftPill }
    PillShadow { target: centerPill }
    PillShadow { target: rightPill }

    // click anywhere else on the dock window closes the menu
    MouseArea { anchors.fill: parent; enabled: win.menu !== null; onClicked: win.menu = null }

    // ---- left pill: launcher mark + Settings (and whatever readouts the world's trayStyle asks for)
    Rectangle {
        id: leftPill
        height: win.pillHeight
        width: leftRow.implicitWidth + win.dk.pad * 2
        x: win.dk.bottomMargin + 12
        y: win.pillY
        radius: height / 2
        color: Qt.alpha(Theme.role(win.dk.color), win.pillAlpha)
        Row {
            id: leftRow
            anchors.centerIn: parent
            spacing: win.dk.gap
            // launcher mark: the same four forms the island supports, opened on the app drawer
            Rectangle {
                visible: win.dock.look.launcherMark === "dot"
                width: 8; height: 8; radius: 4
                color: Theme.accent
                anchors.verticalCenter: parent.verticalCenter
            }
            Text {
                visible: win.dock.look.launcherMark === "label"
                text: win.dock.look.launcherLabel
                color: Theme.text
                font.family: Theme.serif; font.pixelSize: 14
                anchors.verticalCenter: parent.verticalCenter
                renderType: Text.NativeRendering
            }
            Rectangle {
                id: launch
                visible: win.dock.look.launcherMark === "button" || win.dock.look.launcherMark === "logo"
                width: launchRow.implicitWidth + 22
                height: 30
                radius: win.dock.look.button === "circle" ? height / 2 : (win.dock.look.button === "rounded" ? 7 : 0)
                color: launchHit.containsMouse ? Theme.selection : "transparent"
                anchors.verticalCenter: parent.verticalCenter
                Row {
                    id: launchRow
                    anchors.centerIn: parent
                    spacing: 6
                    Image {
                        visible: win.dock.look.launcherMark === "logo" && status === Image.Ready
                        source: win.dock.logoSource()
                        sourceSize.width: win.dock.look.launcherLogoSize * 2
                        sourceSize.height: win.dock.look.launcherLogoSize * 2
                        width: win.dock.look.launcherLogoSize; height: win.dock.look.launcherLogoSize
                        fillMode: Image.PreserveAspectFit
                        smooth: true
                        anchors.verticalCenter: parent.verticalCenter
                    }
                    Text {
                        visible: win.dock.look.launcherMark === "button" || (win.dock.look.launcherMark === "logo" && win.dock.look.launcherLabel !== "")
                        text: win.dock.look.launcherLabel
                        color: Theme.text
                        font.family: Theme.sans; font.pixelSize: 13
                        anchors.verticalCenter: parent.verticalCenter
                        renderType: Text.NativeRendering
                    }
                    LIcon { name: "chevron-down"; size: 10; tint: Theme.text; anchors.verticalCenter: parent.verticalCenter }
                }
                MouseArea {
                    id: launchHit
                    anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                    onClicked: if (win.dock.drawer) win.dock.drawer.toggle()
                }
            }
            Rectangle { width: 1; height: win.dk.tile * 0.6; anchors.verticalCenter: parent.verticalCenter; color: Theme.divider }
            // Settings entry (plus readouts if the world's trayStyle asks for them); no clock here
            DockSystemArea { textSize: 13; trayStyle: win.dock.look.trayStyle; clockStyle: "none"; anchors.verticalCenter: parent.verticalCenter }
        }
    }

    // ---- center island: pinned apps + running-window tasks
    Rectangle {
        id: centerPill
        height: win.pillHeight
        width: centerRow.width + win.dk.pad * 2
        x: (parent.width - width) / 2
        y: win.pillY
        radius: height / 2
        color: Qt.alpha(Theme.role(win.dk.color), win.pillAlpha)
        Behavior on width { NumberAnimation { duration: Theme.ms(180); easing.type: Easing.OutCubic } }
        Behavior on x { NumberAnimation { duration: Theme.ms(180); easing.type: Easing.OutCubic } }

        Row {
            id: centerRow
            x: win.dk.pad
            y: (parent.height - height) / 2
            spacing: win.dk.gap

            Repeater {
                model: win.dock.pinnedItems
                Item {
                    id: app
                    required property var modelData
                    readonly property var wins: { var o = win.dock.openApps; return win.dock.windowsForPinned(app.modelData) }
                    readonly property bool running: win.dock.openApps[modelData.id] === true || win.dock.openApps[modelData.entry.startupClass] === true || app.wins.length > 0
                    readonly property bool active: {
                        var a = win.dock.activeApp
                        for (var i = 0; i < app.wins.length; i++) if (app.wins[i].isActive) return true
                        return false
                    }
                    width: win.dk.tile; height: win.dk.tile
                    Rectangle {
                        anchors.fill: parent
                        radius: win.dock.look.button === "circle" ? width / 2 : (win.dock.look.button === "rounded" ? 10 : 0)
                        color: Theme.selection
                        opacity: (app.active || (win.dock.look.activeIndicator === "pill" && app.running)) ? 1 : (am.containsMouse ? 0.6 : 0)
                        Behavior on opacity { NumberAnimation { duration: Theme.ms(140) } }
                    }
                    Rectangle {
                        visible: win.dock.look.activeIndicator === "dot" && app.running
                        width: 4; height: 4; radius: 2; color: Theme.accent
                        anchors.horizontalCenter: parent.horizontalCenter
                        y: parent.height - 7
                    }
                    Rectangle {
                        visible: win.dock.look.activeIndicator === "bar" && app.running
                        width: app.active ? 18 : 14; height: 3; radius: 1.5; color: Theme.accent
                        anchors.horizontalCenter: parent.horizontalCenter
                        y: parent.height - 7
                        Behavior on width { NumberAnimation { duration: Theme.ms(140); easing.type: Easing.OutCubic } }
                    }
                    LIcon { visible: app.modelData.glyph !== ""; anchors.centerIn: parent; name: app.modelData.glyph; size: win.dk.icon; tint: Theme.text; dir: win.dock.glyphDir; tintArt: win.dock.glyphTint
                        scale: am.pressed ? 0.92 : (am.containsMouse && Theme.motion ? 1.08 : 1)
                        Behavior on scale { NumberAnimation { duration: Theme.ms(120); easing.type: Easing.OutCubic } } }
                    IconImage { visible: app.modelData.glyph === ""; anchors.centerIn: parent; implicitSize: win.dk.icon
                        source: Quickshell.iconPath(app.modelData.entry.icon, "application-x-executable") }
                    MouseArea {
                        id: am; anchors.fill: parent; hoverEnabled: true; acceptedButtons: Qt.LeftButton | Qt.RightButton
                        cursorShape: Qt.PointingHandCursor
                        onEntered: win.tip = { x: app.mapToItem(null, app.width / 2, 0).x, text: String(app.modelData.entry.name) }
                        onExited: if (win.tip !== null && win.tip.text === String(app.modelData.entry.name)) win.tip = null
                        onClicked: m => {
                            if (m.button === Qt.RightButton) win.menu = { x: app.mapToItem(null, app.width / 2, 0).x, id: app.modelData.id, pinned: true }
                            else { win.menu = null; win.dock.activateOrLaunch(app.modelData) }
                        }
                    }
                }
            }

            Rectangle { visible: win.dock.wl !== null && win.dock.wl.model.count > 0 && win.dock.pinnedItems.length > 0; width: 1; height: win.dk.tile * 0.7; anchors.verticalCenter: parent.verticalCenter; color: Theme.divider }

            Repeater {
                model: win.dock.look.taskStyle === "icon" ? null : (win.dock.wl ? win.dock.wl.model : null)
                Rectangle {
                    id: wp
                    required property string uuid
                    required property string title
                    required property string appid
                    required property bool isActive
                    readonly property bool flatTask: win.dock.look.taskStyle !== "pill"
                    readonly property string appIcon: win.dock.iconFor(wp.appid, wp.title)
                    width: flatTask ? Math.min(win.dk.pillWidth, taskRow.implicitWidth + 22) : win.dk.pillWidth
                    height: win.dk.pillHeight
                    radius: win.dock.look.button === "circle" ? height / 2 : (win.dock.look.button === "rounded" ? 8 : 0)
                    anchors.verticalCenter: parent.verticalCenter
                    color: (win.dock.look.taskStyle === "pill" && isActive) ? Theme.selection : (pm.containsMouse ? Theme.surfaceAlt : "transparent")
                    Behavior on color { ColorAnimation { duration: Theme.ms(150) } }
                    opacity: 0
                    Component.onCompleted: opacity = 1
                    Behavior on opacity { NumberAnimation { duration: Theme.ms(180) } }
                    Row {
                        id: taskRow
                        anchors.centerIn: parent; spacing: 8
                        LIcon { visible: wp.appIcon === "" && win.dock.look.taskStyle !== "label"; name: "panel-top"; size: 16; tint: Theme.textMuted; anchors.verticalCenter: parent.verticalCenter }
                        IconImage { visible: wp.appIcon !== "" && win.dock.look.taskStyle !== "label"; implicitSize: 16; anchors.verticalCenter: parent.verticalCenter; source: wp.appIcon }
                        Text {
                            anchors.verticalCenter: parent.verticalCenter
                            width: Math.min(implicitWidth, win.dk.pillWidth - 46); elide: Text.ElideRight
                            text: wp.title !== "" ? wp.title : wp.appid
                            color: Theme.text
                            font.family: win.dock.look.taskStyle === "pill" ? Theme.serif : Theme.sans
                            font.italic: win.dock.look.taskStyle === "pill"
                            font.pixelSize: 14
                            renderType: Text.NativeRendering
                        }
                    }
                    MouseArea {
                        id: pm; anchors.fill: parent; hoverEnabled: true; acceptedButtons: Qt.LeftButton | Qt.RightButton
                        onClicked: m => {
                            if (m.button === Qt.RightButton) {
                                var e = win.dock.entryFor(wp.appid)
                                if (e) win.menu = { x: wp.mapToItem(null, wp.width / 2, 0).x, id: e.id, pinned: win.dock.isPinned(e.id) }
                            } else { win.menu = null; win.dock.focusOrMinimize(wp.uuid, wp.isActive) }
                        }
                    }
                }
            }

            // icon task style: one grouped icon tile per running app; pinned apps stay on their slot
            Repeater {
                model: win.dock.look.taskStyle === "icon" ? win.dock.windowGroups : null
                delegate: DockTaskIcon {
                    required property var modelData
                    dock: win.dock; hostWindow: win; group: modelData
                    anchors.verticalCenter: parent.verticalCenter
                }
            }
        }
    }

    // ---- right pill: the clock alone
    Rectangle {
        id: rightPill
        visible: win.dock.look.clockStyle !== "none"
        height: win.pillHeight
        width: rightRow.implicitWidth + win.dk.pad * 2 + 6
        anchors.right: parent.right
        anchors.rightMargin: win.dk.bottomMargin + 12
        y: win.pillY
        radius: height / 2
        color: Qt.alpha(Theme.role(win.dk.color), win.pillAlpha)
        Row {
            id: rightRow
            anchors.centerIn: parent
            Clock { textColor: Theme.text; pixelSize: 13; format: "HH:mm" }
        }
    }

    // hover tooltip: app name on pinned slots, window title on task icons. Display only, so it
    // stays out of the input mask and clicks fall through it.
    Rectangle {
        id: tipBox
        visible: win.tip !== null
        width: tipText.width + 18; height: 28; radius: 14
        x: win.tip ? Math.max(4, Math.min(win.width - width - 4, win.tip.x - width / 2)) : 0
        y: win.pillY - height - 8
        color: Theme.surface; border.width: 1; border.color: Theme.divider
        Text {
            id: tipText
            anchors.centerIn: parent
            width: Math.min(implicitWidth, 320); elide: Text.ElideRight
            text: win.tip ? win.tip.text : ""
            color: Theme.text; font.family: Theme.sans; font.pixelSize: 12
            horizontalAlignment: Text.AlignHCenter
            renderType: Text.NativeRendering
        }
    }

    // right-click menu: the shared dock menu (Open / app actions / Pin-Unpin)
    DockMenu {
        id: menuBox
        dock: win.dock
        menu: win.menu
        windowWidth: win.width
        anchorY: win.pillY
        anchorHeight: win.pillHeight
        edge: "bottom"
        onCloseRequested: win.menu = null
    }
}
