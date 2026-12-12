import QtQuick
import qs.config
import qs.widgets

// One row in a group: label (+ sub) left, control right, hairline below unless last.
Item {
    id: root
    property string label
    property string sub
    property string iconSource
    property color iconColor: "transparent"
    property string glyph
    property bool last: false
    property bool chevron: false
    default property alias trailing: right.data
    signal clicked()
    width: parent ? parent.width : 460
    height: Math.max(sub ? 50 : 40, right.childrenRect.height + 16)

    Rectangle {
        id: ic
        visible: root.glyph !== "" || root.iconSource !== ""
        x: 12; anchors.verticalCenter: parent.verticalCenter
        width: 26; height: 26; radius: 7
        color: root.iconColor
        Glyph { visible: root.glyph !== ""; anchors.centerIn: parent; name: root.glyph; size: 15; color: "white" }
        Image { visible: root.iconSource !== ""; anchors.fill: parent; source: root.iconSource; sourceSize: Qt.size(52, 52) }
    }
    Column {
        anchors.left: ic.visible ? ic.right : parent.left
        anchors.leftMargin: ic.visible ? 10 : 14
        anchors.right: right.left; anchors.rightMargin: 10
        anchors.verticalCenter: parent.verticalCenter
        Text {
            width: parent.width
            text: root.label
            elide: Text.ElideRight
            font.family: Theme.font; font.pixelSize: 13
            color: Theme.text
        }
        Text {
            visible: root.sub !== ""
            width: parent.width
            text: root.sub
            elide: Text.ElideRight
            font.family: Theme.font; font.pixelSize: 11
            color: Theme.textSecondary
        }
    }
    Row {
        id: right
        anchors.right: parent.right
        anchors.rightMargin: root.chevron ? 30 : 12
        anchors.verticalCenter: parent.verticalCenter
        spacing: 8
    }
    Glyph {
        visible: root.chevron
        anchors.right: parent.right; anchors.rightMargin: 12; anchors.verticalCenter: parent.verticalCenter
        name: "chevron.right"; size: 11; color: Theme.textTertiary
    }
    MouseArea { anchors.fill: parent; z: -1; enabled: root.chevron; onClicked: root.clicked() }
    Rectangle {
        visible: !root.last
        anchors.bottom: parent.bottom
        x: ic.visible ? 48 : 14
        width: parent.width - x - 14; height: 1
        color: Theme.separator
    }
}
