pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Wayland
import qs.config
import qs.services
import qs.widgets

// The floating thumbnail after a screenshot: bottom right for a few seconds; click to mark it up,
// swipe it right to dismiss.
PanelWindow {
    id: win
    required property ShellScreen modelData
    screen: modelData
    property bool shown: false
    visible: shown && Quickshell.screens[0] === modelData
    anchors { bottom: true; right: true }
    exclusionMode: ExclusionMode.Ignore
    implicitWidth: 260
    implicitHeight: 200
    color: "transparent"
    WlrLayershell.namespace: "orchard-banner"
    WlrLayershell.layer: WlrLayer.Overlay
    mask: Region { item: card }

    Connections {
        target: Shell
        function onShotSerialChanged() {
            if (!Settings.s.screenshotThumbnail) return
            img.source = ""
            img.source = "file://" + Shell.shot
            card.x = 260
            win.shown = true
            slideIn.restart()
            hide.restart()
        }
    }
    Timer { id: hide; interval: 5000; onTriggered: win.shown = false }
    NumberAnimation { id: slideIn; target: card; property: "x"; to: 260 - card.width - 16; duration: 280; easing.type: Easing.OutCubic }

    Rectangle {
        id: card
        y: 200 - height - 16
        width: 200
        height: img.status === Image.Ready ? Math.min(160, width * img.implicitHeight / Math.max(1, img.implicitWidth)) : 120
        radius: 10
        color: "white"
        border.width: 1
        border.color: Qt.rgba(0, 0, 0, 0.2)
        clip: true
        Image {
            id: img
            anchors.fill: parent
            anchors.margins: 3
            fillMode: Image.PreserveAspectCrop
            sourceSize: Qt.size(400, 400)
            asynchronous: true
        }
        MouseArea {
            anchors.fill: parent
            drag.target: card
            drag.axis: Drag.XAxis
            onReleased: if (card.x > 120) win.shown = false; else slideIn.restart()
            onClicked: {
                win.shown = false
                Quickshell.execDetached(["sh", "-c", "command -v satty >/dev/null && exec satty -f \"$1\" --output-filename \"$1\" || exec xdg-open \"$1\"", "sh", Shell.shot])
            }
        }
    }
}
