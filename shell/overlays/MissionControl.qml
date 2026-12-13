pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Effects
import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland
import qs.config
import qs.services
import qs.widgets

// Mission Control (Super+Tab / F3 / four fingers up): every window of the current Space spread out
// as live previews, the Spaces bar on top (click to switch, + to add, drop a window on a
// Space to move it). App Exposé (four fingers down) shows one app's windows.
PanelWindow {
    id: win
    required property ShellScreen modelData
    screen: modelData
    readonly property var mon: Hyprland.monitorFor(modelData)
    visible: Shell.missionOpen
    anchors { top: true; bottom: true; left: true; right: true }
    exclusionMode: ExclusionMode.Ignore
    color: "transparent"
    WlrLayershell.namespace: "orchard-full"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: visible && Shell.mainScreen === modelData ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None

    readonly property int wsId: mon && mon.activeWorkspace ? mon.activeWorkspace.id : 1
    readonly property var wins: Wm.clients.filter(c =>
        Shell.exposeApp ? c["class"] === Shell.exposeApp && !Wm.isMinimized(c)
                        : c.workspace.id === wsId && c.monitor === (mon ? mon.id : 0))
    readonly property var spaces: {
        const ids = Wm.workspaces.filter(w => !mon || w.monitorID === mon.id).map(w => w.id)
        if (!ids.includes(wsId)) ids.push(wsId)
        return ids.sort((a, b) => a - b)
    }

    property real t: 0            // 0 = windows where they are, 1 = spread out
    onVisibleChanged: { if (visible) { t = 0; anim.restart(); keys.forceActiveFocus() } }
    NumberAnimation { id: anim; target: win; property: "t"; to: 1; duration: 320; easing.type: Easing.OutCubic }
    function close(then) {
        out.then = then || null
        out.restart()
    }
    NumberAnimation {
        id: out; target: win; property: "t"; to: 0; duration: 220; easing.type: Easing.InOutQuad
        property var then: null
        onFinished: { Shell.missionOpen = false; Shell.exposeApp = ""; if (then) then() }
    }

    Rectangle {
        anchors.fill: parent
        color: Qt.rgba(0.05, 0.06, 0.1, 0.38 * win.t)
    }
    MouseArea { anchors.fill: parent; onClicked: win.close(null) }
    Item {
        id: keys
        focus: true
        Keys.onPressed: ev => { if (ev.key === Qt.Key_Escape || ev.key === Qt.Key_Up && (ev.modifiers & Qt.ControlModifier)) win.close(null) }
    }

    // ---- Spaces bar ---------------------------------------------------------------------
    Row {
        id: spacesBar
        visible: !Shell.exposeApp
        anchors.horizontalCenter: parent.horizontalCenter
        y: 14 - (1 - win.t) * 40
        opacity: win.t
        spacing: 14
        Repeater {
            model: win.spaces
            Column {
                id: sp
                required property int modelData
                spacing: 6
                readonly property bool current: modelData === win.wsId
                Rectangle {
                    id: thumb
                    width: 168; height: Math.round(168 * win.height / win.width)
                    radius: 8
                    color: "black"
                    border.width: sp.current ? 3 : (dropArea.containsDrag ? 3 : 0)
                    border.color: dropArea.containsDrag ? "white" : Theme.accent
                    clip: true
                    Image {
                        anchors.fill: parent; anchors.margins: parent.border.width
                        source: Theme.wallpaperUrl
                        sourceSize: Qt.size(336, 220)
                        fillMode: Image.PreserveAspectCrop
                    }
                    // miniature windows
                    Repeater {
                        model: Wm.clients.filter(c => c.workspace.id === sp.modelData)
                        Rectangle {
                            required property var modelData
                            readonly property real sx: thumb.width / win.width
                            x: (modelData.at[0] - (win.mon ? win.mon.x : 0)) * sx
                            y: (modelData.at[1] - (win.mon ? win.mon.y : 0)) * sx
                            width: modelData.size[0] * sx; height: modelData.size[1] * sx
                            radius: 3
                            color: Theme.dark ? Qt.rgba(0.2, 0.2, 0.22, 0.95) : Qt.rgba(0.97, 0.97, 0.97, 0.95)
                            border.width: 0.5; border.color: Qt.rgba(0, 0, 0, 0.3)
                            Image {
                                anchors.centerIn: parent
                                width: Math.min(parent.width, parent.height) * 0.5; height: width
                                source: Apps.iconFor(parent.modelData["class"]); sourceSize: Qt.size(64, 64)
                            }
                        }
                    }
                    DropArea {
                        id: dropArea
                        anchors.fill: parent
                        onDropped: drop => {
                            const c = drop.source ? drop.source.client : null
                            if (c) Wm.moveToWorkspace(c, sp.modelData)
                        }
                    }
                    MouseArea {
                        anchors.fill: parent
                        acceptedButtons: Qt.LeftButton | Qt.MiddleButton
                        onClicked: ev => {
                            if (ev.button === Qt.MiddleButton) return
                            const id = sp.modelData
                            win.close(() => Wm.workspace(id))
                        }
                    }
                }
                Text {
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: "Desktop " + (win.spaces.indexOf(sp.modelData) + 1)
                    font.family: Theme.font; font.pixelSize: 12; font.weight: sp.current ? Font.DemiBold : Font.Normal
                    color: "white"
                    layer.enabled: true
                    layer.effect: MultiEffect { shadowEnabled: true; shadowBlur: 0.3; shadowColor: Qt.rgba(0, 0, 0, 0.6) }
                }
            }
        }
        // + new Space
        Rectangle {
            width: 52; height: Math.round(168 * win.height / win.width)
            radius: 8
            color: addM.containsMouse ? Qt.rgba(1, 1, 1, 0.3) : Qt.rgba(1, 1, 1, 0.16)
            Glyph { anchors.centerIn: parent; name: "plus"; size: 22; color: "white" }
            MouseArea {
                id: addM; anchors.fill: parent; hoverEnabled: true
                onClicked: {
                    const next = Math.max(...win.spaces) + 1
                    Hyprland.dispatch("hl.dsp.focus({ workspace = " + JSON.stringify(String(next)) + " })")
                    Hyprland.dispatch("hl.dsp.focus({ workspace = " + JSON.stringify(String(win.wsId)) + " })")
                    Wm.refresh()
                }
            }
        }
    }

    // ---- window spread --------------------------------------------------------------------
    Item {
        id: area
        x: 60
        y: Shell.exposeApp ? 60 : spacesBar.y + 168 * win.height / win.width + 60
        width: win.width - 120
        height: win.height - y - 60

        // choose the grid (rows × cols) that makes the previews largest
        readonly property var layout: {
            const n = win.wins.length
            if (!n) return { cols: 1, rows: 1, cw: width, ch: height }
            let best = null
            for (let rows = 1; rows <= n; rows++) {
                const cols = Math.ceil(n / rows)
                const cw = width / cols, ch = height / rows
                let s = Infinity
                for (const c of win.wins) s = Math.min(s, (cw - 30) / c.size[0], (ch - 50) / c.size[1])
                if (!best || s > best.s) best = { rows: rows, cols: cols, cw: cw, ch: ch, s: Math.min(s, 1) }
            }
            return best
        }

        Repeater {
            // no tiles while closed: each tile streams its window (ScreencopyView live), and the
            // client list is rebuilt on every focus change, so hidden tiles re-captured every window
            // on every click (Hyprland reports each as a screencast)
            model: win.visible ? win.wins : []
            Item {
                id: tile
                required property var modelData
                required property int index
                readonly property var client: modelData
                readonly property var toplevel: Hyprland.toplevels.values.find(t => ("0x" + t.address) === modelData.address || t.address === modelData.address) ?? null
                readonly property int col: index % area.layout.cols
                readonly property int row: Math.floor(index / area.layout.cols)
                readonly property int inRow: Math.min(area.layout.cols, win.wins.length - row * area.layout.cols)
                readonly property real sw: modelData.size[0] * area.layout.s
                readonly property real sh: modelData.size[1] * area.layout.s
                // spread position
                readonly property real gx: area.x + (area.width - inRow * area.layout.cw) / 2 + col * area.layout.cw + (area.layout.cw - sw) / 2
                readonly property real gy: area.y + row * area.layout.ch + (area.layout.ch - sh) / 2
                // real position on screen
                readonly property real rx: modelData.at[0] - (win.mon ? win.mon.x : 0)
                readonly property real ry: modelData.at[1] - (win.mon ? win.mon.y : 0)
                parent: win.contentItem
                x: dragging ? x : rx + (gx - rx) * win.t
                y: dragging ? y : ry + (gy - ry) * win.t
                width: modelData.size[0] + (sw - modelData.size[0]) * win.t
                height: modelData.size[1] + (sh - modelData.size[1]) * win.t
                property bool dragging: mouse.drag.active
                Drag.active: dragging
                Drag.hotSpot.x: width / 2
                Drag.hotSpot.y: height / 2
                z: dragging ? 10 : 1

                Rectangle {
                    anchors.fill: parent
                    anchors.margins: -4
                    radius: 14
                    color: "transparent"
                    border.width: 4
                    border.color: Theme.accent
                    visible: mouse.containsMouse && !tile.dragging
                }
                ScreencopyView {
                    id: shot
                    anchors.fill: parent
                    captureSource: tile.toplevel ? tile.toplevel.wayland : null
                    live: true
                    layer.enabled: true
                    layer.effect: MultiEffect {
                        maskEnabled: true
                        maskSource: roundMask
                        shadowEnabled: true; shadowBlur: 0.6; shadowColor: Qt.rgba(0, 0, 0, 0.4); shadowVerticalOffset: 6
                    }
                }
                Item {
                    id: roundMask
                    anchors.fill: parent
                    visible: false
                    layer.enabled: true
                    Rectangle { anchors.fill: parent; radius: 12 * Math.max(0.5, area.layout.s) }
                }
                Image {
                    visible: !shot.hasContent
                    anchors.centerIn: parent
                    width: Math.min(96, parent.width * 0.4); height: width
                    source: Apps.iconFor(tile.modelData["class"]); sourceSize: Qt.size(192, 192)
                }
                // label under the window on hover (Tahoe shows app icon + title)
                Row {
                    visible: win.t > 0.95 && (mouse.containsMouse || Shell.exposeApp)
                    anchors.horizontalCenter: parent.horizontalCenter
                    anchors.top: parent.bottom; anchors.topMargin: 8
                    spacing: 6
                    Image { width: 18; height: 18; source: Apps.iconFor(tile.modelData["class"]); sourceSize: Qt.size(36, 36); anchors.verticalCenter: parent.verticalCenter }
                    Rectangle {
                        width: Math.min(260, tl.implicitWidth + 14); height: 22; radius: 11
                        color: Qt.rgba(0, 0, 0, 0.45)
                        Text {
                            id: tl
                            anchors.centerIn: parent
                            width: Math.min(246, implicitWidth)
                            elide: Text.ElideRight
                            text: tile.modelData.title || Apps.nameFor(tile.modelData["class"])
                            font.family: Theme.font; font.pixelSize: 12; color: "white"
                        }
                    }
                }
                MouseArea {
                    id: mouse
                    anchors.fill: parent
                    hoverEnabled: true
                    drag.target: tile
                    onReleased: {
                        if (tile.dragging) { tile.Drag.drop(); Wm.refresh() }
                    }
                    onClicked: { const c = tile.modelData; win.close(() => Wm.focusWindow(c)) }
                }
            }
        }

        Text {
            visible: win.wins.length === 0
            anchors.centerIn: parent
            text: Shell.exposeApp ? "No Windows" : ""
            font.family: Theme.fontDisplay; font.pixelSize: 22; color: Qt.rgba(1, 1, 1, 0.7)
        }
    }
}
