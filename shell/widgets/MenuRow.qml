import QtQuick
import qs.config

// A plain row inside a status menu / panel ("Wi-Fi Settings…"): hover fill, click.
Item {
    id: root
    property string text
    property string detail
    property bool bold: false
    property bool enabledRow: true
    property bool accentHover: false
    signal clicked()
    implicitHeight: 26
    implicitWidth: parent ? parent.width : 200
    Rectangle {
        anchors.fill: parent
        radius: 7
        color: root.accentHover ? Theme.accent : Theme.fillStrong
        visible: mouse.containsMouse && root.enabledRow
    }
    Text {
        x: 10
        anchors.verticalCenter: parent.verticalCenter
        text: root.text
        font.family: Theme.font; font.pixelSize: 13
        font.weight: root.bold ? Font.DemiBold : Font.Normal
        color: !root.enabledRow ? Theme.textDisabled : (mouse.containsMouse && root.accentHover ? "white" : Theme.text)
    }
    Text {
        anchors.right: parent.right; anchors.rightMargin: 10
        anchors.verticalCenter: parent.verticalCenter
        text: root.detail
        font.family: Theme.font; font.pixelSize: 13
        color: Theme.textSecondary
    }
    MouseArea { id: mouse; anchors.fill: parent; hoverEnabled: true; enabled: root.enabledRow; onClicked: root.clicked() }
}
