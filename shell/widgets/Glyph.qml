import QtQuick
import QtQuick.Shapes
import qs.config
import "Icons.js" as Icons

// An SF-Symbols-like icon from Icons.js, drawn as vector paths in any colour.
Item {
    id: root
    property string name
    property color color: Theme.text
    property color dimColor: Qt.rgba(color.r, color.g, color.b, color.a * 0.3)
    property real size: 16
    property real weight: 1.0          // stroke multiplier (≈ SF symbol weight)

    implicitWidth: size
    implicitHeight: size

    readonly property var parts: Icons.icons[name] || []

    Repeater {
        model: root.parts
        Shape {
            id: shape
            required property var modelData
            width: 24; height: 24
            anchors.centerIn: parent
            scale: root.size / 24
            preferredRendererType: Shape.CurveRenderer
            ShapePath {
                readonly property color c: shape.modelData.dim ? root.dimColor : root.color
                fillColor: shape.modelData.fill ? c : "transparent"
                fillRule: shape.modelData.evenOdd ? ShapePath.OddEvenFill : ShapePath.WindingFill
                strokeColor: shape.modelData.stroke ? c : "transparent"
                strokeWidth: shape.modelData.stroke ? shape.modelData.stroke * root.weight : -1
                capStyle: ShapePath.RoundCap
                joinStyle: ShapePath.RoundJoin
                PathSvg { path: shape.modelData.d }
            }
        }
    }
}
