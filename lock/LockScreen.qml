import QtQuick
import QtQuick.Controls as QQC2
import "hijri.js" as Hijri

// ElTo lock screen, Quiet Precision identity (themes/quiet-precision/tokens.json v0.9).
// CONCEPT code, L0: written, not run (no Qt/qmllint where it was written). Flat: no gradients, no shadows, no blur,
// 1px borders, radii 8, IBM Plex Sans, Lucide icons, one accent. Auth logic, media row and power row are unchanged
// from the old file (same authenticator calls, same Exec.qml runner), only the look changed.
// VARIANT B (detailed lock surface, chosen over the restrained one): hairline frame, snail mark + wordmark, hairline dividers, Hijri line,
// 48x2 accent rule, labelled power buttons, read-once status row, flat SVG wallpaper. No notification count, no next-event line.
// ONE-LINE SWITCHES: mode "light" (default) or "dark"; showHijri true/false (Umm al-Qura table, calendar named on screen).
Item {
    id: root
    property bool locked: false
    property bool capsLockOn: false
    signal unlockRequested()

    property string mode: "light"
    property bool showHijri: true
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
    Image {
        anchors.fill: parent; fillMode: Image.PreserveAspectCrop; asynchronous: true
        source: Qt.resolvedUrl("assets/qp-lock-" + root.iconTag + ".svg"); sourceSize.width: 1920; sourceSize.height: 1080
    }
    // hairline screen frame, inset 24, radius 10
    Rectangle { x: 24; y: 24; width: root.width - 48; height: root.height - 48; radius: 10; color: "transparent"; border.color: root.cBorder; border.width: 1 }
    // top and bottom hairline dividers inside the frame
    Rectangle { x: 24; y: 80; width: root.width - 48; height: 1; color: root.cBorder }
    Rectangle { x: 24; y: root.height - 104; width: root.width - 48; height: 1; color: root.cBorder }
    // ElTo snail mark + wordmark, top left
    Row {
        x: 48; y: 24 + (56 - height) / 2; spacing: 10
        Image { source: Qt.resolvedUrl("assets/snail.png"); width: 28; height: 28; sourceSize.width: 56; sourceSize.height: 56; fillMode: Image.PreserveAspectFit; anchors.verticalCenter: parent.verticalCenter }
        Text { text: "ElTo"; color: root.cText; font.family: root.sans; font.pixelSize: 18; font.weight: Font.Medium; anchors.verticalCenter: parent.verticalCenter }
    }
    // read-once status row, top right: battery from sysfs + network, both read once at start and once per unlock attempt. No timers.
    property string batText: ""
    property string netText: ""
    function readStatus() {
        root.sh("cat /sys/class/power_supply/BAT*/capacity 2>/dev/null | head -n1; true", function (out) { var v = out.trim(); root.batText = v !== "" ? "Battery " + v + "%" : "" })
        root.sh("nmcli -t -f TYPE,STATE,CONNECTION device 2>/dev/null | grep ':connected:' | head -n1; true", function (out) {
            var p = out.trim().split(":"); root.netText = p.length >= 3 && p[2] !== "" ? p[2] : (out.trim() === "" ? "Not connected" : "Connected") })
    }
    Row {
        anchors { right: parent.right; rightMargin: 48 }
        y: 24 + (56 - height) / 2; spacing: 16
        Text { visible: root.batText !== ""; text: root.batText; color: root.cText2; font.pixelSize: 13; font.family: root.sans }
        Text { text: root.netText; color: root.cText2; font.pixelSize: 13; font.family: root.sans; visible: root.netText !== "" }
    }

    // ---- clock + date ----
    property string timeText: ""
    property string dateText: ""
    property string hijriText: ""
    function tick() {
        var d = new Date()
        timeText = Qt.formatTime(d, "hh:mm")
        dateText = Qt.formatDate(d, "dddd, d MMMM")
        hijriText = root.showHijri ? Hijri.format(d, false) : ""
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
        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            visible: root.hijriText !== ""
            text: root.hijriText + " (Umm al-Qura)"; color: root.cText2
            font.family: root.sans; font.pixelSize: 13
        }
        Rectangle { anchors.horizontalCenter: parent.horizontalCenter; width: 48; height: 2; color: root.cAccent }
        Item { width: 1; height: 24 }
        // password field: 1px border, focus ring in the focus color
        Rectangle {
            id: field
            anchors.horizontalCenter: parent.horizontalCenter
            width: 320; height: 44; radius: root.r8
            color: root.cSurface
            border.color: pw.activeFocus ? root.cFocus : root.cBorderS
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
    function submit() { console.log("ELTOLOCK enter len=" + pw.text.length); root.readStatus(); authenticator.respond(pw.text) }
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
        x: 48; y: root.height - 104 + (80 - height) / 2
        width: 340; height: 84; radius: root.r8
        color: root.cSurface; border.color: root.cBorder; border.width: 1
        Rectangle {
            id: art
            x: 12; anchors.verticalCenter: parent.verticalCenter
            width: 40; height: 40; radius: 6; color: root.cSurf2
            Image { anchors.centerIn: parent; width: 24; height: 24; sourceSize.width: 48; sourceSize.height: 48; source: Qt.resolvedUrl("assets/icons/music-" + root.iconTag + ".svg"); opacity: 0.8 }
        }
        Column {
            x: 64; y: 8; width: parent.width - 76; spacing: 2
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
            x: 64; y: parent.height - 34; spacing: 8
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

    // ---- power buttons: icon + label, 32px high, radius 8, in the bottom bar ----
    Row {
        anchors { right: parent.right; rightMargin: 48 }
        y: root.height - 104 + (80 - height) / 2; spacing: 8
        Repeater {
            model: [
                { id: "sleep", label: "Sleep", icon: "moon", cmd: "systemctl suspend" },
                { id: "restart", label: "Restart", icon: "restart", cmd: "systemctl reboot" },
                { id: "off", label: "Shut down", icon: "power", cmd: "systemctl poweroff" }
            ]
            Rectangle {
                width: pr.width + 28; height: 32; radius: root.r8
                color: pma.pressed ? root.cSurf2 : (pma.containsMouse ? root.cHover : root.cSurface)
                border.color: pma.activeFocus ? root.cFocus : root.cBorderS; border.width: pma.activeFocus ? 2 : 1
                Behavior on color { ColorAnimation { duration: 90 } }
                Row {
                    id: pr; anchors.centerIn: parent; spacing: 8
                    Image { width: 16; height: 16; sourceSize.width: 32; sourceSize.height: 32; anchors.verticalCenter: parent.verticalCenter
                            source: Qt.resolvedUrl("assets/icons/" + modelData.icon + "-" + root.iconTag + ".svg") }
                    Text { text: modelData.label; color: root.cText; font.pixelSize: 13; font.family: root.sans; anchors.verticalCenter: parent.verticalCenter }
                }
                MouseArea { id: pma; anchors.fill: parent; hoverEnabled: true; onClicked: root.sh(modelData.cmd + "; true") }
            }
        }
    }

    Component.onCompleted: { authenticator.startAuthenticating(); root.readStatus(); pw.forceActiveFocus(); console.log("ELTOLOCK greeter qml loaded") }
}
