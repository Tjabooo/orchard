import QtQuick
import qs.config

// Liquid Glass rim + light for a rounded panel. Put it over the panel's tint (same size and
// radius); Hyprland's layer blur does the frosting behind. Static: nothing animates.
// With Reduce Transparency on it falls back to a plain hairline.
Item {
    id: root
    property real radius: 12
    property real strength: 1
    property real band: Math.max(6, Math.min(radius * 0.7, 16))

    ShaderEffect {
        anchors.fill: parent
        visible: !Theme.solid
        property real w: width
        property real h: height
        property real radius: root.radius
        property real dark: Theme.dark ? 1 : 0
        // with hyprglass on, the plugin draws the bend and edge glow: keep the hairline + a soft rim
        property real strength: root.strength * (Theme.glassPlugin ? 0.45 : 1)
        property real band: root.band
        fragmentShader: Qt.resolvedUrl("../shaders/glass.frag.qsb")
    }
    Rectangle {
        anchors.fill: parent
        visible: Theme.solid
        radius: root.radius
        color: "transparent"
        border.width: 1
        border.color: Theme.outline
    }
}
