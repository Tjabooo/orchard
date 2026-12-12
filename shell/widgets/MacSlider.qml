import QtQuick
import qs.config

// Control Center slider: a capsule track that fills with white, glyph on the left.
Item {
    id: root
    property real value: 0.5
    property string glyph: ""
    property string glyphEnd: ""
    property real trackHeight: 24
    signal moved(real v)
    implicitHeight: trackHeight
    implicitWidth: 200

    Rectangle {
        id: track
        anchors.fill: parent
        radius: height / 2
        color: Theme.dark ? Qt.rgba(1, 1, 1, 0.12) : Qt.rgba(0, 0, 0, 0.08)
        clip: true
        Rectangle {
            id: fillBar
            height: parent.height
            width: Math.max(parent.height, parent.width * root.value)
            radius: height / 2
            color: Theme.dark ? Qt.rgba(1, 1, 1, 0.92) : "#ffffff"
            border.width: Theme.dark ? 0 : 0.5
            border.color: Qt.rgba(0, 0, 0, 0.08)
        }
        Rectangle {
            // knob shadow edge like Tahoe's thumb
            x: fillBar.width - height
            width: height; height: parent.height; radius: height / 2
            color: "#ffffff"
            border.width: 0.5
            border.color: Qt.rgba(0, 0, 0, 0.14)
        }
    }
    Glyph {
        visible: root.glyph !== ""
        name: root.glyph
        size: 14
        x: 7
        anchors.verticalCenter: parent.verticalCenter
        color: Qt.rgba(0, 0, 0, 0.55)
    }
    MouseArea {
        anchors.fill: parent
        preventStealing: true
        function setFrom(x) {
            const v = Math.max(0, Math.min(1, x / width))
            root.value = v
            root.moved(v)
        }
        onPressed: ev => setFrom(ev.x)
        onPositionChanged: ev => { if (pressed) setFrom(ev.x) }
        onWheel: ev => { const v = Math.max(0, Math.min(1, root.value + (ev.angleDelta.y > 0 ? 0.05 : -0.05))); root.value = v; root.moved(v) }
    }
}
