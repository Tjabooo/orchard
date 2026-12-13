pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Effects
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Hyprland
import qs.config
import qs.services
import qs.widgets

// The Dock: Finder · pinned apps · running apps | minimised windows · Downloads · Bin.
PanelWindow {
    id: dock
    required property ShellScreen modelData
    screen: modelData
    readonly property bool primary: Shell.mainScreen === modelData

    readonly property int size: Settings.s.dockSize
    readonly property int pad: Math.round(size * 0.12)
    readonly property int dockH: size + pad * 2
    readonly property int margin: 4
    readonly property bool magnify: Settings.s.dockMagnify
    readonly property real maxScale: Math.max(1, Settings.s.dockMagnifySize / size)
    readonly property bool autohide: Settings.s.dockAutohide
    property bool revealed: !autohide || hoverArea.containsMouse || dragIndex >= 0 || Shell.popup === "ctx" && Shell.popupScreen === modelData

    visible: primary && !Shell.missionOpen && !Shell.launchpadOpen && !remapping
    anchors { bottom: true; left: true; right: true }
    implicitHeight: dockH + margin + (magnify ? Math.ceil(size * (maxScale - 1)) : 0) + 40
    exclusiveZone: autohide ? 0 : dockH + margin
    exclusionMode: ExclusionMode.Normal
    color: "transparent"
    WlrLayershell.namespace: "orchard-dock"
    // over a fullscreen game only while you're tabbed out of it
    readonly property bool overGame: Wm.fullscreenBehind(modelData)
    WlrLayershell.layer: overGame ? WlrLayer.Overlay : WlrLayer.Top
    // a mapped layer surface keeps its layer, so remap to move it
    property bool remapping: false
    onOverGameChanged: { remapping = true; remapTimer.restart() }
    Timer { id: remapTimer; interval: 30; onTriggered: dock.remapping = false }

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
    readonly property real baseRowW: (itemModel.count + minModel.count + 2) * tileW + 17
    readonly property real baseW: baseRowW + pad * 2
    readonly property real baseLeft: (width - baseW) / 2 + pad          // row start, in window coords
    readonly property real baseMouse: hoverArea.mx - baseLeft
    function slotOf(i) { return i * tileW + tileW / 2 + (i >= itemModel.count ? 17 : 0) }
    property real magAmount: magnify && hovering && dragIndex < 0 ? 1 : 0
    Behavior on magAmount { NumberAnimation { duration: 160; easing.type: Easing.OutCubic } }

    // ---- model --------------------------------------------------------------------------
    readonly property var defaultPins: {
        const ids = ["orchard:finder", "orchard:launchpad"]
        for (const id of [Apps.defaultBrowser, "org.gnome.Nautilus.never", "orchard:terminal", "code", "dev.zed.Zed", "obsidian",
                          "discord", "vesktop", "spotify", "spotify-launcher", "org.gnome.TextEditor", "org.kde.kate"]) {
            if (!id || ids.includes(id)) continue
            if (id.startsWith("orchard:") || Apps.byId(id)) ids.push(id)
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
        const de = Apps.byId(id)
        return !!de && !!de.startupClass && de.startupClass.toLowerCase() === cls.toLowerCase()
    }
    function computeItems() {
        const out = []
        const used = []
        for (const id of pins) {
            const classes = Wm.runningClasses.filter(c => classMatches(id, c))
            classes.forEach(c => used.push(c))
            out.push({ uid: "pin:" + id, appId: id, cls: classes[0] || "", pinned: true })
        }
        for (const c of Wm.runningClasses) {
            if (used.includes(c)) continue
            const e = Apps.entryFor(c)
            out.push({ uid: "run:" + c, appId: e ? e.id : c, cls: c, pinned: false })
        }
        return out
    }
    // Plain JS view of the model ({ id, cls, pinned }) for the menus and drag logic.
    property var items: []
    // The tiles come from ListModels that are patched in place (move / insert / remove), so a
    // client-list refresh (every title change) no longer rebuilds every tile: bounce, press,
    // hover and drag state survive, and new tiles can grow in.
    function syncModel(model, want, fields) {
        for (let i = 0; i < want.length; i++) {
            const w = want[i]
            let j = -1
            for (let k = i; k < model.count; k++) if (model.get(k).uid === w.uid) { j = k; break }
            if (j < 0) { model.insert(i, w); continue }
            if (j !== i) model.move(j, i, 1)
            const cur = model.get(i)
            for (const f of fields) if (cur[f] !== w[f]) model.setProperty(i, f, w[f])
        }
        if (model.count > want.length) model.remove(want.length, model.count - want.length)
    }
    function sync() {
        const want = computeItems()
        syncModel(itemModel, want, ["appId", "cls", "pinned"])
        const plain = want.map(w => ({ id: w.appId, cls: w.cls, pinned: w.pinned }))
        if (JSON.stringify(plain) !== JSON.stringify(items)) items = plain
        syncModel(minModel, Wm.clients.filter(c => Wm.isMinimized(c)).map(c => ({ uid: c.address })), [])
    }
    ListModel { id: itemModel }
    ListModel { id: minModel }
    onPinsChanged: sync()
    Connections {
        target: Wm
        function onClientsChanged() {
            dock.sync()
            // drop minimise snapshots of windows that are gone
            if (!dock.primary) return
            for (const a of Object.keys(Shell.minShots))
                if (!Wm.clients.some(c => c.address === a)) Shell.dropMinShot(a)
        }
    }

    // Bin pop: something landed in it (not the folder model's first load)
    property int trashSeen: -1
    Timer { id: trashArm; interval: 2500; running: true; onTriggered: dock.trashSeen = Trash.count }
    Connections {
        target: Trash
        function onCountChanged() {
            if (dock.trashSeen >= 0 && Trash.count > dock.trashSeen) binTile.pop()
            if (dock.trashSeen >= 0) dock.trashSeen = Trash.count
        }
    }

    function iconOf(it) {
        if (it.id === "orchard:finder") return Apps.icon("file-manager")
        if (it.id === "orchard:launchpad") return Apps.icon("view-app-grid")
        if (it.id === "orchard:settings") return Apps.icon("preferences-system")
        if (it.id === "orchard:terminal") return Apps.icon("utilities-terminal")
        if (it.cls) return Apps.iconFor(it.cls)
        const e = Apps.byId(it.id)
        return e ? Apps.entryIcon(e) : Apps.icon(it.id)
    }
    function nameOf(it) {
        if (it.id === "orchard:finder") return "Finder"
        if (it.id === "orchard:launchpad") return "Apps"
        if (it.id === "orchard:settings") return "System Settings"
        if (it.id === "orchard:terminal") return "Terminal"
        if (it.cls) return Apps.nameFor(it.cls)
        const e = Apps.byId(it.id)
        return e ? e.name : it.id
    }
    function open(it, tile) {
        if (it.cls && Wm.activateApp(it.cls)) return
        tile.bounce()
        if (it.id === "orchard:finder") Apps.openFinder(Settings.home)
        else if (it.id === "orchard:terminal") Wm.exec(Shell.bin + "orchard-term")
        else if (it.id === "orchard:launchpad") { tile.stopBounce(); Shell.toggleLaunchpad() }
        else if (it.id === "orchard:settings") { tile.stopBounce(); Shell.openSettings("") }
        else Apps.launch(Apps.byId(it.id))
    }
    function pin(id, on) {
        let p = pins.slice()
        if (on && !p.includes(id)) p.splice(p.length - 1, 0, id)
        if (!on) p = p.filter(x => x !== id)
        Settings.s.dockPinned = p
    }
    // where minimised windows fly to (screen coordinates): restore = the window's own tile,
    // minimise = the slot its tile is about to take (end of the minimised group, after the row
    // re-centres around the new tile)
    Component.onCompleted: { Shell.docks[modelData.name] = dock; sync() }
    function minTarget(address, restore) {
        const top = dock.modelData.height - dock.height
        const hiddenY = dock.modelData.height
        if (restore) {
            for (let i = 0; i < minRep.count; i++) {
                const t = minRep.itemAt(i)
                if (t && t.key === address) {
                    const c = t.iconCentre()
                    return { x: c.x, y: dock.revealed ? top + c.y : hiddenY, w: c.w }
                }
            }
        }
        const p = divider.mapToItem(null, divider.width / 2, divider.height / 2)
        const n = itemModel.count + minModel.count
        return { x: baseLeft + slotOf(n) - (restore ? 0 : tileW / 2), y: dock.revealed ? top + p.y : hiddenY, w: dock.size }
    }

    IpcHandler {
        target: "dock"
        enabled: dock.primary
        // restore a minimised window as if its Dock tile was clicked
        function restore(address: string): void {
            const c = Wm.clients.find(w => w.address === address)
            if (c) Wm.unminimize(c)
        }
    }

    // ---- drag to reorder / drag out to remove ------------------------------------------------
    property int dragIndex: -1
    property int dragTarget: -1
    property bool dragOut: false
    property bool ghostReady: false      // the overlay has had a frame to draw the ghost: hide the tile
    property bool shiftAnim: true
    property real grabDX: 0
    property real grabDY: 0
    property string dragIcon: ""
    function fixedId(id) { return id === "orchard:finder" || id === "orchard:launchpad" }
    function movable(i) { const it = items[i]; return !!it && it.pinned && !fixedId(it.id) }
    function shiftFor(i) {
        if (dragIndex < 0 || dragOut || i === dragIndex) return 0
        if (i > dragIndex && i <= dragTarget) return -tileW
        if (i < dragIndex && i >= dragTarget) return tileW
        return 0
    }
    function toScreen(x, y) { return { x: x, y: dock.modelData.height - dock.height + y } }
    function setGhost(x, y, mode) {
        const p = toScreen(x, y)
        const it = items[dragIndex]
        Shell.dockDrag = { screen: dock.modelData.name, icon: dragIcon, size: dock.size, x: p.x, y: p.y, mode: mode,
                           out: dragOut && !!it && !it.cls }
    }
    function dragStart(i, x, y, dx, dy) {
        if (!movable(i)) return
        Shell.closePopup()
        dragIndex = i; dragTarget = i; dragOut = false
        grabDX = dx; grabDY = dy
        dragIcon = iconOf(items[i])
        ghostTimer.restart()
        dragMove(x, y)
    }
    function dragMove(x, y) {
        if (dragIndex < 0) return
        const shelfTop = dock.height - dock.dockH - dock.margin
        if (!dragOut && y < shelfTop - dock.size) dragOut = true
        else if (dragOut && y > shelfTop - dock.size * 0.5) dragOut = false
        if (!dragOut) {
            let lo = dragIndex, hi = dragIndex          // the run of movable pins around it
            while (movable(lo - 1)) lo--
            while (movable(hi + 1)) hi++
            const bx = x - grabDX - baseLeft
            dragTarget = Math.max(lo, Math.min(hi, Math.round((bx - tileW / 2) / tileW)))
        }
        setGhost(x - grabDX, y - grabDY, "drag")
    }
    function dragEnd(cancel) {
        if (dragIndex < 0) return
        const it = items[dragIndex]
        if (dragOut && !cancel) {
            const d = Shell.dockDrag
            Shell.dockDrag = Object.assign({}, d, { mode: it.cls ? "fade" : "poof" })
            const id = it.id
            Qt.callLater(() => { dock.endDrag(); dock.pin(id, false) })   // not inside the tile's own handler
            return
        }
        if (cancel) { dragOut = false; dragTarget = dragIndex }
        // settle into the gap, then commit the new order
        const p = divider.mapToItem(null, 0, divider.height / 2)
        setGhost(baseLeft + slotOf(dragTarget), p.y, "settle")
        settleTimer.restart()
    }
    function endDrag() {
        ghostTimer.stop()
        dragIndex = -1; dragTarget = -1; dragOut = false; ghostReady = false
    }
    Timer { id: ghostTimer; interval: 40; onTriggered: dock.ghostReady = true }
    Timer {
        id: settleTimer
        interval: 180
        onTriggered: {
            const from = dock.dragIndex, to = dock.dragTarget
            dock.shiftAnim = false                // the model move puts tiles where the shifts had them
            if (from >= 0 && to >= 0 && from !== to) {
                const p = Array.from(dock.pins)
                const m = p.splice(from, 1)[0]
                p.splice(to, 0, m)
                Settings.s.dockPinned = p
            }
            dock.endDrag()
            Qt.callLater(() => dock.shiftAnim = true)
            clearGhost.restart()                  // tile is back: drop the ghost a frame later
        }
    }
    Timer { id: clearGhost; interval: 40; onTriggered: if (Shell.dockDrag && Shell.dockDrag.mode === "settle") Shell.dockDrag = null }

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
        // App items, like a Mac app's own Dock menu: "New Window" opens another instance of a
        // running app, then the .desktop file's own actions (New Private Window, ...).
        const entry = special ? null : Apps.byId(it.id)
        const acts = entry && entry.actions ? Array.from(entry.actions) : []
        const app = []
        if (it.cls && it.id === "orchard:terminal")
            app.push({ text: "New Window", action: () => Wm.exec(Shell.bin + "orchard-term") })
        else if (it.cls && entry && !acts.some(a => /^new (os )?window$/i.test(a.name)))
            app.push({ text: "New Window", action: () => Apps.launch(entry) })
        for (const a of acts)
            app.push({ text: a.name, action: () => Wm.exec(a.command.map(x => "'" + String(x).replace(/'/g, "'\\''") + "'").join(" ")) })
        if (app.length) { for (const x of app) m.push(x); m.push({ sep: true }) }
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
            m.push({ text: "Open", action: () => Apps.launch(Apps.byId(it.id)) })
        } else if (it.id === "orchard:finder") {
            m.push({ text: "New Finder Window", action: () => Apps.openFinder(Settings.home) })
        }
        dock.ctx(x, y, m)
    }

    // ---- view ---------------------------------------------------------------------------
    // A passive HoverHandler, not a MouseArea: the tiles' own MouseAreas took the hover, so the
    // pointer was only tracked over the Dock's background, never over an icon.
    HoverHandler {
        id: hoverArea
        readonly property bool containsMouse: hovered
        readonly property real mx: hovered ? point.position.x : -1000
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
                id: itemRep
                model: itemModel
                DockTile {
                    id: t
                    required property string uid
                    required property string appId
                    required property string cls
                    required property bool pinned
                    required property int index
                    readonly property var entry: ({ id: appId, cls: cls, pinned: pinned })
                    key: uid
                    item: entry
                    iconSource: dock.iconOf(entry)
                    label: dock.nameOf(entry)
                    running: cls !== ""
                    baseSize: dock.size
                rowLeft: dock.baseLeft
                    magnify: dock.magnify
                    maxScale: dock.maxScale
                    mouseX: dock.baseMouse
                    slot: dock.slotOf(index)
                    amount: dock.magAmount
                    draggable: pinned && !dock.fixedId(appId)
                    held: dock.dragIndex >= 0
                    ghosted: dock.dragIndex === index && dock.ghostReady
                    collapsed: dock.dragIndex === index && dock.dragOut
                    shift: dock.shiftFor(index)
                    shiftAnim: dock.shiftAnim
                    onActivated: tile => dock.open(entry, tile)
                    onContext: (x, y) => dock.contextFor(entry, x, y)
                    onDragStart: (x, y, dx, dy) => dock.dragStart(index, x, y, dx, dy)
                    onDragMove: (x, y) => dock.dragMove(x, y)
                    onDragEnd: cancel => dock.dragEnd(cancel)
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
                id: minRep
                model: minModel
                DockTile {
                    required property string uid
                    required property int index
                    readonly property var win: Wm.clients.find(c => c.address === uid) ?? null
                    readonly property string winClass: win ? win["class"] : ""
                    key: uid
                    item: ({ id: "min:" + uid, cls: winClass })
                    iconSource: Apps.iconFor(winClass)
                    thumbSource: Shell.minShot(uid)
                    label: win ? win.title : ""
                    running: false
                    minimizedWindow: true
                    baseSize: dock.size
                rowLeft: dock.baseLeft
                    magnify: dock.magnify
                    maxScale: dock.maxScale
                    mouseX: dock.baseMouse
                    slot: dock.slotOf(itemModel.count + index)
                    amount: dock.magAmount
                    held: dock.dragIndex >= 0
                    // the minimise / restore effect is drawing this window right now
                    ghosted: !!Shell.minFx && Shell.minFx.address === uid
                    onActivated: Wm.unminimize(win)
                    onContext: (x, y) => dock.ctx(x, y, [
                        { text: "Open", action: () => Wm.unminimize(win) },
                        { text: "Close", action: () => Wm.closeWindow(win) }])
                }
            }

            DockTile {
                item: ({ id: "orchard:downloads", cls: "" })
                iconSource: Apps.icon("folder-download")
                label: "Downloads"
                baseSize: dock.size
                rowLeft: dock.baseLeft
                magnify: dock.magnify
                maxScale: dock.maxScale
                mouseX: dock.baseMouse
                slot: dock.slotOf(itemModel.count + minModel.count)
                held: dock.dragIndex >= 0
                amount: dock.magAmount
                onActivated: Apps.openFinder(Settings.home + "/Downloads")
                onContext: (x, y) => dock.ctx(x, y, [
                    { text: "Open “Downloads”", action: () => Apps.openFinder(Settings.home + "/Downloads") },
                    { sep: true },
                    { text: "Remove from Dock", enabled: false }])
            }
            DockTile {
                id: binTile
                item: ({ id: "orchard:trash", cls: "" })
                iconSource: Apps.icon(Trash.full ? "user-trash-full" : "user-trash")
                label: "Bin"
                baseSize: dock.size
                rowLeft: dock.baseLeft
                magnify: dock.magnify
                maxScale: dock.maxScale
                mouseX: dock.baseMouse
                slot: dock.slotOf(itemModel.count + minModel.count + 1)
                held: dock.dragIndex >= 0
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
