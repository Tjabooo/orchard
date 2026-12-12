import QtQuick
import qs.config
import qs.services

// One menu-bar title or status item: pill highlight while its menu is open; opens on press
// like macOS, and while a menu is open, hovering switches to this one.
Item {
    id: root
    property string popupId
    property var screen
    property bool menuLike: true        // takes part in hover-switching
    property int hpad: 8
    property var data: null
    default property alias content: holder.data
    readonly property bool open: Shell.popup === popupId && Shell.popupScreen === screen
    signal activated()

    implicitWidth: holder.childrenRect.width + hpad * 2
    implicitHeight: Theme.barHeight

    function openIt(toggle) {
        const p = root.mapToItem(null, 0, 0)
        if (toggle) Shell.togglePopup(popupId, screen, p.x, p.x + width, data)
        else Shell.openPopup(popupId, screen, p.x, p.x + width, data)
        root.activated()
    }

    Rectangle {
        anchors.centerIn: parent
        width: parent.width
        height: Theme.barHeight - 3
        radius: height / 2
        color: Theme.barHighlight
        opacity: root.open || mouse.pressed ? 1 : 0
        Behavior on opacity { NumberAnimation { duration: 90 } }
    }
    Item {
        id: holder
        x: root.hpad
        width: childrenRect.width
        height: parent.height
    }
    MouseArea {
        id: mouse
        anchors.fill: parent
        hoverEnabled: true
        acceptedButtons: Qt.LeftButton | Qt.RightButton
        onPressed: root.openIt(true)
        onEntered: if (root.menuLike && Shell.menuMode && Shell.popupScreen === root.screen && !root.open) root.openIt(false)
    }
}
