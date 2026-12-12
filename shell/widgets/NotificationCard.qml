pragma ComponentBehavior: Bound
import QtQuick
import qs.config
import qs.services

// One notification (banner or Notification Center): glass card, app icon, title, body, time,
// the close button on hover, and a stack edge when more from the same app are behind it.
Item {
    id: root
    property var item
    property int stackCount: 1
    property bool banner: false
    signal closed()
    implicitWidth: 356
    implicitHeight: card.height + (stackCount > 1 ? 8 : 0)

    Repeater {
        model: Math.min(2, root.stackCount - 1)
        Rectangle {
            required property int index
            anchors.horizontalCenter: card.horizontalCenter
            y: card.height - 14 + (index + 1) * 4
            width: card.width - (index + 1) * 16; height: 14
            radius: 10
            color: Theme.popover
            opacity: 0.8 - index * 0.25
        }
    }

    Popover {
        id: card
        width: root.width
        height: Math.max(66, content.implicitHeight + 24)
        radius: 22

        Image {
            id: icon
            x: 12; y: 13
            width: 36; height: 36
            source: root.item ? root.item.icon : ""
            sourceSize: Qt.size(72, 72)
            fillMode: Image.PreserveAspectFit
        }
        Column {
            id: content
            anchors.left: icon.right; anchors.leftMargin: 10
            anchors.right: thumb.visible ? thumb.left : parent.right
            anchors.rightMargin: 12
            y: 12
            spacing: 1
            Item {
                width: parent.width; height: title.implicitHeight
                Text {
                    id: title
                    width: parent.width - time.implicitWidth - 8
                    text: root.item ? (root.item.title || root.item.app) : ""
                    elide: Text.ElideRight
                    font.family: Theme.font; font.pixelSize: 13; font.weight: Font.DemiBold
                    color: Theme.text
                }
                Text {
                    id: time
                    anchors.right: parent.right
                    text: root.item ? Notifs.ago(root.item.time) : ""
                    font.family: Theme.font; font.pixelSize: 11
                    color: Theme.textSecondary
                }
            }
            Text {
                width: parent.width
                text: root.item ? root.item.body : ""
                visible: text !== ""
                wrapMode: Text.Wrap
                maximumLineCount: root.banner ? 2 : 4
                elide: Text.ElideRight
                textFormat: Text.StyledText
                font.family: Theme.font; font.pixelSize: 13
                color: Theme.text
            }
            Text {
                visible: root.stackCount > 1
                text: (root.stackCount - 1) + " more notification" + (root.stackCount > 2 ? "s" : "")
                font.family: Theme.font; font.pixelSize: 11
                color: Theme.textSecondary
            }
        }
        Image {
            id: thumb
            visible: !!(root.item && root.item.image)
            anchors.right: parent.right; anchors.rightMargin: 12
            anchors.verticalCenter: parent.verticalCenter
            width: 40; height: 40
            source: root.item ? root.item.image : ""
            fillMode: Image.PreserveAspectCrop
            sourceSize: Qt.size(80, 80)
        }
        MouseArea {
            id: hover
            anchors.fill: parent
            hoverEnabled: true
            acceptedButtons: Qt.LeftButton | Qt.RightButton
            onClicked: ev => {
                if (ev.button === Qt.RightButton) { Notifs.dismiss(root.item); return }
                Notifs.invoke(root.item, null)
                root.closed()
            }
        }
        // close button (top-left, on hover)
        Rectangle {
            visible: hover.containsMouse || closeMouse.containsMouse
            x: -6; y: -6
            width: 20; height: 20; radius: 10
            color: Theme.menu
            border.width: 0.5; border.color: Theme.outline
            Glyph { anchors.centerIn: parent; name: "xmark"; size: 9; weight: 1.4; color: Theme.textSecondary }
            MouseArea {
                id: closeMouse
                anchors.fill: parent; hoverEnabled: true
                onClicked: root.stackCount > 1 && !root.banner ? Notifs.clearApp(root.item.app) : Notifs.dismiss(root.item)
            }
        }
    }
}
