pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Effects
import Quickshell
import Quickshell.Wayland
import qs.config
import qs.services
import qs.widgets

// Apps (Tahoe's Launchpad): full-screen glass, search on top, category pills, pages of
// icons with page dots; scroll / swipe / ← → between pages, type to search.
PanelWindow {
    id: win
    required property ShellScreen modelData
    screen: modelData
    visible: Shell.launchpadOpen && Quickshell.screens[0] === modelData
    anchors { top: true; bottom: true; left: true; right: true }
    exclusionMode: ExclusionMode.Ignore
    color: "transparent"
    WlrLayershell.namespace: "orchard-full"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: visible ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None

    property string category: "All"
    property int page: 0
    property int sel: -1
    readonly property var categories: [
        { n: "All", c: [] },
        { n: "Productivity", c: ["Office", "Development", "TextEditor", "IDE"] },
        { n: "Creativity", c: ["Graphics", "AudioVideo", "Audio", "Video", "Photography"] },
        { n: "Internet", c: ["Network", "WebBrowser", "Chat", "InstantMessaging", "Email"] },
        { n: "Games", c: ["Game"] },
        { n: "Utilities", c: ["Utility", "System", "Settings", "Accessories", "Monitor"] }
    ]
    readonly property string ql: search.text.trim().toLowerCase()
    readonly property var apps: {
        const cat = categories.find(x => x.n === category)
        return Apps.all.filter(e => {
            if (ql) return Apps.displayName(e).toLowerCase().includes(ql) || e.name.toLowerCase().includes(ql) || (e.genericName || "").toLowerCase().includes(ql)
                        || (e.keywords || []).some(k => k.toLowerCase().includes(ql))
            if (!cat || !cat.c.length) return true
            return (e.categories || []).some(c => cat.c.includes(c))
        }).sort((a, b) => Apps.displayName(a).localeCompare(Apps.displayName(b)))
    }
    readonly property int cols: Math.max(5, Math.min(8, Math.floor((width - 200) / 150)))
    readonly property int rows: Math.max(3, Math.min(5, Math.floor((height - 300) / 150)))
    readonly property int perPage: cols * rows
    readonly property int pages: Math.max(1, Math.ceil(apps.length / perPage))
    onAppsChanged: { page = 0; sel = ql ? 0 : -1 }

    property real t: 0
    onVisibleChanged: {
        if (visible) { search.text = ""; category = "All"; page = 0; t = 0; inAnim.restart(); search.forceActiveFocus() }
    }
    NumberAnimation { id: inAnim; target: win; property: "t"; to: 1; duration: 260; easing.type: Easing.OutCubic }
    NumberAnimation { id: outAnim; target: win; property: "t"; to: 0; duration: 180; easing.type: Easing.InQuad; onFinished: Shell.launchpadOpen = false }
    function close() { outAnim.restart() }
    function launch(e) { Apps.launch(e); close() }

    Rectangle { anchors.fill: parent; color: Qt.rgba(0.04, 0.05, 0.08, 0.32 * win.t) }
    MouseArea {
        anchors.fill: parent
        onClicked: win.close()
        onWheel: ev => {
            if (Math.abs(ev.angleDelta.y) + Math.abs(ev.angleDelta.x) < 30) return
            const d = (ev.angleDelta.y || -ev.angleDelta.x) < 0 ? 1 : -1
            if (!wheelCool.running) { win.page = Math.max(0, Math.min(win.pages - 1, win.page + d)); wheelCool.start() }
        }
    }
    Timer { id: wheelCool; interval: 380 }

    Item {
        anchors.fill: parent
        opacity: win.t
        scale: 1.06 - 0.06 * win.t

        // search
        Popover {
            id: searchBox
            anchors.horizontalCenter: parent.horizontalCenter
            y: 56
            width: 300; height: 36; radius: 18
            tint: Theme.dark ? Qt.rgba(1, 1, 1, 0.12) : Qt.rgba(1, 1, 1, 0.45)
            shadowStrength: 0.3
            MouseArea { anchors.fill: parent; onClicked: search.forceActiveFocus() }
            Glyph { id: sg; x: 12; anchors.verticalCenter: parent.verticalCenter; name: "magnifyingglass"; size: 14; color: Qt.rgba(1, 1, 1, 0.75) }
            TextInput {
                id: search
                anchors.left: sg.right; anchors.leftMargin: 8; anchors.right: parent.right; anchors.rightMargin: 12
                anchors.verticalCenter: parent.verticalCenter
                font.family: Theme.font; font.pixelSize: 14
                color: "white"
                clip: true
                Text { visible: !parent.text; text: "Search"; font: parent.font; color: Qt.rgba(1, 1, 1, 0.6) }
                Keys.onPressed: ev => {
                    if (ev.key === Qt.Key_Escape) { if (text) text = ""; else win.close(); ev.accepted = true }
                    else if (ev.key === Qt.Key_Right && !text) { win.page = Math.min(win.pages - 1, win.page + 1); ev.accepted = true }
                    else if (ev.key === Qt.Key_Left && !text) { win.page = Math.max(0, win.page - 1); ev.accepted = true }
                    else if (ev.key === Qt.Key_Right) { win.sel = Math.min(win.apps.length - 1, win.sel + 1); ev.accepted = true }
                    else if (ev.key === Qt.Key_Left) { win.sel = Math.max(0, win.sel - 1); ev.accepted = true }
                    else if (ev.key === Qt.Key_Down) { win.sel = Math.min(win.apps.length - 1, win.sel + win.cols); ev.accepted = true }
                    else if (ev.key === Qt.Key_Up) { win.sel = Math.max(0, win.sel - win.cols); ev.accepted = true }
                    else if ((ev.key === Qt.Key_Return || ev.key === Qt.Key_Enter) && win.sel >= 0) { win.launch(win.apps[win.sel]); ev.accepted = true }
                }
            }
        }

        // category pills
        Row {
            anchors.horizontalCenter: parent.horizontalCenter
            y: searchBox.y + 52
            spacing: 6
            visible: !win.ql
            Repeater {
                model: win.categories
                Rectangle {
                    id: pill
                    required property var modelData
                    width: pt.implicitWidth + 24; height: 28; radius: 14
                    color: win.category === modelData.n ? Qt.rgba(1, 1, 1, 0.85) : (pm.containsMouse ? Qt.rgba(1, 1, 1, 0.22) : Qt.rgba(1, 1, 1, 0.12))
                    Text {
                        id: pt; anchors.centerIn: parent
                        text: pill.modelData.n
                        font.family: Theme.font; font.pixelSize: 13; font.weight: Font.Medium
                        color: win.category === pill.modelData.n ? "black" : "white"
                    }
                    MouseArea { id: pm; anchors.fill: parent; hoverEnabled: true; onClicked: win.category = pill.modelData.n }
                }
            }
        }

        // pages
        Item {
            id: pagesView
            x: (win.width - win.cols * 150) / 2
            y: 190
            width: win.cols * 150
            height: win.rows * 150
            clip: false
            Row {
                x: -win.page * win.width
                Behavior on x { NumberAnimation { duration: 380; easing.type: Easing.OutCubic } }
                spacing: win.width - pagesView.width
                Repeater {
                    model: win.pages
                    Grid {
                        id: pg
                        required property int index
                        columns: win.cols
                        width: pagesView.width; height: pagesView.height
                        Repeater {
                            model: win.apps.slice(pg.index * win.perPage, (pg.index + 1) * win.perPage)
                            Item {
                                id: cell
                                required property var modelData
                                required property int index
                                readonly property int gi: pg.index * win.perPage + index
                                width: 150; height: 150
                                Rectangle {
                                    anchors.centerIn: iconImg
                                    width: 104; height: 104; radius: 24
                                    color: Qt.rgba(1, 1, 1, 0.18)
                                    visible: win.sel === cell.gi
                                }
                                Image {
                                    id: iconImg
                                    anchors.horizontalCenter: parent.horizontalCenter
                                    y: 14
                                    width: 88; height: 88
                                    source: Apps.entryIcon(cell.modelData)
                                    sourceSize: Qt.size(176, 176)
                                    mipmap: true
                                    asynchronous: true
                                    scale: cm.pressed ? 0.92 : 1
                                    Behavior on scale { NumberAnimation { duration: 90 } }
                                }
                                Text {
                                    anchors.horizontalCenter: parent.horizontalCenter
                                    y: 108
                                    width: 140
                                    horizontalAlignment: Text.AlignHCenter
                                    elide: Text.ElideRight
                                    text: Apps.displayName(cell.modelData)
                                    font.family: Theme.font; font.pixelSize: 13
                                    color: "white"
                                    layer.enabled: true
                                    layer.effect: MultiEffect { shadowEnabled: true; shadowBlur: 0.3; shadowColor: Qt.rgba(0, 0, 0, 0.55); shadowVerticalOffset: 1 }
                                }
                                MouseArea {
                                    id: cm
                                    anchors.fill: parent
                                    anchors.margins: 14
                                    hoverEnabled: true
                                    onClicked: win.launch(cell.modelData)
                                }
                            }
                        }
                    }
                }
            }
        }

        // page dots
        Row {
            anchors.horizontalCenter: parent.horizontalCenter
            y: pagesView.y + pagesView.height + 30
            spacing: 10
            visible: win.pages > 1
            Repeater {
                model: win.pages
                Rectangle {
                    required property int index
                    width: 8; height: 8; radius: 4
                    color: index === win.page ? "white" : Qt.rgba(1, 1, 1, 0.35)
                    MouseArea { anchors.fill: parent; anchors.margins: -6; onClicked: win.page = parent.index }
                }
            }
        }
    }
}
