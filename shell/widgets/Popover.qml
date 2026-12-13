import QtQuick
import QtQuick.Effects
import qs.config

// Tahoe glass panel (status menus, Control Center, Notification Center, Spotlight …).
Item {
    id: root
    property real radius: Theme.popoverRadius
    property color tint: Theme.popover
    property real shadowStrength: 1
    default property alias content: inner.data
    property alias inner: inner

    RectangularShadow {
        anchors.fill: bg
        radius: bg.radius
        blur: 36
        spread: -4
        offset.y: 12
        color: Qt.rgba(0, 0, 0, (Theme.dark ? 0.42 : 0.2) * root.shadowStrength)
    }
    Rectangle {
        id: bg
        anchors.fill: parent
        radius: root.radius
        color: root.tint
        // Liquid Glass rim, lens band and sheen (Hyprland blurs what is behind)
        Glass { anchors.fill: parent; radius: parent.radius }
    }
    Item {
        id: inner
        anchors.fill: parent
    }
}
