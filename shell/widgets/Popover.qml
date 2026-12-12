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
        border.width: 1
        border.color: Theme.outline
        // the bright rim along the top edge that sells the glass
        Rectangle {
            anchors.fill: parent
            anchors.margins: 1
            radius: parent.radius - 1
            color: "transparent"
            border.width: 1
            border.color: Theme.rim
            opacity: Theme.dark ? 0.45 : 0.9
        }
    }
    Item {
        id: inner
        anchors.fill: parent
    }
}
