pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Effects
import qs.config
import qs.services
import qs.widgets

// One Dock icon: magnification, hover label, running dot, launch bounce, click / right-click,
// press-and-drag (the Dock does the reordering), Bin pop, minimised-window thumbnail.
Item {
    id: tile
    property var item
    property string key                  // stable model key (pinned id / running class / window address)
    property string iconSource
    property string thumbSource          // minimised window: still frame of the window (app icon becomes a badge)
    property string label
    property bool running: false
    property bool minimizedWindow: false
    property int baseSize: 52
    property bool magnify: false
    property real maxScale: 1.6
    property real mouseX: -1000          // pointer, in the un-magnified row's coordinates
    property real slot: 0                // this tile's centre in the un-magnified row
    property real rowLeft: 0             // where the un-magnified row starts, in window coordinates
    property real amount: 0              // 0..1: magnification eases in/out as the pointer enters/leaves
    // drag-to-reorder (driven by the Dock)
    property bool draggable: false
    property bool held: false            // some tile is being dragged: width changes animate
    property bool ghosted: false         // icon drawn elsewhere (drag ghost / minimise effect): keep the slot, hide the icon
    property bool collapsed: false       // dragged out of the Dock: the slot closes
    property real shift: 0               // slides aside to open a gap for the dragged icon
    property bool shiftAnim: true
    signal activated(var tile)
    signal context(real x, real y)
    signal dragStart(real x, real y, real dx, real dy)   // window coords; (dx, dy) = pointer − icon centre
    signal dragMove(real x, real y)
    signal dragEnd(bool cancel)

    // macOS magnification: cosine falloff over ~3 icons either side. Measured against the fixed
    // un-magnified layout (not the tile's live x), so growing icons can't move the reference
    // point and feed back into themselves.
    readonly property real dist: Math.abs(mouseX - slot)
    readonly property real reach: baseSize * 2.6
    readonly property real scaleNow: magnify && dist < reach
        ? 1 + (maxScale - 1) * amount * Math.pow(Math.cos(dist / reach * Math.PI / 2), 2) : 1
    readonly property real sz: baseSize * scaleNow

    // new tiles grow in (a window minimised, an app launched), like the Dock opening a gap
    property real appear: 0
    NumberAnimation on appear { from: 0; to: 1; duration: 220; easing.type: Easing.OutCubic }

    width: collapsed ? 0 : (sz + 4) * appear
    height: baseSize
    Behavior on width { enabled: !tile.magnify || tile.held; NumberAnimation { duration: 200; easing.type: Easing.OutCubic } }
    transform: Translate { x: tile.shift }
    Behavior on shift { enabled: tile.shiftAnim; NumberAnimation { duration: 200; easing.type: Easing.OutCubic } }

    // Launch bounce: until the app's window shows up (Dock stops it), 10 s at most.
    property bool bouncing: false
    property var knownWindows: []
    function bounce() {
        knownWindows = Wm.clients.map(c => c.address)
        bouncing = true
        bounceStop.restart()
    }
    function stopBounce() { bouncing = false; bounceStop.stop() }
    onRunningChanged: if (running) stopBounce()
    Timer { id: bounceStop; interval: 10000; onTriggered: tile.bouncing = false }
    // apps whose window class doesn't match their desktop id never turn this tile "running":
    // any new window while bouncing ends it
    Connections {
        target: Wm
        enabled: tile.bouncing
        function onClientsChanged() {
            if (Wm.clients.some(c => !tile.knownWindows.includes(c.address))) tile.stopBounce()
        }
    }

    // Bin: short pop when something lands in it
    property real popScale: 1
    function pop() { popAnim.restart() }
    SequentialAnimation {
        id: popAnim
        NumberAnimation { target: tile; property: "popScale"; to: 1.2; duration: 110; easing.type: Easing.OutQuad }
        NumberAnimation { target: tile; property: "popScale"; to: 1; duration: 260; easing.type: Easing.OutBack }
    }

    // icon centre in window coordinates + its current size (minimise / restore target)
    function iconCentre() {
        const p = iconBox.mapToItem(null, iconBox.width / 2, iconBox.height / 2)
        return { x: p.x, y: p.y, w: iconBox.width }
    }

    // pressed: darkens, eases back on release
    property real dark: mouse.pressed && !mouse.dragging ? 1 : 0
    Behavior on dark { NumberAnimation { duration: 140 } }

    Item {
        id: iconBox
        width: tile.sz; height: tile.sz
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.bottom: parent.bottom
        property real lift: 0
        anchors.bottomMargin: lift
        opacity: tile.ghosted || tile.collapsed ? 0 : 1
        scale: tile.popScale
        transformOrigin: Item.Bottom
        layer.enabled: tile.dark > 0.01
        layer.effect: MultiEffect { brightness: -0.28 * tile.dark }

        SequentialAnimation on lift {
            running: tile.bouncing
            loops: Animation.Infinite
            NumberAnimation { from: 0; to: tile.baseSize * 0.42; duration: 300; easing.type: Easing.OutQuad }
            NumberAnimation { from: tile.baseSize * 0.42; to: 0; duration: 300; easing.type: Easing.InQuad }
            onRunningChanged: if (!running) iconBox.lift = 0
        }

        Image {
            id: img
            visible: !thumb.visible
            anchors.fill: parent
            source: tile.iconSource
            sourceSize: Qt.size(256, 256)
            smooth: true
            mipmap: true
            asynchronous: false
        }
        // minimised window: the window itself, scaled into the tile
        Image {
            id: thumb
            visible: tile.thumbSource !== "" && status === Image.Ready
            anchors.fill: parent
            anchors.margins: parent.width * 0.04
            source: tile.thumbSource
            fillMode: Image.PreserveAspectFit
            smooth: true
            mipmap: true
        }
        Rectangle {                      // hairline around the thumbnail so light windows read on light glass
            visible: thumb.visible
            anchors.centerIn: thumb
            width: thumb.paintedWidth + 2; height: thumb.paintedHeight + 2
            color: "transparent"
            border.width: 1
            border.color: Qt.rgba(0, 0, 0, Theme.dark ? 0.45 : 0.18)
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
        visible: tile.running && Settings.s.dockIndicators && !tile.collapsed
        width: 4; height: 4; radius: 2
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.top: parent.bottom
        anchors.topMargin: Math.max(1, Math.round(tile.baseSize * 0.12) / 2 - 2)
        color: Theme.dark ? Qt.rgba(1, 1, 1, 0.75) : Qt.rgba(0, 0, 0, 0.65)
    }

    // hover label: fades in and out
    Item {
        opacity: mouse.containsMouse && !mouse.pressed && !tile.held && Shell.popup !== "ctx" ? 1 : 0
        visible: opacity > 0
        Behavior on opacity { NumberAnimation { duration: 140; easing.type: Easing.OutQuad } }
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
        width: Math.max(1, parent.width); height: tile.sz + 8
        hoverEnabled: true
        acceptedButtons: Qt.LeftButton | Qt.RightButton
        property bool dragging: false
        property point pressAt
        onPressed: ev => { dragging = false; pressAt = Qt.point(ev.x, ev.y) }
        onPositionChanged: ev => {
            if (!pressed || !tile.draggable || !(ev.buttons & Qt.LeftButton)) return
            const p = mapToItem(null, ev.x, ev.y)
            if (!dragging) {
                if (Math.hypot(ev.x - pressAt.x, ev.y - pressAt.y) < 8) return
                dragging = true
                const c = iconBox.mapToItem(null, iconBox.width / 2, iconBox.height / 2)
                tile.dragStart(p.x, p.y, p.x - c.x, p.y - c.y)
            }
            tile.dragMove(p.x, p.y)
        }
        onReleased: if (dragging) tile.dragEnd(false)
        onCanceled: if (dragging) { dragging = false; tile.dragEnd(true) }
        onClicked: ev => {
            if (dragging) { dragging = false; return }
            if (ev.button === Qt.RightButton) {
                tile.openContext()
            } else tile.activated(tile)
        }
        onPressAndHold: ev => {
            if (dragging) return
            tile.openContext()
        }
    }

    // the menu hangs above the icon at its resting (un-magnified) place: magnification eases away
    // as soon as the menu opens, and the menu must not be left floating where the big icon was
    function openContext() {
        const bottom = tile.mapToItem(null, 0, tile.height).y
        tile.context(tile.rowLeft + tile.slot - 30, bottom - tile.baseSize - 16)
    }
}
