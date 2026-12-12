import QtQuick
import qs.config
import qs.widgets
import qs.services

// macOS pop-up button: current value + ⌃⌄, opens a menu of choices in the window.
Rectangle {
    id: root
    property var options: []          // [{ text, value }]
    property var value
    signal picked(var value)
    readonly property var cur: options.find(o => o.value === value) ?? options[0]
    implicitWidth: Math.max(90, t.implicitWidth + 34)
    implicitHeight: 24
    radius: 6
    color: Theme.control
    border.width: 1
    border.color: Theme.controlBorder
    Text {
        id: t
        x: 9; anchors.verticalCenter: parent.verticalCenter
        text: root.cur ? root.cur.text : ""
        font.family: Theme.font; font.pixelSize: 13; color: Theme.text
    }
    Rectangle {
        anchors.right: parent.right; anchors.rightMargin: 3; anchors.verticalCenter: parent.verticalCenter
        width: 17; height: 18; radius: 4
        color: Theme.accent
        Column {
            anchors.centerIn: parent
            spacing: -3
            Glyph { name: "chevron.up"; size: 8; weight: 1.6; color: "white" }
            Glyph { name: "chevron.down"; size: 8; weight: 1.6; color: "white" }
        }
    }
    MouseArea {
        anchors.fill: parent
        onClicked: {
            const items = root.options.map(o => ({ text: o.text, checked: o.value === root.value, action: () => root.picked(o.value) }))
            const p = root.mapToItem(null, 0, root.height + 2)
            SettingsMenu.open(root.Window.window, p.x, p.y, items)
        }
    }
}
