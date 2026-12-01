// ElTo SDDM theme "Quiet Precision" (tokens: themes/quiet-precision/tokens.json v0.9).
// CONCEPT code, L0: written, not run (no Qt/qmllint/SDDM where it was written). Qt6 greeter: no TextConstants, plain strings only.
// Login logic is the same as the elto-classic theme (sddm.login, userModel, sessionModel, power can* flags); only the look changed.
// Flat: no gradients/shadows/blur, 1px borders, radii 8, IBM Plex Sans, Lucide icons, one accent.
// ONE-LINE SWITCH: mode "light" (default) or "dark" (theme.conf can set mode=dark).
import QtQuick 2.15
import QtQuick.Controls 2.15

Rectangle {
    id: root
    width: 1920
    height: 1080

    property string mode: (config.mode === "dark") ? "dark" : "light"
    readonly property bool dk: mode === "dark"
    readonly property color cBg:      dk ? "#171B19" : "#F3F4F2"
    readonly property color cSurface: dk ? "#202623" : "#FFFFFF"
    readonly property color cSurf2:   dk ? "#29312C" : "#E9ECE9"
    readonly property color cHover:   dk ? "#333D36" : "#E1E6E2"
    readonly property color cText:    dk ? "#E9EEE9" : "#202522"
    readonly property color cText2:   dk ? "#A5B0A8" : "#68716B"
    readonly property color cBorder:  dk ? "#39443D" : "#D9DEDA"
    readonly property color cAccent:  dk ? "#83B7D3" : "#356B8C"
    readonly property color cAccentH: dk ? "#A6CBE0" : "#285775"
    readonly property color cFocus:   dk ? "#83B7D3" : "#397EA8"
    readonly property color cDanger:  dk ? "#D98080" : "#B74747"
    readonly property color cOnAccent: dk ? "#171B19" : "#FFFFFF"
    readonly property string sans: "IBM Plex Sans"
    readonly property string tag: dk ? "dark" : "light"
    color: cBg

    // The layout is drawn on a 1920x1080 stage and scaled, so it is the same at any resolution.
    Item {
        id: stage
        width: 1920; height: 1080
        property real k: Math.min(root.width / 1920, root.height / 1080)
        scale: k
        transformOrigin: Item.TopLeft
        x: (root.width - 1920 * k) / 2
        y: (root.height - 1080 * k) / 2

        // hidden models that hold the real user and session lists
        ComboBox { id: userBox; visible: false; model: userModel; currentIndex: userModel.lastIndex; textRole: "name" }
        ComboBox { id: sessionBox; visible: false; model: sessionModel; currentIndex: sessionModel.lastIndex; textRole: "name" }

        Column {
            id: col
            anchors.horizontalCenter: parent.horizontalCenter
            y: 300
            spacing: 12
            Text {
                anchors.horizontalCenter: parent.horizontalCenter
                id: clock
                color: root.cText; font.family: root.sans; font.weight: Font.Light; font.pixelSize: 96
                text: Qt.formatTime(new Date(), "hh:mm")
                Timer { interval: 1000; running: true; repeat: true; onTriggered: clock.text = Qt.formatTime(new Date(), "hh:mm") }
            }
            Text {
                anchors.horizontalCenter: parent.horizontalCenter
                color: root.cText2; font.family: root.sans; font.pixelSize: 24
                text: Qt.formatDate(new Date(), "dddd, d MMMM")
            }
            Item { width: 1; height: 32 }

            // sign-in card: flat, 1px border, radius 8
            Rectangle {
                id: card
                anchors.horizontalCenter: parent.horizontalCenter
                width: 400; height: 208; radius: 8
                color: root.cSurface; border.color: root.cBorder; border.width: 1

                // user row: tap to switch user when there is more than one
                Item {
                    id: userRow
                    x: 24; y: 20; width: parent.width - 48; height: 28
                    Image { id: uIcon; width: 20; height: 20; sourceSize.width: 40; sourceSize.height: 40; anchors.verticalCenter: parent.verticalCenter
                        source: "assets/user-" + root.tag + ".svg" }
                    Text {
                        x: 30; anchors.verticalCenter: parent.verticalCenter; width: parent.width - 30
                        elide: Text.ElideRight; color: root.cText; font.family: root.sans; font.pixelSize: 16; font.weight: Font.Medium
                        text: userBox.currentText
                    }
                    MouseArea {
                        anchors.fill: parent; enabled: userBox.count > 1
                        onClicked: userBox.currentIndex = (userBox.currentIndex + 1) % userBox.count
                    }
                }
                TextField {
                    id: password
                    x: 24; y: 60; width: parent.width - 48; height: 44
                    echoMode: TextInput.Password
                    color: root.cText; font.family: root.sans; font.pixelSize: 14
                    placeholderText: "Password"; placeholderTextColor: root.cText2
                    leftPadding: 12; rightPadding: 12
                    selectionColor: root.cAccent; selectedTextColor: root.cOnAccent
                    focus: true
                    background: Rectangle {
                        radius: 8; color: root.cBg
                        border.color: password.activeFocus ? root.cFocus : root.cBorder
                        border.width: password.activeFocus ? 2 : 1
                    }
                    Keys.onReturnPressed: loginButton.go()
                    Keys.onEnterPressed: loginButton.go()
                }
                Text {
                    id: notice
                    x: 24; y: 112; width: parent.width - 48
                    color: root.cDanger; font.family: root.sans; font.pixelSize: 13
                    wrapMode: Text.WordWrap
                    visible: text.length > 0
                }
                Rectangle {
                    id: loginButton
                    x: 24; y: 136; width: parent.width - 48; height: 40; radius: 8
                    color: loginArea.pressed ? root.cAccentH : (loginArea.containsMouse ? root.cAccentH : root.cAccent)
                    function go() { sddm.login(userBox.currentText, password.text, sessionBox.currentIndex) }
                    activeFocusOnTab: true
                    Keys.onReturnPressed: go(); Keys.onEnterPressed: go(); Keys.onSpacePressed: go()
                    Rectangle { anchors.fill: parent; anchors.margins: -3; radius: 11; color: "transparent"; border.color: root.cFocus; border.width: 2; visible: loginButton.activeFocus }
                    Text { anchors.centerIn: parent; color: root.cOnAccent; font.family: root.sans; font.pixelSize: 14; font.weight: Font.Medium; text: "Log in" }
                    MouseArea { id: loginArea; anchors.fill: parent; hoverEnabled: true; onClicked: loginButton.go() }
                }
                // session switch: one tap moves to the next installed session
                Item {
                    x: 24; y: 180; width: parent.width - 48; height: 20
                    Text {
                        anchors.verticalCenter: parent.verticalCenter; width: parent.width; elide: Text.ElideRight
                        color: root.cText2; font.family: root.sans; font.pixelSize: 12
                        text: sessionBox.currentText + (sessionBox.count > 1 ? "  (click to change)" : "")
                    }
                    MouseArea {
                        anchors.fill: parent; enabled: sessionBox.count > 1
                        onClicked: sessionBox.currentIndex = (sessionBox.currentIndex + 1) % sessionBox.count
                    }
                    activeFocusOnTab: sessionBox.count > 1
                    Keys.onReturnPressed: if (sessionBox.count > 1) sessionBox.currentIndex = (sessionBox.currentIndex + 1) % sessionBox.count
                    Keys.onSpacePressed: if (sessionBox.count > 1) sessionBox.currentIndex = (sessionBox.currentIndex + 1) % sessionBox.count
                }
            }
        }

        // footer: power actions, icon buttons with labels
        Row {
            anchors { right: parent.right; rightMargin: 48; bottom: parent.bottom; bottomMargin: 48 }
            spacing: 16
            Repeater {
                model: [
                    { label: "Sleep", icon: "moon", ok: sddm.canSuspend },
                    { label: "Restart", icon: "restart", ok: sddm.canReboot },
                    { label: "Shut down", icon: "power", ok: sddm.canPowerOff }
                ]
                delegate: Column {
                    id: pwc
                    required property var modelData
                    required property int index
                    visible: modelData.ok
                    spacing: 8
                    function act() { if (index === 0) sddm.suspend(); else if (index === 1) sddm.reboot(); else sddm.powerOff() }
                    Rectangle {
                        anchors.horizontalCenter: parent.horizontalCenter
                        width: 40; height: 40; radius: 8
                        color: pwa.pressed ? root.cSurf2 : (pwa.containsMouse ? root.cHover : root.cSurface)
                        border.color: pwb.activeFocus ? root.cFocus : root.cBorder; border.width: pwb.activeFocus ? 2 : 1
                        id: pwb
                        activeFocusOnTab: true
                        Keys.onReturnPressed: pwc.act(); Keys.onSpacePressed: pwc.act()
                        Image { anchors.centerIn: parent; width: 20; height: 20; sourceSize.width: 40; sourceSize.height: 40
                            source: "assets/" + pwc.modelData.icon + "-" + root.tag + ".svg" }
                        MouseArea { id: pwa; anchors.fill: parent; hoverEnabled: true; onClicked: pwc.act() }
                    }
                    Text { anchors.horizontalCenter: parent.horizontalCenter; text: pwc.modelData.label; color: root.cText2; font.family: root.sans; font.pixelSize: 12 }
                }
            }
        }
    }

    Connections {
        target: sddm
        function onLoginFailed() { password.text = ""; notice.text = "Login failed. Check the password and try again."; password.forceActiveFocus() }
        function onLoginSucceeded() { notice.text = "" }
    }
}
