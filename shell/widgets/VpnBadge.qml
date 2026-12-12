import QtQuick
import qs.config

// The macOS VPN status glyph: "VPN" in a small rounded box. `filled` = connected look.
Item {
    id: root
    property color color: Theme.text
    property bool filled: false
    property real size: 15              // height of the box
    implicitWidth: Math.round(size * 1.75)
    implicitHeight: size
    Rectangle {
        anchors.fill: parent
        radius: root.size * 0.22
        color: root.filled ? root.color : "transparent"
        border.width: 1.2
        border.color: root.color
    }
    Text {
        anchors.centerIn: parent
        text: "VPN"
        font.family: Theme.font; font.pixelSize: Math.round(root.size * 0.56); font.weight: Font.Bold
        // knocked out of the filled box (the bar draws no background, so use the opposite tone)
        color: root.filled ? (root.color.hslLightness > 0.6 ? "#1c1c1e" : "white") : root.color
    }
}
