// Small shared state between the quick-settings drawer, the notch and the notification popups.
// dnd: Do Not Disturb. Popups are hidden while true; notifications are still received and tracked.
pragma Singleton
import Quickshell
import QtQuick

Singleton {
    property bool dnd: false
}
