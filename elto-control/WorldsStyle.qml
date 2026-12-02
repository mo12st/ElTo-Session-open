// Worlds pages take a style object with the store's property names. This one maps them to the Control theme,
// so the embedded Worlds section looks like the rest of ElTo Control (Quiet Precision), not its old turquoise look.
import QtQuick

QtObject {
    readonly property color paper: Theme.surface
    readonly property color paper2: Theme.surfaceAlt
    readonly property color side: Theme.surfaceAlt
    readonly property color bar: Theme.surface
    readonly property color ink: Theme.text
    readonly property color muted: Theme.textMuted
    readonly property color accent: Theme.accent
    readonly property color accentHi: Theme.qpAccentHover
    readonly property color tint: Theme.selection
    readonly property color line: Theme.divider
    readonly property color gold: Theme.accent
    readonly property color cream: Theme.surface
    readonly property color star: Theme.textMuted
    readonly property int radius: Theme.radiusCard
    readonly property int radiusSmall: Theme.radiusCard
}
