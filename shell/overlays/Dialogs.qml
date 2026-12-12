pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Effects
import Quickshell
import Quickshell.Wayland
import qs.config
import qs.services
import qs.widgets

// System alerts (Shut Down / Restart / Log Out / Empty Bin / switch desktop) and the
// Force Quit Applications window.
PanelWindow {
    id: win
    required property ShellScreen modelData
    screen: modelData
    visible: (Shell.dialog !== "" || Shell.forceQuitOpen) && Quickshell.screens[0] === modelData
    anchors { top: true; bottom: true; left: true; right: true }
    exclusionMode: ExclusionMode.Ignore
    color: Shell.dialog !== "" ? Qt.rgba(0, 0, 0, 0.18) : "transparent"
    WlrLayershell.namespace: "orchard-overlay"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: visible ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None

    readonly property var spec: ({
        shutdown:   { title: "Are you sure you want to shut down your computer now?", verb: "Shut Down", auto: "shut down", act: () => Shell.power("shutdown") },
        restart:    { title: "Are you sure you want to restart your computer now?", verb: "Restart", auto: "restart", act: () => Shell.power("restart") },
        logout:     { title: "Are you sure you want to quit all applications and log out now?", verb: "Log Out", auto: "log you out", act: () => Shell.power("logout") },
        emptytrash: { title: "Are you sure you want to permanently erase the items in the Bin?", body: "You can’t undo this action.", verb: "Empty Bin", act: () => Trash.empty() },
        "switch":   { title: "Switch to your " + Shell.otherRiceLabel + " desktop?", body: "Your windows stay open. You can come back to this desktop the same way.", verb: "Switch", act: () => Shell.switchRice() }
    })
    readonly property var cur: spec[Shell.dialog] || null
    property int left: 60
    onVisibleChanged: if (visible) { left = 60; keys.forceActiveFocus() }
    Timer {
        running: win.visible && win.cur !== null && !!win.cur.auto
        interval: 1000; repeat: true
        onTriggered: { win.left--; if (win.left <= 0) win.accept() }
    }
    function accept() { const c = cur; Shell.dialog = ""; if (c) c.act() }

    Item {
        id: keys
        anchors.fill: parent
        focus: win.visible
        Keys.onPressed: ev => {
            if (ev.key === Qt.Key_Escape) { Shell.dialog = ""; Shell.forceQuitOpen = false }
            else if ((ev.key === Qt.Key_Return || ev.key === Qt.Key_Enter) && win.cur) win.accept()
        }
    }
    MouseArea { anchors.fill: parent; onClicked: { if (Shell.forceQuitOpen) Shell.forceQuitOpen = false } }

    // ---- alert ----------------------------------------------------------------------------
    Popover {
        visible: win.cur !== null
        anchors.centerIn: parent
        width: 280
        height: alertCol.implicitHeight + 36
        radius: 24
        tint: Theme.menu
        MouseArea { anchors.fill: parent }
        Column {
            id: alertCol
            x: 18; y: 20
            width: parent.width - 36
            spacing: 10
            Image {
                anchors.horizontalCenter: parent.horizontalCenter
                width: 64; height: 64
                source: Apps.icon(Shell.dialog === "emptytrash" ? "user-trash-full" : "preferences-system")
                sourceSize: Qt.size(128, 128)
            }
            Text {
                width: parent.width
                horizontalAlignment: Text.AlignHCenter
                wrapMode: Text.Wrap
                text: win.cur ? win.cur.title : ""
                font.family: Theme.font; font.pixelSize: 13; font.weight: Font.Bold
                color: Theme.text
            }
            Text {
                width: parent.width
                horizontalAlignment: Text.AlignHCenter
                wrapMode: Text.Wrap
                text: !win.cur ? "" : win.cur.auto ? "If you do nothing, the computer will " + win.cur.auto + " automatically in " + win.left + " seconds." : (win.cur.body || "")
                font.family: Theme.font; font.pixelSize: 11
                color: Theme.text
            }
            Row {
                visible: !!(win.cur && win.cur.auto)
                anchors.horizontalCenter: parent.horizontalCenter
                spacing: 6
                Rectangle {
                    width: 14; height: 14; radius: 4
                    color: Theme.accent
                    Glyph { anchors.centerIn: parent; name: "checkmark"; size: 10; weight: 1.3; color: "white" }
                }
                Text { text: "Reopen windows when logging back in"; font.family: Theme.font; font.pixelSize: 11; color: Theme.text }
            }
            Item { width: 1; height: 2 }
            Row {
                width: parent.width
                spacing: 8
                Rectangle {
                    width: (parent.width - 8) / 2; height: 28; radius: 14
                    color: Theme.fillStrong
                    Text { anchors.centerIn: parent; text: "Cancel"; font.family: Theme.font; font.pixelSize: 13; color: Theme.text }
                    MouseArea { anchors.fill: parent; onClicked: Shell.dialog = "" }
                }
                Rectangle {
                    width: (parent.width - 8) / 2; height: 28; radius: 14
                    color: Shell.dialog === "emptytrash" ? Theme.red : Theme.accent
                    Text { anchors.centerIn: parent; text: win.cur ? win.cur.verb : ""; font.family: Theme.font; font.pixelSize: 13; font.weight: Font.Medium; color: "white" }
                    MouseArea { anchors.fill: parent; onClicked: win.accept() }
                }
            }
        }
    }

    // ---- Force Quit Applications ------------------------------------------------------------
    Popover {
        visible: Shell.forceQuitOpen
        anchors.centerIn: parent
        width: 380; height: 420
        radius: Theme.windowRadius
        tint: Theme.dark ? Qt.rgba(0.16, 0.16, 0.17, 0.92) : Qt.rgba(0.96, 0.96, 0.96, 0.94)
        MouseArea { anchors.fill: parent }
        property int pick: 0
        readonly property var apps: Wm.runningClasses
        id: fq
        TrafficLights { x: 14; y: 14; onCloseClicked: Shell.forceQuitOpen = false }
        Text {
            anchors.horizontalCenter: parent.horizontalCenter; y: 12
            text: "Force Quit Applications"
            font.family: Theme.font; font.pixelSize: 13; font.weight: Font.DemiBold; color: Theme.text
        }
        Text {
            x: 20; y: 44; width: parent.width - 40
            wrapMode: Text.Wrap
            text: "If an app doesn’t respond for a while, select its name and click Force Quit."
            font.family: Theme.font; font.pixelSize: 12; color: Theme.text
        }
        Rectangle {
            x: 20; y: 84; width: parent.width - 40; height: 270
            radius: 6
            color: Theme.dark ? "#1e1e1e" : "white"
            border.width: 1; border.color: Theme.controlBorder
            clip: true
            ListView {
                anchors.fill: parent; anchors.margins: 4
                model: fq.apps
                delegate: Rectangle {
                    id: fr
                    required property string modelData
                    required property int index
                    width: ListView.view.width; height: 26; radius: 5
                    color: fq.pick === index ? Theme.accent : "transparent"
                    Image {
                        x: 6; anchors.verticalCenter: parent.verticalCenter
                        width: 18; height: 18
                        source: Apps.iconFor(fr.modelData); sourceSize: Qt.size(36, 36)
                    }
                    Text {
                        x: 30; anchors.verticalCenter: parent.verticalCenter
                        text: Apps.nameFor(fr.modelData)
                        font.family: Theme.font; font.pixelSize: 13
                        color: fq.pick === fr.index ? "white" : Theme.text
                    }
                    MouseArea { anchors.fill: parent; onClicked: fq.pick = fr.index }
                }
            }
        }
        Text {
            x: 20; y: 366
            text: "You can open this window by pressing Ctrl+Shift+Esc."
            font.family: Theme.font; font.pixelSize: 11; color: Theme.textSecondary
        }
        Rectangle {
            anchors.right: parent.right; anchors.rightMargin: 20; y: 382
            width: 96; height: 26; radius: 13
            color: Theme.accent
            Text { anchors.centerIn: parent; text: "Force Quit"; font.family: Theme.font; font.pixelSize: 13; color: "white" }
            MouseArea {
                anchors.fill: parent
                onClicked: {
                    const cls = fq.apps[fq.pick]
                    if (!cls) return
                    for (const w of Wm.windowsOf(cls)) Wm.forceQuit(w)
                }
            }
        }
    }
}
