pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Effects
import qs.config
import qs.services
import qs.widgets

// One Dock icon: magnification, hover label, running dot, launch bounce, click / right-click.
Item {
    id: tile
    property var item
    property string iconSource
    property string label
    property bool running: false
    property bool minimizedWindow: false
    property int baseSize: 52
    property bool magnify: false
    property real maxScale: 1.6
    property real mouseX: -1000          // pointer, in the un-magnified row's coordinates
    property real slot: 0                // this tile's centre in the un-magnified row
    property real amount: 0              // 0..1: magnification eases in/out as the pointer enters/leaves
    signal activated(var tile)
    signal context(real x, real y)

    // macOS magnification: cosine falloff over ~3 icons either side. Measured against the fixed
    // un-magnified layout (not the tile's live x), so growing icons can't move the reference
    // point and feed back into themselves.
    readonly property real dist: Math.abs(mouseX - slot)
    readonly property real reach: baseSize * 2.6
    readonly property real scaleNow: magnify && dist < reach
        ? 1 + (maxScale - 1) * amount * Math.pow(Math.cos(dist / reach * Math.PI / 2), 2) : 1
    readonly property real sz: baseSize * scaleNow

    width: sz + 4
    height: baseSize
    Behavior on width { enabled: !tile.magnify; NumberAnimation { duration: 120 } }

    property bool bouncing: false
    function bounce() { bouncing = true; bounceStop.restart() }
    function stopBounce() { bouncing = false }
    onRunningChanged: if (running) stopBounce()
    Timer { id: bounceStop; interval: 3200; onTriggered: tile.bouncing = false }

    Item {
        id: iconBox
        width: tile.sz; height: tile.sz
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.bottom: parent.bottom
        property real lift: 0
        anchors.bottomMargin: lift

        SequentialAnimation on lift {
            running: tile.bouncing
            loops: Animation.Infinite
            NumberAnimation { from: 0; to: tile.baseSize * 0.42; duration: 300; easing.type: Easing.OutQuad }
            NumberAnimation { from: tile.baseSize * 0.42; to: 0; duration: 300; easing.type: Easing.InQuad }
            onRunningChanged: if (!running) iconBox.lift = 0
        }

        Image {
            id: img
            anchors.fill: parent
            source: tile.iconSource
            sourceSize: Qt.size(256, 256)
            smooth: true
            mipmap: true
            asynchronous: false
            layer.enabled: mouse.pressed
            layer.effect: MultiEffect { brightness: -0.25 }
        }
        // minimised windows carry their app's icon as a badge, like macOS
        Image {
            visible: tile.minimizedWindow
            width: parent.width * 0.38; height: width
            anchors.right: parent.right; anchors.bottom: parent.bottom
            source: tile.iconSource
            sourceSize: Qt.size(64, 64)
        }
    }

    // running indicator
    Rectangle {
        visible: tile.running && Settings.s.dockIndicators
        width: 4; height: 4; radius: 2
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.top: parent.bottom
        anchors.topMargin: Math.max(1, Math.round(tile.baseSize * 0.12) / 2 - 2)
        color: Theme.dark ? Qt.rgba(1, 1, 1, 0.75) : Qt.rgba(0, 0, 0, 0.65)
    }

    // hover label
    Item {
        visible: mouse.containsMouse && !mouse.pressed && Shell.popup !== "ctx"
        anchors.horizontalCenter: parent.horizontalCenter
        y: parent.height - tile.sz - height - 12
        width: lbl.implicitWidth + 22
        height: 26
        Popover { anchors.fill: parent; radius: 8; tint: Theme.menu; shadowStrength: 0.6 }
        Text {
            id: lbl
            anchors.centerIn: parent
            text: tile.label
            font.family: Theme.font; font.pixelSize: 13
            color: Theme.text
        }
    }

    MouseArea {
        id: mouse
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.bottom: parent.bottom
        width: parent.width; height: tile.sz + 8
        hoverEnabled: true
        acceptedButtons: Qt.LeftButton | Qt.RightButton
        onClicked: ev => {
            if (ev.button === Qt.RightButton) {
                const p = tile.mapToItem(null, tile.width / 2 - 30, tile.height - tile.sz - 16)
                tile.context(p.x, p.y)
            } else tile.activated(tile)
        }
        onPressAndHold: ev => {
            const p = tile.mapToItem(null, tile.width / 2 - 30, tile.height - tile.sz - 16)
            tile.context(p.x, p.y)
        }
    }
}
