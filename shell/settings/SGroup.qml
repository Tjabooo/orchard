import QtQuick
import qs.config

// A grouped section (rounded box, rows split by hairlines), optional title above.
Column {
    id: root
    property string title
    property string footer
    default property alias rows: box.data
    width: parent ? parent.width : 460
    spacing: 6
    Text {
        visible: root.title !== ""
        x: 4
        text: root.title
        font.family: Theme.font; font.pixelSize: 13; font.weight: Font.Bold
        color: Theme.text
    }
    Rectangle {
        width: parent.width
        height: box.implicitHeight
        radius: 12
        color: Theme.group
        border.width: 1
        border.color: Theme.groupBorder
        Column {
            id: box
            width: parent.width
        }
    }
    Text {
        visible: root.footer !== ""
        x: 4; width: parent.width - 8
        wrapMode: Text.Wrap
        text: root.footer
        font.family: Theme.font; font.pixelSize: 11
        color: Theme.textSecondary
    }
}
