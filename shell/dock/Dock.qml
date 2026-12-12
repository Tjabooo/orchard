pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Effects
import Quickshell
import Quickshell.Wayland
import qs.config
import qs.services
import qs.widgets

// The Dock: Finder · pinned apps · running apps | minimised windows · Downloads · Bin.
PanelWindow {
    id: dock
    required property ShellScreen modelData
    screen: modelData
    readonly property bool primary: Quickshell.screens[0] === modelData

    readonly property int size: Settings.s.dockSize
    readonly property int pad: Math.round(size * 0.12)
    readonly property int dockH: size + pad * 2
    readonly property int margin: 4
    readonly property bool magnify: Settings.s.dockMagnify
    readonly property real maxScale: Math.max(1, Settings.s.dockMagnifySize / size)
    readonly property bool autohide: Settings.s.dockAutohide
    property bool revealed: !autohide || hoverArea.containsMouse || Shell.popup === "ctx" && Shell.popupScreen === modelData

    visible: primary && !Shell.missionOpen && !Shell.launchpadOpen
    anchors { bottom: true; left: true; right: true }
    implicitHeight: dockH + margin + (magnify ? Math.ceil(size * (maxScale - 1)) : 0) + 40
    exclusiveZone: autohide ? 0 : dockH + margin
    exclusionMode: ExclusionMode.Normal
    color: "transparent"
    WlrLayershell.namespace: "orchard-dock"
    WlrLayershell.layer: WlrLayer.Top

    mask: Region { item: revealed ? hitRect : hotStrip }
    Item { id: hotStrip; anchors.bottom: parent.bottom; width: parent.width; height: 2 }
    // Input area. While the pointer is in, it's the largest the magnified Dock can get, so the
    // Dock growing never pushes the pointer out (which used to make it flicker in and out).
    readonly property bool hovering: hoverArea.containsMouse
    Item {
        id: hitRect
        readonly property real grow: dock.magnify && dock.hovering ? dock.size * (dock.maxScale - 1) : 0
        x: Math.max(0, dock.baseLeft - dock.pad - grow * 2.2)
        width: Math.min(dock.width - x, dock.baseW + grow * 4.4)
        y: dock.height - dock.dockH - dock.margin - grow
        height: dock.height - y
    }

    // un-magnified layout: tile = size + 4 wide, divider 17
    readonly property int tileW: size + 4
    readonly property real baseRowW: (items.length + minimized.length + 2) * tileW + 17
    readonly property real baseW: baseRowW + pad * 2
    readonly property real baseLeft: (width - baseW) / 2 + pad          // row start, in window coords
    readonly property real baseMouse: hoverArea.mx - baseLeft
    function slotOf(i) { return i * tileW + tileW / 2 + (i >= items.length ? 17 : 0) }
    property real magAmount: magnify && hovering ? 1 : 0
    Behavior on magAmount { NumberAnimation { duration: 160; easing.type: Easing.OutCubic } }

    // ---- model --------------------------------------------------------------------------
    readonly property var defaultPins: {
        const ids = ["orchard:finder", "orchard:launchpad"]
        for (const id of [Apps.defaultBrowser, "org.gnome.Nautilus.never", "orchard:terminal", "code", "dev.zed.Zed", "obsidian",
                          "discord", "vesktop", "spotify", "spotify-launcher", "org.gnome.TextEditor", "org.kde.kate"]) {
            if (!id || ids.includes(id)) continue
            if (id.startsWith("orchard:") || DesktopEntries.byId(id)) ids.push(id)
        }
        ids.push("orchard:settings")
        return ids
    }
    readonly property var pins: Settings.s.dockPinned.length ? Settings.s.dockPinned : defaultPins

    function classMatches(id, cls) {
        if (id === "orchard:finder") return Apps.isFinder(cls)
        if (id === "orchard:terminal") return Apps.isTerminal(cls)
        if (id.startsWith("orchard:")) return false
        const e = Apps.entryFor(cls)
        if (e && e.id === id) return true
        const de = DesktopEntries.byId(id)
        return !!de && !!de.startupClass && de.startupClass.toLowerCase() === cls.toLowerCase()
    }
    readonly property var items: {
        const out = []
        const used = []
        for (const id of pins) {
            const classes = Wm.runningClasses.filter(c => classMatches(id, c))
            classes.forEach(c => used.push(c))
            out.push({ id: id, cls: classes[0] || "", pinned: true })
        }
        for (const c of Wm.runningClasses) {
            if (used.includes(c)) continue
            const e = Apps.entryFor(c)
            out.push({ id: e ? e.id : c, cls: c, pinned: false })
        }
        return out
    }
    readonly property var minimized: Wm.clients.filter(c => Wm.isMinimized(c))

    function iconOf(it) {
        if (it.id === "orchard:finder") return Apps.icon("file-manager")
        if (it.id === "orchard:launchpad") return Apps.icon("view-app-grid")
        if (it.id === "orchard:settings") return Apps.icon("preferences-system")
        if (it.id === "orchard:terminal") return Apps.icon("utilities-terminal")
        if (it.cls) return Apps.iconFor(it.cls)
        const e = DesktopEntries.byId(it.id)
        return e ? Apps.entryIcon(e) : Apps.icon(it.id)
    }
    function nameOf(it) {
        if (it.id === "orchard:finder") return "Finder"
        if (it.id === "orchard:launchpad") return "Apps"
        if (it.id === "orchard:settings") return "System Settings"
        if (it.id === "orchard:terminal") return "Terminal"
        if (it.cls) return Apps.nameFor(it.cls)
        const e = DesktopEntries.byId(it.id)
        return e ? e.name : it.id
    }
    function open(it, tile) {
        if (it.cls && Wm.activateApp(it.cls)) return
        tile.bounce()
        if (it.id === "orchard:finder") Apps.openFinder(Settings.home)
        else if (it.id === "orchard:terminal") Wm.exec(Shell.bin + "orchard-term")
        else if (it.id === "orchard:launchpad") { tile.stopBounce(); Shell.toggleLaunchpad() }
        else if (it.id === "orchard:settings") { tile.stopBounce(); Shell.openSettings("") }
        else Apps.launch(DesktopEntries.byId(it.id))
    }
    function pin(id, on) {
        let p = pins.slice()
        if (on && !p.includes(id)) p.splice(p.length - 1, 0, id)
        if (!on) p = p.filter(x => x !== id)
        Settings.s.dockPinned = p
    }
    // where minimised windows fly to: just right of the divider, in screen coordinates
    Component.onCompleted: Shell.docks[modelData.name] = dock
    function minTarget() {
        const p = divider.mapToItem(null, divider.width + dock.size / 2, divider.height / 2)
        const top = dock.modelData.height - dock.height
        return { x: p.x, y: dock.revealed ? top + p.y : dock.modelData.height, w: dock.size }
    }
    // tile coordinates are in this (bottom-anchored) window; menus open above the icon
    function ctx(x, y, items) { Shell.contextMenu(dock.modelData, x, dock.modelData.height - dock.height + y, items, true) }
    function contextFor(it, x, y) {
        const m = []
        if (it.cls) {
            for (const w of Wm.windowsOf(it.cls))
                m.push({ text: w.title || nameOf(it), checked: w.address === Wm.activeAddress, dot: Wm.isMinimized(w), action: () => Wm.focusWindow(w) })
            if (m.length) m.push({ sep: true })
        }
        const special = it.id.startsWith("orchard:")
        m.push({ text: "Options", submenu: [
            { text: it.pinned ? "Remove from Dock" : "Keep in Dock", enabled: it.id !== "orchard:finder", action: () => dock.pin(it.id, !it.pinned) },
            { text: "Open at Login", enabled: false },
            { text: "Show in Finder", enabled: !special, action: () => Apps.openFinder("/usr/share/applications") }
        ] })
        m.push({ sep: true })
        if (it.cls) {
            m.push({ text: "Show All Windows", action: () => { Shell.exposeApp = it.cls; Shell.toggleMission() } })
            m.push({ text: "Hide", action: () => Wm.hideApp(it.cls) })
            if (it.id !== "orchard:finder") m.push({ text: "Quit", action: () => Wm.quitApp(it.cls) })
        } else if (!special) {
            m.push({ text: "Open", action: () => Apps.launch(DesktopEntries.byId(it.id)) })
        } else if (it.id === "orchard:finder") {
            m.push({ text: "New Finder Window", action: () => Apps.openFinder(Settings.home) })
        }
        dock.ctx(x, y, m)
    }

    // ---- view ---------------------------------------------------------------------------
    MouseArea {
        id: hoverArea
        anchors.fill: parent
        hoverEnabled: true
        acceptedButtons: Qt.NoButton
        property real mx: -1000
        onPositionChanged: ev => mx = ev.x
        onExited: mx = -1000
    }

    Item {
        id: shelf
        readonly property real baseW: row.implicitWidth + dock.pad * 2
        width: baseW
        height: dock.dockH
        x: (dock.width - width) / 2
        y: dock.height - height - dock.margin + (dock.revealed ? 0 : dock.dockH + dock.margin + 4)
        Behavior on y { NumberAnimation { duration: 260; easing.type: Easing.OutCubic } }

        RectangularShadow {
            anchors.fill: glass
            radius: glass.radius
            blur: 24; spread: -6; offset.y: 6
            color: Qt.rgba(0, 0, 0, Theme.dark ? 0.35 : 0.14)
        }
        Rectangle {
            id: glass
            anchors.fill: parent
            radius: Math.round(dock.dockH * 0.36)
            color: Theme.dock
            border.width: 1
            border.color: Theme.dark ? Qt.rgba(1, 1, 1, 0.14) : Qt.rgba(1, 1, 1, 0.5)
            Rectangle {
                anchors.fill: parent; anchors.margins: -1
                radius: parent.radius + 1
                color: "transparent"
                border.width: 1
                border.color: Qt.rgba(0, 0, 0, Theme.dark ? 0.5 : 0.1)
            }
        }

        Row {
            id: row
            x: dock.pad
            anchors.bottom: parent.bottom
            anchors.bottomMargin: dock.pad
            spacing: 0

            Repeater {
                model: dock.items
                DockTile {
                    required property var modelData
                    item: modelData
                    iconSource: dock.iconOf(modelData)
                    label: dock.nameOf(modelData)
                    running: modelData.cls !== ""
                    baseSize: dock.size
                    magnify: dock.magnify
                    maxScale: dock.maxScale
                    required property int index
                    mouseX: dock.baseMouse
                    slot: dock.slotOf(index)
                    amount: dock.magAmount
                    onActivated: tile => dock.open(modelData, tile)
                    onContext: (x, y) => dock.contextFor(modelData, x, y)
                }
            }

            // divider
            Item {
                id: divider
                width: 17; height: dock.size
                Rectangle {
                    anchors.centerIn: parent
                    width: 1; height: dock.size * 0.78
                    color: Theme.dark ? Qt.rgba(1, 1, 1, 0.22) : Qt.rgba(0, 0, 0, 0.16)
                }
            }

            Repeater {
                model: dock.minimized
                DockTile {
                    required property var modelData
                    item: ({ id: "min:" + modelData.address, cls: modelData["class"] })
                    iconSource: Apps.iconFor(modelData["class"])
                    label: modelData.title
                    running: false
                    minimizedWindow: true
                    baseSize: dock.size
                    magnify: dock.magnify
                    maxScale: dock.maxScale
                    required property int index
                    mouseX: dock.baseMouse
                    slot: dock.slotOf(dock.items.length + index)
                    amount: dock.magAmount
                    onActivated: Wm.unminimize(modelData)
                    onContext: (x, y) => dock.ctx(x, y, [
                        { text: "Open", action: () => Wm.unminimize(modelData) },
                        { text: "Close", action: () => Wm.closeWindow(modelData) }])
                }
            }

            DockTile {
                item: ({ id: "orchard:downloads", cls: "" })
                iconSource: Apps.icon("folder-download")
                label: "Downloads"
                baseSize: dock.size
                magnify: dock.magnify
                maxScale: dock.maxScale
                mouseX: dock.baseMouse
                slot: dock.slotOf(dock.items.length + dock.minimized.length)
                amount: dock.magAmount
                onActivated: Apps.openFinder(Settings.home + "/Downloads")
                onContext: (x, y) => dock.ctx(x, y, [
                    { text: "Open “Downloads”", action: () => Apps.openFinder(Settings.home + "/Downloads") },
                    { sep: true },
                    { text: "Remove from Dock", enabled: false }])
            }
            DockTile {
                item: ({ id: "orchard:trash", cls: "" })
                iconSource: Apps.icon(Trash.full ? "user-trash-full" : "user-trash")
                label: "Bin"
                baseSize: dock.size
                magnify: dock.magnify
                maxScale: dock.maxScale
                mouseX: dock.baseMouse
                slot: dock.slotOf(dock.items.length + dock.minimized.length + 1)
                amount: dock.magAmount
                onActivated: Apps.openFinder("trash:///")
                onContext: (x, y) => dock.ctx(x, y, [
                    { text: "Open", action: () => Apps.openFinder("trash:///") },
                    { sep: true },
                    { text: "Empty Bin", enabled: Trash.full, action: () => Shell.confirm("emptytrash") }])
            }
        }
    }
}
