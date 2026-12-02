// CONCEPT / SPIKE notification popups, UNVERIFIED until a VM run.
// Uses Quickshell's own notification server (org.freedesktop.Notifications). Palette and motion tokens from ElToPalette.
// Only one notification daemon can own the bus name: stop any other daemon (for example plasmashell's) before testing.
import Quickshell
import Quickshell.Wayland
import Quickshell.Io
import Quickshell.Services.Notifications
import Quickshell.Widgets
import QtQuick

PanelWindow {
    id: win

    property int popupSeconds: 6

    anchors {
        top: true
        right: true
    }
    margins {
        top: Theme.qpOn ? Theme.panelHeight + 8 : 12
        right: Theme.qpOn ? 8 : 12
    }
    implicitWidth: 360
    implicitHeight: 480
    color: "transparent"
    exclusiveZone: 0
    // Always mapped: a visible binding on the list count never showed the window under KWin (VM run 45841600027).
    // The mask keeps input only on the cards, so the empty window does not block clicks.
    visible: true
    WlrLayershell.layer: WlrLayer.Overlay
    mask: Region {
        item: stack
    }

    property alias server: server
    property alias history: hist
    property bool quickOpen: false
    ListModel { id: hist }
    // The history survives a panel restart: it is kept in ~/.local/state/elto/notif-history.json (last 50, text only).
    property bool histLoaded: false
    function saveHistory() {
        if (!histLoaded) return
        var a = []
        for (var i = 0; i < hist.count; i++) { var h = hist.get(i); a.push({ summary: h.summary, body: h.body, appIcon: h.appIcon, appName: h.appName, critical: h.critical, ts: h.ts }) }
        histFile.setText(JSON.stringify(a))
    }
    FileView {
        id: histFile
        path: Quickshell.env("HOME") + "/.local/state/elto/notif-history.json"
        onLoaded: {
            try { var a = JSON.parse(text()); for (var i = 0; i < a.length && i < 50; i++) hist.append(a[i]) } catch (e) {}
            win.histLoaded = true
        }
        onLoadFailed: win.histLoaded = true
    }

    NotificationServer {
        id: server
        bodySupported: true
        actionsSupported: true
        imageSupported: false
        keepOnReload: false
        onNotification: n => {
            n.tracked = true;
            console.log("ELTONOTIF desktopEntry=[" + n.desktopEntry + "] image=[" + n.image + "] appIcon=[" + n.appIcon + "] appName=[" + n.appName + "] path=[" + (n.appIcon ? Quickshell.iconPath(n.appIcon, true) : "") + "] raw=[" + (n.appIcon ? Quickshell.iconPath(n.appIcon) : "") + "]");
            hist.insert(0, { summary: n.summary, body: n.body, appIcon: n.appIcon || n.desktopEntry || "", appName: n.appName || "", critical: n.urgency === NotificationUrgency.Critical, ts: Date.now() });
            if (hist.count > 50) hist.remove(50, hist.count - 50);
            win.saveHistory();
            Sound.play("notification");
        }
    }

    ListView {
        id: stack
        // Do Not Disturb (DrawerState.dnd): the popups are not drawn, the notifications stay tracked.
        // Critical notifications still show in Do Not Disturb (cards of other urgency collapse to zero height)
        visible: !(Theme.qpOn && win.quickOpen)
        anchors {
            left: parent.left
            right: parent.right
            top: parent.top
        }
        height: Math.min(parent.height, contentHeight)
        interactive: false
        spacing: 8
        model: server.trackedNotifications

        delegate: Rectangle {
            id: card
            required property var modelData

            readonly property bool shown: !DrawerState.dnd || modelData.urgency === NotificationUrgency.Critical
            visible: shown
            width: ListView.view.width
            implicitHeight: col.implicitHeight + 24
            height: shown ? implicitHeight : 0
            radius: Theme.qpOn ? Theme.qpRadii.r8 : 14
            color: Theme.qpOn ? Theme.qpSurface : ElToPalette.cream
            border.width: 1
            border.color: modelData.urgency === NotificationUrgency.Critical ? (Theme.qpOn ? Theme.qpDanger : ElToPalette.rust) : (Theme.qpOn ? Theme.qpBorder : ElToPalette.inactiveBg)

            // sending app's icon from the notification's appIcon (icon theme lookup); Lucide bell when it has none or the theme lacks it
            readonly property string appIconSrc: (card.modelData.appIcon && card.modelData.appIcon !== "") ? Quickshell.iconPath(card.modelData.appIcon, true) : ""
            Item {
                id: iconBox
                x: 12; y: 12; width: 24; height: 24
                visible: Theme.qpOn
                IconImage { anchors.centerIn: parent; implicitSize: 20; visible: card.appIconSrc !== ""; source: card.appIconSrc }
                LIcon { anchors.centerIn: parent; visible: card.appIconSrc === ""; name: "bell"; size: 16; tint: card.modelData.urgency === NotificationUrgency.Critical ? Theme.qpDanger : Theme.qpTextSecondary }
            }
            Column {
                id: col
                anchors {
                    left: parent.left
                    right: parent.right
                    top: parent.top
                    margins: 12
                    leftMargin: Theme.qpOn ? 44 : 12
                }
                spacing: 4

                Text {
                    width: parent.width
                    text: card.modelData.summary
                    elide: Text.ElideRight
                    font.family: Theme.qpOn ? Theme.sans : ""
                    font.pixelSize: Theme.qpOn ? 13 : 15
                    font.bold: !Theme.qpOn
                    font.weight: Theme.qpOn ? Font.DemiBold : Font.Normal
                    color: Theme.qpOn ? Theme.qpText : ElToPalette.text
                }
                Text {
                    width: parent.width
                    visible: text !== ""
                    text: card.modelData.body
                    wrapMode: Text.Wrap
                    maximumLineCount: 4
                    elide: Text.ElideRight
                    font.family: Theme.qpOn ? Theme.sans : ""
                    font.pixelSize: Theme.qpOn ? 12 : 14
                    color: Theme.qpOn ? Theme.qpTextSecondary : ElToPalette.midGreen
                }
            }

            MouseArea {
                anchors.fill: parent
                onClicked: card.modelData.dismiss()
            }

            Timer {
                running: card.modelData.urgency !== NotificationUrgency.Critical
                interval: card.modelData.expireTimeout > 0 ? card.modelData.expireTimeout * 1000 : win.popupSeconds * 1000
                onTriggered: card.modelData.expire()
            }
        }

        add: Transition {
            ParallelAnimation {
                NumberAnimation {
                    property: "opacity"
                    from: 0
                    to: 1
                    duration: ElToPalette.popupMs
                    easing.type: ElToPalette.easing
                }
                NumberAnimation {
                    property: "x"
                    from: ElToPalette.popupSlidePx * 2
                    duration: ElToPalette.popupMs
                    easing.type: ElToPalette.easing
                }
            }
        }
        remove: Transition {
            NumberAnimation {
                property: "opacity"
                to: 0
                duration: ElToPalette.disappearMs
                easing.type: ElToPalette.easing
            }
        }
        displaced: Transition {
            NumberAnimation {
                properties: "y"
                duration: ElToPalette.popupMs
                easing.type: ElToPalette.easing
            }
        }
    }
}
