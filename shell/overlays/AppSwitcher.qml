pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Wayland
import qs.config
import qs.services
import qs.widgets

// Alt+Tab: big icons on glass, the selected one on a grey tile with its name underneath.
PanelWindow {
    id: win
    required property ShellScreen modelData
    screen: modelData
    visible: Shell.switcherOpen && Quickshell.screens[0] === modelData
    anchors { top: true; bottom: true; left: true; right: true }
    exclusionMode: ExclusionMode.Ignore
    color: "transparent"
    WlrLayershell.namespace: "orchard-overlay"
    WlrLayershell.layer: WlrLayer.Overlay
    // Hyprland 0.57 suppresses a release bind on Alt once the ALT+Tab chord has fired, so the
    // switcher takes the keyboard while it is open and commits on the Alt release itself.
    // ALT+Tab / ALT+SHIFT+Tab still step through Hyprland's binds (they run before clients).
    WlrLayershell.keyboardFocus: visible ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
    mask: Region { item: panel }

    onVisibleChanged: if (visible) keys.forceActiveFocus()

    Item {
        id: keys
        focus: true
        Keys.onReleased: ev => {
            if (ev.key === Qt.Key_Alt || ev.key === Qt.Key_AltGr || !(ev.modifiers & Qt.AltModifier)) {
                ev.accepted = true
                Shell.switcherCommit()
            }
        }
        Keys.onPressed: ev => {
            ev.accepted = true
            if (ev.key === Qt.Key_Escape) Shell.switcherOpen = false
            else if (ev.key === Qt.Key_Return || ev.key === Qt.Key_Enter || ev.key === Qt.Key_Space) Shell.switcherCommit()
            else if (ev.key === Qt.Key_Right || ev.key === Qt.Key_Down) Shell.switcherStep(1)
            else if (ev.key === Qt.Key_Left || ev.key === Qt.Key_Up) Shell.switcherStep(-1)
        }
    }

    readonly property int icon: Math.min(110, Math.floor((width - 120) / Math.max(1, Shell.switcherApps.length) - 22))

    Popover {
        id: panel
        anchors.centerIn: parent
        width: row.implicitWidth + 28
        height: win.icon + 66
        radius: 30
        tint: Theme.menu
        Row {
            id: row
            x: 14; y: 14
            spacing: 6
            Repeater {
                model: Shell.switcherApps
                Item {
                    id: t
                    required property string modelData
                    required property int index
                    width: win.icon + 16; height: win.icon + 16
                    Rectangle {
                        anchors.fill: parent
                        radius: 18
                        color: Theme.dark ? Qt.rgba(1, 1, 1, 0.16) : Qt.rgba(0, 0, 0, 0.12)
                        visible: Shell.switcherIndex === t.index
                    }
                    Image {
                        anchors.centerIn: parent
                        width: win.icon; height: win.icon
                        source: Apps.iconFor(t.modelData)
                        sourceSize: Qt.size(256, 256)
                        mipmap: true
                    }
                    MouseArea {
                        anchors.fill: parent; hoverEnabled: true
                        onEntered: Shell.switcherIndex = t.index
                        onClicked: { Shell.switcherIndex = t.index; Shell.switcherCommit() }
                    }
                }
            }
        }
        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.bottom: parent.bottom; anchors.bottomMargin: 12
            text: Apps.nameFor(Shell.switcherApps[Shell.switcherIndex] || "")
            font.family: Theme.font; font.pixelSize: 13
            color: Theme.text
        }
    }
}
