pragma Singleton
import QtQuick
import Quickshell

// In-window pop-up menus for System Settings (pop-up buttons).
Singleton {
    property var window: null
    property real x: 0
    property real y: 0
    property var items: []
    function open(w, px, py, it) { items = it; x = px; y = py; window = w }
    function close() { window = null }
}
