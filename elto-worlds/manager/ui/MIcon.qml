// SPDX-FileCopyrightText: 2026 mo12st
// SPDX-License-Identifier: GPL-3.0-or-later
// Drawn icon from ui/icons (white strokes), tinted with one colour.
import QtQuick
import QtQuick.Effects
import Quickshell

Item {
    id: root
    property string name: ""
    property color tint: "#12857a"
    property int size: 18
    implicitWidth: size; implicitHeight: size
    Image {
        id: img
        visible: false; anchors.fill: parent
        source: root.name ? "file://" + (Quickshell.env("ELTO_WORLDS_DIR") || Quickshell.shellPath("../..")) + "/manager/ui/icons/" + root.name + ".svg" : ""
        sourceSize.width: root.size * 2; sourceSize.height: root.size * 2
    }
    MultiEffect { anchors.fill: parent; source: img; colorization: 1.0; colorizationColor: root.tint }
}
