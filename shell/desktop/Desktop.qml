pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Effects
import Qt.labs.folderlistmodel
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import qs.config
import qs.services
import qs.widgets

// Wallpaper + desktop: the Tahoe day/night wallpaper, files on ~/Desktop as icons (grid from the
// right edge, freely arranged and remembered), rubber-band selection, Delete → Bin, right-click menus.
PanelWindow {
    id: desk
    required property ShellScreen modelData
    screen: modelData
    anchors { top: true; bottom: true; left: true; right: true }
    exclusionMode: ExclusionMode.Ignore
    WlrLayershell.layer: WlrLayer.Background
    WlrLayershell.namespace: "orchard-desktop"
    // keyboard only while icons are selected, and only after a click on the desktop (on-demand):
    // Delete / Esc / Ctrl+A. Never takes focus from apps on its own.
    WlrLayershell.keyboardFocus: desk.selCount > 0 && Settings.s.desktopIcons ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.None
    color: "black"

    readonly property string wpDir: Settings.dataDir + "/wallpapers/"
    readonly property string wallpaper: Theme.wallpaperUrl

    // crossfade between wallpapers
    property bool flip: false
    Image {
        id: imgA
        anchors.fill: parent
        fillMode: Image.PreserveAspectCrop
        sourceSize: Qt.size(desk.width * 2, desk.height * 2)
        asynchronous: true
        opacity: desk.flip ? 0 : 1
        Behavior on opacity { NumberAnimation { duration: 700; easing.type: Easing.InOutQuad } }
    }
    Image {
        id: imgB
        anchors.fill: parent
        fillMode: Image.PreserveAspectCrop
        sourceSize: Qt.size(desk.width * 2, desk.height * 2)
        asynchronous: true
        opacity: desk.flip ? 1 : 0
        Behavior on opacity { NumberAnimation { duration: 700; easing.type: Easing.InOutQuad } }
    }
    onWallpaperChanged: {
        const target = flip ? imgA : imgB
        // the hidden image may already hold this picture (dark -> light -> dark): then no
        // status change fires, so flip to it here
        if (target.source == wallpaper && target.status === Image.Ready) { flip = !flip; sampler.go() }
        else target.source = wallpaper
    }
    Component.onCompleted: { imgA.source = wallpaper; sampler.go() }
    Connections {
        target: imgA
        function onStatusChanged() { if (imgA.status === Image.Ready && imgA.source == desk.wallpaper) { desk.flip = false; sampler.go() } }
    }
    Connections {
        target: imgB
        function onStatusChanged() { if (imgB.status === Image.Ready && imgB.source == desk.wallpaper) { desk.flip = true; sampler.go() } }
    }

    // how bright the strip under the menu bar is -> dark or light menu bar text
    Canvas {
        id: sampler
        width: 48; height: 4
        visible: false
        property string src: ""
        function go() {
            if (Shell.mainScreen !== desk.modelData) return
            src = desk.wallpaper
            loadImage(src)
            requestPaint()
        }
        onImageLoaded: requestPaint()
        onPaint: {
            if (!src || !isImageLoaded(src)) return
            const c = getContext("2d")
            c.drawImage(src, 0, 0, 48, 4)
            const d = c.getImageData(0, 0, 48, 1).data
            let sum = 0
            for (let i = 0; i < d.length; i += 4) sum += 0.2126 * d[i] + 0.7152 * d[i + 1] + 0.0722 * d[i + 2]
            Theme.wallpaperTopLuma = sum / (d.length / 4) / 255
        }
    }


    // ---- desktop icons --------------------------------------------------------------------
    FolderListModel {
        id: files
        folder: "file://" + Settings.home + "/Desktop"
        showDirsFirst: true
        showHidden: false
        sortField: FolderListModel.Name
        onCountChanged: desk.pruneSelection()
    }

    function iconFor(name, isDir) {
        if (isDir) return Quickshell.iconPath("folder", true)
        const ext = name.split(".").pop().toLowerCase()
        const map = {
            pdf: "application-pdf", txt: "text-x-generic", md: "text-markdown", zip: "package-x-generic",
            gz: "package-x-generic", xz: "package-x-generic", tar: "package-x-generic", mp4: "video-x-generic",
            mkv: "video-x-generic", webm: "video-x-generic", mov: "video-x-generic", mp3: "audio-x-generic",
            flac: "audio-x-generic", ogg: "audio-x-generic", wav: "audio-x-generic", sh: "text-x-script",
            py: "text-x-python", js: "text-x-javascript", html: "text-html", json: "text-x-generic",
            desktop: "application-x-executable", iso: "application-x-cd-image", deb: "package-x-generic"
        }
        return Quickshell.iconPath(map[ext] || "text-x-generic", true)
    }
    function isImage(name) { return /\.(png|jpe?g|gif|webp|bmp|svg)$/i.test(name) }

    // ---- grid: slot (col, row), col 0 = rightmost column, filled top to bottom ----------------
    readonly property int cellW: 92
    readonly property int cellH: 100
    readonly property int pitchX: 98
    readonly property int pitchY: 104
    readonly property int gridTop: Theme.barHeight + 12
    readonly property int rows: Math.max(1, Math.floor((height - Theme.barHeight - 110) / pitchY))
    readonly property int cols: Math.max(1, Math.floor((width - 14) / pitchX))
    function slotX(c) { return width - 14 - cellW - c * pitchX }
    function slotY(r) { return gridTop + r * pitchY }

    // saved slots by file name, shared by every screen: ~/.local/state/orchard/desktop-icons.json
    property var positions: ({})
    property bool posReady: false
    FileView {
        id: posFile
        path: Settings.stateDir + "/desktop-icons.json"
        watchChanges: true
        printErrors: false
        onFileChanged: reload()
        onLoaded: {
            try { const p = JSON.parse(text() || "{}"); if (p && typeof p === "object") desk.positions = p } catch (e) {}
            desk.posReady = true
        }
        onLoadFailed: desk.posReady = true
    }
    function savePositions(p) {
        const keep = {}
        for (let i = 0; i < files.count; i++) {
            const n = files.get(i, "fileName")
            if (p[n]) keep[n] = p[n]
        }
        positions = keep
        posFile.setText(JSON.stringify(keep, null, 1) + "\n")
    }

    // saved icons keep their slot; the rest fill the free slots in name order
    readonly property var layout: {
        const n = files.count, p = positions, R = rows, C = cols
        const out = {}, taken = {}, rest = []
        for (let i = 0; i < n; i++) {
            const name = files.get(i, "fileName")
            const s = p[name]
            if (s && s[0] >= 0 && s[0] < C && s[1] >= 0 && s[1] < R && !taken[s[0] + "," + s[1]]) {
                out[name] = [s[0], s[1]]
                taken[s[0] + "," + s[1]] = true
            } else rest.push(name)
        }
        let k = 0
        for (const name of rest) {
            while (taken[Math.floor(k / R) + "," + (k % R)]) k++
            out[name] = [Math.floor(k / R), k % R]
            k++
        }
        return out
    }

    // ---- selection (file paths) --------------------------------------------------------------
    property var selection: ({})
    readonly property int selCount: Object.keys(selection).length
    function selectOnly(path) { const s = {}; s[path] = true; selection = s }
    function addSel(path) { const s = Object.assign({}, selection); s[path] = true; selection = s }
    function toggleSel(path) { const s = Object.assign({}, selection); if (s[path]) delete s[path]; else s[path] = true; selection = s }
    function clearSel() { if (selCount) selection = {} }
    function selectAll() { const s = {}; for (let i = 0; i < files.count; i++) s[files.get(i, "filePath")] = true; selection = s }
    function selectedPaths() {
        const out = []
        for (let i = 0; i < files.count; i++) { const f = files.get(i, "filePath"); if (selection[f]) out.push(f) }
        return out
    }
    function pruneSelection() {
        if (!selCount) return
        const s = {}
        let changed = false
        for (const f in selection) {
            if (files.indexOf("file://" + f) >= 0) s[f] = true
            else changed = true
        }
        if (changed) selection = s
    }

    // ---- dragging ------------------------------------------------------------------------------
    property bool dragging: false
    property real dragDx: 0
    property real dragDy: 0
    property bool animOn: false          // x/y Behaviors: only for drops / spring-backs, never while following the pointer
    property bool dropOk: true
    Timer { id: animOff; interval: 420; onTriggered: desk.animOn = false }

    function drop() {
        const moved = {}, targets = {}, others = {}
        let ok = Math.abs(dragDx) + Math.abs(dragDy) > 0
        const L = layout
        for (let i = 0; i < icons.count; i++) {
            const it = icons.itemAt(i)
            if (!it) continue
            const s = L[it.fileName] || [0, 0]
            if (it.sel) moved[it.fileName] = s
            else others[s[0] + "," + s[1]] = true
        }
        for (const name in moved) {
            const s = moved[name]
            const c = Math.round((width - 14 - cellW - (slotX(s[0]) + dragDx)) / pitchX)
            const r = Math.round((slotY(s[1]) + dragDy - gridTop) / pitchY)
            if (c < 0 || c >= cols || r < 0 || r >= rows || others[c + "," + r]) ok = false
            targets[name] = [c, r]
        }
        dropOk = ok
        animOn = true
        animOff.restart()
        dragging = false
        dragDx = 0
        dragDy = 0
        if (!ok) return
        // freeze the whole arrangement so auto-placed icons don't reflow around the moved ones
        const p = {}
        for (const name in L) p[name] = L[name]
        for (const name in targets) p[name] = targets[name]
        savePositions(p)
    }
    function cancelDrag() {
        if (!dragging) return
        dropOk = false
        animOn = true
        animOff.restart()
        dragging = false
        dragDx = 0
        dragDy = 0
    }
    function cleanUp() {
        animOn = true
        dropOk = true
        animOff.restart()
        savePositions({})
    }

    // ---- Bin --------------------------------------------------------------------------------
    // where the Dock's Bin tile is on this screen (desktop coordinates), else a bottom-right guess
    function findBin(item, depth) {
        if (!item || depth > 12) return null
        if (item.label === "Bin" && item.item && item.item.id === "orchard:trash") return item
        const kids = item.children || []
        for (let i = 0; i < kids.length; i++) {
            const hit = findBin(kids[i], depth + 1)
            if (hit) return hit
        }
        return null
    }
    function binTarget() {
        const d = Shell.docks ? Shell.docks[modelData.name] : null
        if (d && d.visible && d.contentItem) {
            const tile = findBin(d.contentItem, 0)
            if (tile) {
                const p = tile.mapToItem(null, tile.width / 2, tile.height / 2)
                return { x: p.x, y: d.revealed === false ? height + 30 : height - d.height + p.y }
            }
        }
        return { x: width * 0.68, y: height - 40 }
    }
    property var pendingTrash: []
    function binSelected() {
        if (dragging) cancelDrag()
        const paths = selectedPaths()
        if (!paths.length) return
        const t = binTarget()
        for (let i = 0; i < icons.count; i++) {
            const it = icons.itemAt(i)
            if (it && it.sel) it.flyTo(t.x, t.y)
        }
        pendingTrash = paths
        selection = {}
        trashTimer.restart()
    }
    Timer {
        id: trashTimer
        interval: 320
        onTriggered: {
            Quickshell.execDetached(["gio", "trash"].concat(desk.pendingTrash))
            Shell.sound("trash")
            desk.pendingTrash = []
            unflyTimer.restart()
        }
    }
    // anything still here after trashing failed (permissions, gone already): bring it back
    Timer {
        id: unflyTimer
        interval: 2500
        onTriggered: { for (let i = 0; i < icons.count; i++) { const it = icons.itemAt(i); if (it) it.unfly() } }
    }
    function openSelected() { for (const f of selectedPaths()) Quickshell.execDetached(["xdg-open", f]) }

    // ---- keyboard (only reaches us while the layer has on-demand focus) ------------------------
    Item {
        id: keys
        focus: true
        Keys.onPressed: ev => {
            const ctrl = (ev.modifiers & Qt.ControlModifier) !== 0
            if (ev.key === Qt.Key_Escape) { if (desk.dragging) desk.cancelDrag(); else desk.clearSel(); ev.accepted = true }
            else if (ev.key === Qt.Key_Delete || (ctrl && ev.key === Qt.Key_Backspace)) { desk.binSelected(); ev.accepted = true }
            else if (ctrl && ev.key === Qt.Key_A) { desk.selectAll(); ev.accepted = true }
        }
    }

    // ---- empty desktop: rubber band + menu -------------------------------------------------------
    property bool banding: false
    property real bx0: 0
    property real by0: 0
    property real bx1: 0
    property real by1: 0
    property var bandBase: ({})
    function updateBand() {
        const x0 = Math.min(bx0, bx1), x1 = Math.max(bx0, bx1)
        const y0 = Math.min(by0, by1), y1 = Math.max(by0, by1)
        const s = Object.assign({}, bandBase)
        for (let i = 0; i < icons.count; i++) {
            const it = icons.itemAt(i)
            if (it && it.hits(x0, y0, x1, y1)) s[it.filePath] = true
        }
        // only reassign when it changed: every delegate rebinds on a new selection object
        const a = Object.keys(s), b = Object.keys(selection)
        if (a.length !== b.length || a.some(k => !selection[k])) selection = s
    }

    MouseArea {
        anchors.fill: parent
        acceptedButtons: Qt.LeftButton | Qt.RightButton
        onPressed: ev => {
            Shell.closePopup()
            if (ev.button === Qt.RightButton) {
                desk.clearSel()
                Shell.contextMenu(desk.modelData, ev.x, ev.y, [
                    { text: "New Folder", action: () => Quickshell.execDetached(["sh", "-c", "d=\"$HOME/Desktop/untitled folder\"; n=\"$d\"; i=2; while [ -e \"$n\" ]; do n=\"$d $i\"; i=$((i+1)); done; mkdir -p \"$n\""]) },
                    { sep: true },
                    { text: "Get Info", enabled: false },
                    { text: "Change Wallpaper…", action: () => Shell.openSettings("wallpaper") },
                    { text: "Edit Widgets…", enabled: false },
                    { sep: true },
                    { text: "Use Stacks", enabled: false },
                    { text: "Sort By", submenu: [{ text: "Name", checked: true, action: () => desk.cleanUp() }, { text: "Kind", enabled: false }, { text: "Date Modified", enabled: false }] },
                    { text: "Clean Up", enabled: false },
                    { text: "Show View Options", enabled: false },
                    { sep: true },
                    { text: "Open in Terminal", action: () => Apps.openTerminal() }
                ])
                return
            }
            const add = (ev.modifiers & (Qt.ControlModifier | Qt.ShiftModifier)) !== 0
            desk.bandBase = add ? Object.assign({}, desk.selection) : {}
            if (!add) desk.clearSel()
            desk.bx0 = desk.bx1 = ev.x
            desk.by0 = desk.by1 = ev.y
            desk.banding = Settings.s.desktopIcons
        }
        onPositionChanged: ev => {
            if (!desk.banding) return
            desk.bx1 = Math.max(0, Math.min(desk.width, ev.x))
            desk.by1 = Math.max(0, Math.min(desk.height, ev.y))
            desk.updateBand()
        }
        onReleased: desk.banding = false
        onCanceled: desk.banding = false
    }

    Item {
        id: iconLayer
        anchors.fill: parent
        visible: Settings.s.desktopIcons && desk.posReady

        Repeater {
            id: icons
            model: files
            Item {
                id: ic
                required property int index
                required property string fileName
                required property string filePath
                required property bool fileIsDir
                width: desk.cellW; height: desk.cellH
                readonly property bool sel: desk.selection[filePath] === true
                readonly property var slot: desk.layout[fileName] || [Math.floor(index / desk.rows), index % desk.rows]
                readonly property bool lifted: desk.dragging && sel
                x: desk.slotX(slot[0]) + (lifted ? desk.dragDx : 0)
                y: desk.slotY(slot[1]) + (lifted ? desk.dragDy : 0)
                z: lifted || flying ? 10 : 0
                Behavior on x { enabled: desk.animOn; NumberAnimation { duration: desk.dropOk ? 220 : 340; easing.type: desk.dropOk ? Easing.OutCubic : Easing.OutBack; easing.overshoot: 1.1 } }
                Behavior on y { enabled: desk.animOn; NumberAnimation { duration: desk.dropOk ? 220 : 340; easing.type: desk.dropOk ? Easing.OutCubic : Easing.OutBack; easing.overshoot: 1.1 } }

                // band hit test: the icon tile + the label, like Finder (not the whole cell)
                function hits(x0, y0, x1, y1) {
                    const ix = x + 12, iy = y + 2
                    if (x1 >= ix && x0 <= ix + 68 && y1 >= iy && y0 <= iy + 68) return true
                    const lx = x + (width - labelBox.width) / 2, ly = y + labelBox.y
                    return x1 >= lx && x0 <= lx + labelBox.width && y1 >= ly && y0 <= ly + labelBox.height
                }

                // shrink + fade into the Dock's Bin
                property bool flying: false
                function flyTo(tx, ty) {
                    flying = true
                    flyX.to = tx - (x + width / 2)
                    flyY.to = ty - (y + 36)
                    binAnim.restart()
                }
                function unfly() {
                    if (!flying) return
                    binAnim.stop()
                    flying = false
                    shift.x = 0; shift.y = 0; shrink.xScale = 1; shrink.yScale = 1; body.opacity = 1
                }
                ParallelAnimation {
                    id: binAnim
                    NumberAnimation { id: flyX; target: shift; property: "x"; duration: 320; easing.type: Easing.InCubic }
                    NumberAnimation { id: flyY; target: shift; property: "y"; duration: 320; easing.type: Easing.InQuad }
                    NumberAnimation { target: shrink; property: "xScale"; to: 0.12; duration: 320; easing.type: Easing.InQuad }
                    NumberAnimation { target: shrink; property: "yScale"; to: 0.12; duration: 320; easing.type: Easing.InQuad }
                    NumberAnimation { target: body; property: "opacity"; to: 0; duration: 320; easing.type: Easing.InQuart }
                }

                Item {
                    id: body
                    anchors.fill: parent
                    opacity: ic.lifted ? 0.8 : 1
                    transform: [
                        Scale { id: shrink; origin.x: ic.width / 2; origin.y: 36 },
                        Translate { id: shift }
                    ]
                    Rectangle {
                        anchors.horizontalCenter: parent.horizontalCenter
                        y: 2; width: 68; height: 68; radius: 6
                        color: Qt.rgba(0, 0, 0, 0.22)
                        border.width: 1; border.color: Qt.rgba(1, 1, 1, 0.35)
                        visible: ic.sel
                    }
                    Image {
                        anchors.horizontalCenter: parent.horizontalCenter
                        y: 6; width: 60; height: 60
                        fillMode: Image.PreserveAspectFit
                        asynchronous: true
                        sourceSize: Qt.size(128, 128)
                        source: desk.isImage(ic.fileName) ? "file://" + ic.filePath : desk.iconFor(ic.fileName, ic.fileIsDir)
                    }
                    Rectangle {
                        id: labelBox
                        anchors.horizontalCenter: parent.horizontalCenter
                        y: 72
                        width: Math.min(parent.width, label.implicitWidth + 8); height: label.height + 2
                        radius: 4
                        color: ic.sel ? Theme.accent : "transparent"
                        Text {
                            id: label
                            anchors.centerIn: parent
                            width: Math.min(88, implicitWidth)
                            text: ic.fileName
                            horizontalAlignment: Text.AlignHCenter
                            wrapMode: Text.WrapAnywhere
                            maximumLineCount: 2
                            elide: Text.ElideMiddle
                            font.family: Theme.font; font.pixelSize: 12; font.weight: Font.Medium
                            color: "white"
                            layer.enabled: !ic.sel
                            layer.effect: MultiEffect { shadowEnabled: true; shadowBlur: 0.3; shadowColor: Qt.rgba(0, 0, 0, 0.8); shadowVerticalOffset: 1 }
                        }
                    }
                }

                MouseArea {
                    anchors.fill: parent
                    enabled: !ic.flying
                    acceptedButtons: Qt.LeftButton | Qt.RightButton
                    property real px: 0
                    property real py: 0
                    property bool modClick: false
                    onPressed: ev => {
                        Shell.closePopup()
                        const p = mapToItem(iconLayer, ev.x, ev.y)
                        px = p.x; py = p.y
                        modClick = false
                        if (ev.button === Qt.RightButton) {
                            if (!ic.sel) desk.selectOnly(ic.filePath)
                            const n = desk.selCount
                            Shell.contextMenu(desk.modelData, p.x, p.y, [
                                { text: "Open", action: () => desk.openSelected() },
                                { sep: true },
                                { text: "Move to Bin", action: () => desk.binSelected() },
                                { sep: true },
                                { text: "Get Info", enabled: false },
                                { text: "Rename", enabled: false },
                                { text: n > 1 ? "Copy " + n + " Items" : "Copy", action: () => Quickshell.execDetached(["sh", "-c", "for f; do printf 'file://%s\\r\\n' \"$f\"; done | wl-copy -t text/uri-list", "sh"].concat(desk.selectedPaths())) },
                                { sep: true },
                                { text: "Show in Finder", action: () => Apps.openFinder(Settings.home + "/Desktop") }
                            ])
                            return
                        }
                        if (ev.modifiers & Qt.ControlModifier) { desk.toggleSel(ic.filePath); modClick = true }
                        else if (ev.modifiers & Qt.ShiftModifier) { desk.addSel(ic.filePath); modClick = true }
                        else if (!ic.sel) desk.selectOnly(ic.filePath)
                    }
                    onPositionChanged: ev => {
                        if (!(ev.buttons & Qt.LeftButton) || !ic.sel) return
                        const p = mapToItem(iconLayer, ev.x, ev.y)
                        const dx = p.x - px, dy = p.y - py
                        if (!desk.dragging && Math.abs(dx) + Math.abs(dy) < 5) return
                        if (!desk.dragging) { animOff.stop(); desk.animOn = false; desk.dragging = true }
                        desk.dragDx = dx
                        desk.dragDy = dy
                    }
                    onReleased: ev => {
                        if (ev.button !== Qt.LeftButton) return
                        if (desk.dragging) desk.drop()
                        else if (!modClick) desk.selectOnly(ic.filePath)   // plain click inside a group: just this one
                    }
                    onCanceled: desk.cancelDrag()
                    onDoubleClicked: ev => { if (ev.button === Qt.LeftButton) Quickshell.execDetached(["xdg-open", ic.filePath]) }
                }
            }
        }
    }

    // macOS selection rectangle
    Rectangle {
        visible: desk.banding && (width > 1 || height > 1)
        x: Math.min(desk.bx0, desk.bx1)
        y: Math.min(desk.by0, desk.by1)
        width: Math.abs(desk.bx1 - desk.bx0)
        height: Math.abs(desk.by1 - desk.by0)
        color: Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.18)
        border.width: 1
        border.color: Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.75)
    }
}
