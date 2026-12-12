pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Wayland
import qs.config
import qs.services
import qs.widgets

// Super+Shift+S: the screenshot toolbar at the bottom of the screen.
PanelWindow {
    id: win
    required property ShellScreen modelData
    screen: modelData
    visible: Shell.screenshotBarOpen && Quickshell.screens[0] === modelData
    anchors { top: true; bottom: true; left: true; right: true }
    exclusionMode: ExclusionMode.Ignore
    color: Qt.rgba(0, 0, 0, 0.12)
    WlrLayershell.namespace: "orchard-overlay"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: visible ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None

    property string mode: "region"
    property bool clipboard: false
    function capture() {
        Shell.screenshotBarOpen = false
        const args = [Shell.bin + "orchard", "screenshot", mode]
        if (clipboard) args.push("--clipboard")
        Quickshell.execDetached(["sh", "-c", "sleep 0.25; exec \"$@\"", "sh"].concat(args))
    }

    MouseArea { anchors.fill: parent; onClicked: Shell.screenshotBarOpen = false }
    Item {
        anchors.fill: parent
        focus: win.visible
        Keys.onPressed: ev => {
            if (ev.key === Qt.Key_Escape) Shell.screenshotBarOpen = false
            else if (ev.key === Qt.Key_Return || ev.key === Qt.Key_Enter) win.capture()
        }
    }

    Popover {
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.bottom: parent.bottom; anchors.bottomMargin: 110
        width: bar.implicitWidth + 16; height: 52
        radius: 16
        tint: Theme.menu
        MouseArea { anchors.fill: parent }
        Row {
            id: bar
            x: 8; anchors.verticalCenter: parent.verticalCenter
            spacing: 4
            component Btn: Rectangle {
                id: b
                property string glyph
                property bool on: false
                signal clicked()
                width: 40; height: 36; radius: 8
                color: on ? Theme.fillStrong : (bm.containsMouse ? Theme.fill : "transparent")
                Glyph { anchors.centerIn: parent; name: b.glyph; size: 20; color: Theme.text }
                MouseArea { id: bm; anchors.fill: parent; hoverEnabled: true; onClicked: b.clicked() }
            }
            Btn { glyph: "xmark"; onClicked: Shell.screenshotBarOpen = false }
            Rectangle { width: 1; height: 28; anchors.verticalCenter: parent.verticalCenter; color: Theme.separator }
            Btn { glyph: "display"; on: win.mode === "screen"; onClicked: win.mode = "screen" }
            Btn { glyph: "macwindow"; on: win.mode === "window"; onClicked: win.mode = "window" }
            Btn { glyph: "selection"; on: win.mode === "region"; onClicked: win.mode = "region" }
            Rectangle { width: 1; height: 28; anchors.verticalCenter: parent.verticalCenter; color: Theme.separator }
            Rectangle {
                width: optText.implicitWidth + 30; height: 36; radius: 8
                anchors.verticalCenter: parent.verticalCenter
                color: om.containsMouse ? Theme.fill : "transparent"
                Text { id: optText; anchors.centerIn: parent; text: win.clipboard ? "Clipboard ▾" : "Desktop ▾"; font.family: Theme.font; font.pixelSize: 13; color: Theme.text }
                MouseArea { id: om; anchors.fill: parent; hoverEnabled: true; onClicked: win.clipboard = !win.clipboard }
            }
            Rectangle {
                width: capText.implicitWidth + 28; height: 32; radius: 8
                anchors.verticalCenter: parent.verticalCenter
                color: Theme.accent
                Text { id: capText; anchors.centerIn: parent; text: "Capture"; font.family: Theme.font; font.pixelSize: 13; font.weight: Font.Medium; color: "white" }
                MouseArea { anchors.fill: parent; onClicked: win.capture() }
            }
        }
    }
}
