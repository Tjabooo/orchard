import QtQuick
import qs.config

// Segmented control.
Rectangle {
    id: root
    property var options: []          // [{ text, value }]
    property var value
    signal picked(var value)
    implicitWidth: row.implicitWidth + 4
    implicitHeight: 24
    radius: 7
    color: Theme.fillStrong
    Row {
        id: row
        x: 2; anchors.verticalCenter: parent.verticalCenter
        Repeater {
            model: root.options
            Rectangle {
                id: seg
                required property var modelData
                width: Math.max(56, st.implicitWidth + 20); height: 20; radius: 6
                color: root.value === modelData.value ? Theme.control : "transparent"
                border.width: root.value === modelData.value ? 0.5 : 0
                border.color: Theme.controlBorder
                Text { id: st; anchors.centerIn: parent; text: seg.modelData.text; font.family: Theme.font; font.pixelSize: 12; color: Theme.text }
                MouseArea { anchors.fill: parent; onClicked: root.picked(seg.modelData.value) }
            }
        }
    }
}
