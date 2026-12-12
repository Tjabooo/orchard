pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Wayland
import qs.config
import qs.services
import qs.widgets

// Tahoe's volume / brightness HUD: a small glass module under the menu bar, top right.
PanelWindow {
    id: win
    required property ShellScreen modelData
    screen: modelData
    property bool shown: false
    visible: shown && Quickshell.screens[0] === modelData
    anchors { top: true; right: true }
    exclusionMode: ExclusionMode.Ignore
    implicitWidth: 320
    implicitHeight: 90
    color: "transparent"
    WlrLayershell.namespace: "orchard-banner"
    WlrLayershell.layer: WlrLayer.Overlay
    mask: Region {}

    Connections {
        target: Shell
        function onOsdSerialChanged() { win.shown = true; hide.restart() }
    }
    Timer { id: hide; interval: 1600; onTriggered: win.shown = false }

    readonly property bool vol: Shell.osd === "volume"
    Popover {
        x: 8; y: Theme.barHeight + 6
        width: 296; height: 62
        radius: 20
        tint: Theme.menu
        Text {
            x: 16; y: 9
            text: win.vol ? "Sound" : "Display"
            font.family: Theme.font; font.pixelSize: 13; font.weight: Font.DemiBold
            color: Theme.text
        }
        MacSlider {
            x: 16; y: 30; width: parent.width - 32
            trackHeight: 20
            glyph: win.vol ? Sys.volumeIcon : "sun.max"
            value: win.vol ? (Sys.muted ? 0 : Sys.volume) : Sys.brightness
            onMoved: v => { if (win.vol) Sys.setVolume(v); else Sys.setBrightness(v); hide.restart() }
        }
    }
}
