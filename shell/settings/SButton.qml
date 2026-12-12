import QtQuick
import qs.config

Rectangle {
    id: root
    property string text
    property bool primary: false
    signal clicked()
    implicitWidth: t.implicitWidth + 24
    implicitHeight: 24
    radius: 6
    color: primary ? Theme.accent : (m.pressed ? Theme.fillStrong : Theme.control)
    border.width: primary ? 0 : 1
    border.color: Theme.controlBorder
    Text { id: t; anchors.centerIn: parent; text: root.text; font.family: Theme.font; font.pixelSize: 13; color: root.primary ? "white" : Theme.text }
    MouseArea { id: m; anchors.fill: parent; onClicked: root.clicked() }
}
