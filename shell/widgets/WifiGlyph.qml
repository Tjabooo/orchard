import QtQuick
import qs.config

// wifi with 1–3 lit bars (signal 0–100), or slashed when off.
Item {
    id: root
    property real signal: 100
    property bool off: false
    property color color: Theme.barText
    property real size: 16
    implicitWidth: size; implicitHeight: size
    readonly property int bars: signal >= 55 ? 3 : signal >= 30 ? 2 : 1
    readonly property color dim: Qt.rgba(color.r, color.g, color.b, color.a * 0.28)
    Glyph { anchors.fill: parent; size: root.size; visible: root.off; name: "wifi.slash"; color: root.color }
    Glyph { anchors.fill: parent; size: root.size; visible: !root.off; name: "wifi.0"; color: root.color }
    Glyph { anchors.fill: parent; size: root.size; visible: !root.off; name: "wifi.1"; color: root.bars >= 2 ? root.color : root.dim }
    Glyph { anchors.fill: parent; size: root.size; visible: !root.off; name: "wifi.2"; color: root.bars >= 3 ? root.color : root.dim }
}
