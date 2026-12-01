import QtQuick
import QtQuick.Controls as QQC2

// ElTo lock screen, Quiet Precision identity (themes/quiet-precision/tokens.json v0.9).
// CONCEPT code, L0: written, not run (no Qt/qmllint where it was written). Flat: no gradients, no shadows, no blur,
// 1px borders, radii 8, IBM Plex Sans, Lucide icons, one accent. Auth logic, media row and power row are unchanged
// from the old file (same authenticator calls, same Exec.qml runner), only the look changed.
// ONE-LINE SWITCH: mode "light" (default) or "dark".
Item {
    id: root
    property bool locked: false
    property bool capsLockOn: false
    signal unlockRequested()

    property string mode: "light"
    readonly property bool dk: mode === "dark"

    // ---- exact QP tokens (tokens.json) ----
    readonly property color cBg:      dk ? "#171B19" : "#F3F4F2"
    readonly property color cSurface: dk ? "#202623" : "#FFFFFF"
    readonly property color cSurf2:   dk ? "#29312C" : "#E9ECE9"
    readonly property color cHover:   dk ? "#333D36" : "#E1E6E2"
    readonly property color cText:    dk ? "#E9EEE9" : "#202522"
    readonly property color cText2:   dk ? "#A5B0A8" : "#68716B"
    readonly property color cBorder:  dk ? "#39443D" : "#D9DEDA"
    readonly property color cBorderS: dk ? "#6E7E75" : "#8E968E"
    readonly property color cAccent:  dk ? "#83B7D3" : "#356B8C"
    readonly property color cFocus:   dk ? "#83B7D3" : "#397EA8"
    readonly property color cDanger:  dk ? "#D98080" : "#B74747"
    readonly property string sans: "IBM Plex Sans"
    readonly property string iconTag: dk ? "dark" : "light"
    readonly property int r8: 8
    readonly property int edge: 40   // screen margin for the corner groups (spacing scale 8/16/24/32/48; 40 = 5 x 8)

    Rectangle { anchors.fill: parent; color: root.cBg }

    // ---- clock + date ----
    property string timeText: ""
    property string dateText: ""
    function tick() {
        var d = new Date()
        timeText = Qt.formatTime(d, "hh:mm")
        dateText = Qt.formatDate(d, "dddd, d MMMM")
    }
    Timer { interval: 1000; running: true; repeat: true; triggeredOnStart: true; onTriggered: root.tick() }

    Column {
        id: center
        anchors.horizontalCenter: parent.horizontalCenter
        y: Math.round(root.height * 0.30)
        spacing: 8
        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            text: root.timeText; color: root.cText
            font.family: root.sans; font.weight: Font.Light; font.pixelSize: 64   // tokens type.lockClock
            renderType: Text.NativeRendering
        }
        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            text: root.dateText; color: root.cText2
            font.family: root.sans; font.pixelSize: 16                            // tokens type.sectionTitle
            renderType: Text.NativeRendering
        }
        Item { width: 1; height: 24 }
        // password field: 1px border, focus ring in the focus color
        Rectangle {
            id: field
            anchors.horizontalCenter: parent.horizontalCenter
            width: 320; height: 44; radius: root.r8
            color: root.cSurface
            border.color: pw.activeFocus ? root.cFocus : root.cBorder
            border.width: pw.activeFocus ? 2 : 1
            Behavior on border.color { ColorAnimation { duration: 90 } }
            Image {
                id: lockIcon
                source: Qt.resolvedUrl("assets/icons/lock-" + root.iconTag + ".svg")
                width: 20; height: 20; sourceSize.width: 40; sourceSize.height: 40
                x: 12; anchors.verticalCenter: parent.verticalCenter; opacity: 0.7
            }
            TextInput {
                id: pw
                anchors { left: lockIcon.right; leftMargin: 8; right: parent.right; rightMargin: 12; verticalCenter: parent.verticalCenter }
                echoMode: TextInput.Password; passwordCharacter: "\u2022"
                color: root.cText; font.pixelSize: 14; font.family: root.sans
                selectionColor: root.cAccent; selectedTextColor: root.dk ? "#171B19" : "#FFFFFF"
                clip: true; focus: true
                Keys.onReturnPressed: root.submit()
                Keys.onEnterPressed: root.submit()
            }
            Text {
                anchors { left: pw.left; verticalCenter: parent.verticalCenter }
                visible: pw.text.length === 0
                text: "Password"; color: root.cText2
                font.pixelSize: 14; font.family: root.sans
            }
        }
        Text {
            id: note
            anchors.horizontalCenter: parent.horizontalCenter
            property string msg: ""
            text: root.capsLockOn && note.msg === "" ? "Caps Lock is on" : note.msg
            color: note.msg !== "" ? root.cDanger : root.cText2
            font.pixelSize: 13; font.family: root.sans                             // tokens type.ui
        }
    }
    function submit() { console.log("ELTOLOCK enter len=" + pw.text.length); authenticator.respond(pw.text) }
    Connections {
        target: authenticator
        function onFailed(kind) { if (kind !== 0) return; note.msg = "Unlocking failed"; pw.text = ""; console.log("ELTOLOCK failed"); authenticator.startAuthenticating() }
        function onSucceeded() { console.log("ELTOLOCK succeeded"); authenticator.stopAuthenticating(); Qt.quit() }
    }
    Timer { interval: 1000; running: !authenticator.unlocked; repeat: true; onTriggered: authenticator.startAuthenticating() }

    // ---- command runner (media + power), unchanged ----
    Loader {
        id: exec
        source: "Exec.qml"
        onStatusChanged: console.log("ELTOLOCK exec status " + status)
    }
    function sh(cmd, cb) {
        if (exec.status !== Loader.Ready) { console.log("ELTOLOCK exec unavailable for: " + cmd); return }
        console.log("ELTOLOCK run: " + cmd)
        exec.item.run(cmd, cb)
    }

    // ---- now playing (playerctl talks MPRIS), unchanged logic ----
    property string npStatus: ""
    property string npTitle: ""
    property string npArtist: ""
    property bool hasPlayer: npStatus !== ""
    Timer {
        interval: 2000; running: exec.status === Loader.Ready; repeat: true; triggeredOnStart: true
        onTriggered: root.sh("playerctl metadata --format '{{status}}|{{title}}|{{artist}}' 2>/dev/null; true", function (out) {
            var p = out.split("|")
            if (p.length >= 3) { root.npStatus = p[0]; root.npTitle = p[1]; root.npArtist = p.slice(2).join("|") }
            else { root.npStatus = ""; root.npTitle = ""; root.npArtist = "" }
        })
    }
    Rectangle {
        id: media
        x: root.edge; y: root.height - height - root.edge
        width: 340; height: 72; radius: root.r8
        color: root.cSurface; border.color: root.cBorder; border.width: 1
        Rectangle {
            id: art
            x: 12; anchors.verticalCenter: parent.verticalCenter
            width: 48; height: 48; radius: 6; color: root.cSurf2
            Image { anchors.centerIn: parent; width: 24; height: 24; sourceSize.width: 48; sourceSize.height: 48; source: Qt.resolvedUrl("assets/icons/music-" + root.iconTag + ".svg"); opacity: 0.8 }
        }
        Column {
            x: 72; y: 10; width: parent.width - 84; spacing: 2
            Text {
                width: parent.width; elide: Text.ElideRight
                text: root.hasPlayer ? root.npTitle : "Nothing playing"
                color: root.cText; font.pixelSize: 14; font.family: root.sans; font.weight: Font.Medium
            }
            Text {
                width: parent.width; elide: Text.ElideRight
                text: root.hasPlayer ? root.npArtist : "No media player is running"
                color: root.cText2; font.pixelSize: 12; font.family: root.sans
            }
        }
        Row {
            x: 72; y: parent.height - 30; spacing: 8
            opacity: root.hasPlayer ? 1 : 0.4
            Repeater {
                model: ["prev", "play", "next"]
                Rectangle {
                    width: 24; height: 24; radius: 6
                    color: ma.containsMouse && root.hasPlayer ? root.cHover : "transparent"
                    Behavior on color { ColorAnimation { duration: 90 } }
                    Image {
                        anchors.centerIn: parent; width: 16; height: 16; sourceSize.width: 32; sourceSize.height: 32
                        property string nm: modelData === "play" ? (root.npStatus === "Playing" ? "pause" : "play") : (modelData === "next" ? "skip-forward" : "skip-back")
                        source: Qt.resolvedUrl("assets/icons/" + nm + "-" + root.iconTag + ".svg")
                    }
                    MouseArea {
                        id: ma; anchors.fill: parent; hoverEnabled: true
                        onClicked: if (root.hasPlayer) root.sh("playerctl " + (modelData === "play" ? "play-pause" : modelData === "next" ? "next" : "previous") + "; true")
                    }
                }
            }
        }
    }

    // ---- power buttons ----
    Row {
        anchors { right: parent.right; rightMargin: root.edge; bottom: parent.bottom; bottomMargin: root.edge }
        spacing: 16
        Repeater {
            model: [
                { id: "sleep", label: "Sleep", icon: "moon", cmd: "systemctl suspend" },
                { id: "restart", label: "Restart", icon: "restart", cmd: "systemctl reboot" },
                { id: "off", label: "Shut down", icon: "power", cmd: "systemctl poweroff" }
            ]
            Column {
                spacing: 8
                Rectangle {
                    id: pb
                    anchors.horizontalCenter: parent.horizontalCenter
                    width: 40; height: 40; radius: root.r8
                    color: pma.pressed ? root.cSurf2 : (pma.containsMouse ? root.cHover : root.cSurface)
                    border.color: root.cBorder; border.width: 1
                    Behavior on color { ColorAnimation { duration: 90 } }
                    Image {
                        anchors.centerIn: parent; width: 20; height: 20; sourceSize.width: 40; sourceSize.height: 40
                        source: Qt.resolvedUrl("assets/icons/" + modelData.icon + "-" + root.iconTag + ".svg")
                    }
                    MouseArea {
                        id: pma; anchors.fill: parent; hoverEnabled: true
                        onClicked: root.sh(modelData.cmd + "; true")
                    }
                }
                Text {
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: modelData.label; color: root.cText2
                    font.pixelSize: 12; font.family: root.sans
                }
            }
        }
    }

    Component.onCompleted: { authenticator.startAuthenticating(); pw.forceActiveFocus(); console.log("ELTOLOCK greeter qml loaded") }
}
