// The ElTo launcher mark: the official mint snail, drawn from assets/elto-logo-mint.png (the user's own
// logo, transparent, cropped to the artwork and otherwise untouched). The file lives inside
// panel-widgets because session/install.sh copies that whole directory to /opt/elto-session; a path
// outside it resolves in the repo and breaks in the installed session.
// Mint measures about 1.5:1 on the cream paper bar, which is not readable, so on a light surface the
// snail sits on the dark tile the concept draws behind it (#151918, the tile of the official
// mint-on-dark logo). On a dark surface the tile drops and the mint mark draws alone.
import Quickshell
import QtQuick

Item {
    id: root
    property var dock: null
    property int size: 20
    // false when the caller draws its own tile (the bottom bar and the rail put the mark in an app tile)
    property bool tile: true

    readonly property color tileColor: "#151918"
    // the mark is wider than it is tall, 624x446 in the file
    readonly property real markAspect: 1.399
    readonly property bool needsTile: root.luminance(Theme.surface) > 0.35
    readonly property bool drawsTile: root.tile && root.needsTile
    implicitWidth: drawsTile ? size : Math.round(size * markAspect)
    implicitHeight: size

    // relative luminance of a colour (sRGB, 0 black to 1 white), for the light-or-dark decision above
    function luminance(c) {
        const s = "" + c;
        const m = s.match(/^#([0-9a-fA-F]+)$/);
        if (!m)
            return 0.5;
        let h = m[1];
        if (h.length === 3)
            h = h[0] + h[0] + h[1] + h[1] + h[2] + h[2];
        if (h.length === 8)
            h = h.substring(2);
        if (h.length !== 6)
            return 0.5;
        const lin = v => v <= 0.03928 ? v / 12.92 : Math.pow((v + 0.055) / 1.055, 2.4);
        const r = lin(parseInt(h.substr(0, 2), 16) / 255);
        const g = lin(parseInt(h.substr(2, 2), 16) / 255);
        const b = lin(parseInt(h.substr(4, 2), 16) / 255);
        return 0.2126 * r + 0.7152 * g + 0.0722 * b;
    }

    Rectangle {
        anchors.centerIn: parent
        visible: root.drawsTile
        width: root.size
        height: root.size
        radius: Math.round(root.size * 0.3)
        color: root.tileColor
    }

    Image {
        id: mark
        anchors.centerIn: parent
        source: "file://" + Quickshell.shellPath("assets/elto-logo-mint.png")
        sourceSize.width: Math.round(root.implicitWidth * 2)
        sourceSize.height: Math.round(root.size * 2)
        width: root.drawsTile ? Math.round(root.size * 0.78) : root.implicitWidth
        height: Math.round(width / root.markAspect)
        fillMode: Image.PreserveAspectFit
        smooth: true
    }

    MouseArea {
        anchors.fill: parent
        cursorShape: Qt.PointingHandCursor
        onClicked: if (root.dock && root.dock.drawer) root.dock.drawer.toggle()
    }
}
