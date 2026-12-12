import QtQuick
import qs.config

// The menu bar battery: outline, level fill, nub, bolt while charging.
Item {
    id: root
    property real level: 1
    property bool charging: false
    property color color: Theme.barText
    implicitWidth: 27; implicitHeight: 13
    readonly property color low: "#ff3b30"
    Rectangle {
        id: body
        width: 24; height: 12.5
        anchors.verticalCenter: parent.verticalCenter
        radius: 4
        color: "transparent"
        border.width: 1
        border.color: Qt.rgba(root.color.r, root.color.g, root.color.b, 0.45)
        Rectangle {
            x: 2; y: 2
            height: parent.height - 4
            width: Math.max(2, (parent.width - 4) * Math.max(0, Math.min(1, root.level)))
            radius: 2
            color: root.level <= 0.2 && !root.charging ? root.low : root.color
        }
    }
    Rectangle {
        x: body.width + 1; width: 1.6; height: 4.5; radius: 1
        anchors.verticalCenter: body.verticalCenter
        color: Qt.rgba(root.color.r, root.color.g, root.color.b, 0.45)
    }
    Glyph {
        visible: root.charging
        name: "bolt.fill"
        size: 12
        anchors.centerIn: body
        color: root.level > 0.45 ? (Theme.barLight ? "#ffffff" : "#000000") : root.color
    }
}
