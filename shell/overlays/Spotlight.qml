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
import "../widgets/Emoji.js" as Emoji

// Spotlight (Super+S): the Tahoe glass search pill, results below it.
// Modes like Tahoe: Apps ⌃1 · Files ⌃2 · Actions ⌃3 · Clipboard ⌃4, plus emoji (Super+.).
PanelWindow {
    id: win
    required property ShellScreen modelData
    screen: modelData
    readonly property bool primary: (Hyprland.focusedMonitor ? Hyprland.focusedMonitor.name === modelData.name : Quickshell.screens[0] === modelData)
    visible: Shell.spotlightOpen && primary
    anchors { top: true; bottom: true; left: true; right: true }
    exclusionMode: ExclusionMode.Ignore
    color: "transparent"
    WlrLayershell.namespace: "orchard-overlay"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: visible ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None

    property string mode: "all"         // all | apps | files | actions | clipboard | emoji
    property int sel: 0
    property var fileHits: []

    onVisibleChanged: {
        if (!visible) return
        const q = Shell.spotlightQuery
        mode = q === "emoji" || q === "clipboard" ? q : "all"     // Shell.openSpotlight("clipboard"): history
        field.text = mode === "all" ? q : ""
        field.forceActiveFocus()
        field.selectAll()
        sel = 0
        clipFilter = "all"
        if (mode === "clipboard") clipLoad()
    }
    onResultsChanged: if (sel >= results.length) sel = Math.max(0, results.length - 1)

    // ---- sources ------------------------------------------------------------------------
    readonly property string q: field.text.trim()
    readonly property string ql: q.toLowerCase()

    function score(name, extra) {
        const n = name.toLowerCase()
        if (n === ql) return 100
        if (n.startsWith(ql)) return 80
        if (n.split(/[\s\-_.]/).some(w => w.startsWith(ql))) return 60
        if (n.includes(ql)) return 40
        if (extra && extra.toLowerCase().includes(ql)) return 20
        return 0
    }

    readonly property var appHits: {
        if (!ql || (mode !== "all" && mode !== "apps")) return []
        const out = []
        for (const e of Apps.all) {
            const name = Apps.displayName(e)
            const s = score(name, e.name + " " + (e.genericName || "") + " " + (e.keywords || []).join(" ") + " " + e.id)
            if (s > 0) out.push({ s: s + (name !== e.name ? 5 : 0), kind: "app", title: name, sub: e.genericName || "Application", icon: Apps.entryIcon(e), e: e })
        }
        for (const p of settingsPanes) {
            const s = score(p.title, p.k)
            if (s > 0) out.push({ s: s - 5, kind: "pane", title: p.title, sub: "System Settings", icon: Apps.icon("preferences-system"), pane: p.id })
        }
        return out.sort((a, b) => b.s - a.s).slice(0, 8)
    }

    readonly property var actionHits: {
        if (mode !== "actions" && (mode !== "all" || !ql)) return []
        return actions.filter(a => !ql || score(a.title, a.k) > 0).map(a => ({ kind: "action", title: a.title, sub: "Action", glyph: a.glyph, run: a.run }))
    }

    readonly property var calcHit: {
        if (mode !== "all" || !/^[\d\s+\-*/().,^%x×÷]+$/.test(q) || !/[\d)]\s*[+\-*/^%x×÷]/.test(q)) return null
        try {
            const expr = q.replace(/×|x/g, "*").replace(/÷/g, "/").replace(/\^/g, "**").replace(/,/g, ".")
            const v = Function('"use strict"; return (' + expr + ')')()
            if (typeof v !== "number" || !isFinite(v)) return null
            const r = Math.round(v * 1e10) / 1e10
            return { kind: "calc", title: String(r), sub: q + " =", value: String(r) }
        } catch (e) { return null }
    }

    readonly property var emojiHits: mode !== "emoji" ? [] : Emoji.list.filter(x => !ql || x.k.includes(ql)).slice(0, 96)

    Timer {
        id: fileDebounce
        interval: 160
        onTriggered: if (win.ql.length >= 2 && (win.mode === "all" || win.mode === "files")) { findProc.query = win.q; findProc.running = true } else win.fileHits = []
    }
    onQChanged: { sel = 0; fileDebounce.restart() }
    Process {
        id: findProc
        property string query
        command: [Shell.bin + "orchard", "find", query]
        stdout: StdioCollector {
            onStreamFinished: {
                const home = Settings.home
                win.fileHits = text.split("\n").filter(x => x).slice(0, win.mode === "files" ? 30 : 6).map(p => {
                    const name = p.split("/").pop()
                    return { kind: "file", title: name, sub: p.replace(home, "~"), path: p,
                             icon: /\.(png|jpe?g|gif|webp)$/i.test(name) ? "file://" + p : Quickshell.iconPath(name.includes(".") ? "text-x-generic" : "folder", true) }
                })
            }
        }
    }
    // ---- clipboard history: this machine (cliphist) plus archfleet's other machines -------------
    // bin/orchard-clip streams one JSON line per machine as it answers: this one at once, the
    // others over SSH (a sleeping one turns "unavailable" after a few seconds).
    property var clipMachines: []          // [{ key, label }]; "local" first
    property var clipItems: ({})           // key -> [clip result]
    property var clipState: ({})           // key -> "loading" | "ready" | error text
    property string clipFilter: "all"      // all | a machine key
    property var thumbs: ({})              // "machine/id" -> "file://…" ("" = no picture)
    property var thumbWant: ({})           // requested (pending or done)
    property var thumbQueue: ({})          // machine -> [ "id@WxH" ]
    property string previewKey: ""
    property string previewText: ""

    function clipLoad() {
        if (clipProc.running) return
        const st = {}
        for (const m of clipMachines) st[m.key] = "loading"
        clipState = st
        clipProc.running = true
    }
    function clipEntry(machine, e) {
        // cliphist shows images as "[[ binary data 157 KiB png 832x533 ]]"
        const t = String(e.preview || "")
        const img = t.match(/^\[\[ binary data ([\d.]+ \w+) (\w+) (\d+)x(\d+) \]\]$/)
        const bin = !img && t.startsWith("[[ binary")
        const line = t.replace(/[\x00-\x08\x0e-\x1f\x7f\ufffd]/g, "").replace(/\s+/g, " ").trim()
        return {
            kind: "clip", machine: machine, id: e.id, key: machine + "/" + e.id, glyph: "doc.on.clipboard",
            img: !!img, fmt: img ? img[2].toUpperCase() : "", w: img ? +img[3] : 0, h: img ? +img[4] : 0, size: img ? img[1] : "",
            title: img ? img[2].toUpperCase() + " image" : bin ? "Data" : (line.slice(0, 160) || "Whitespace"),
            sub: img ? img[3] + " × " + img[4] : "", text: typeof e.text === "string" ? e.text : "", bin: bin
        }
    }
    function machineLabel(key) {
        const m = clipMachines.find(x => x.key === key)
        return m ? m.label : key
    }
    Process {
        id: clipProc
        command: [Shell.bin + "orchard-clip", "list", "60"]
        stdout: SplitParser {
            onRead: data => {
                let msg
                try { msg = JSON.parse(data) } catch (e) { return }
                if (msg.type === "machines") {
                    win.clipMachines = msg.machines
                    const st = {}, items = {}
                    for (const m of msg.machines) { st[m.key] = "loading"; items[m.key] = win.clipItems[m.key] || [] }
                    win.clipState = st
                    win.clipItems = items
                    if (win.clipFilter !== "all" && !msg.machines.some(m => m.key === win.clipFilter)) win.clipFilter = "all"
                } else if (msg.type === "items" || msg.type === "unavailable") {
                    const items = Object.assign({}, win.clipItems), st = Object.assign({}, win.clipState)
                    items[msg.machine] = msg.type === "items" ? msg.items.map(e => win.clipEntry(msg.machine, e)) : []
                    st[msg.machine] = msg.type === "items" ? "ready" : (msg.error || "Unavailable")
                    win.clipItems = items
                    win.clipState = st
                }
            }
        }
    }
    readonly property var clipResults: {
        const out = []
        const sections = clipFilter === "all" && clipMachines.length > 1
        for (const m of clipMachines) {
            if (clipFilter !== "all" && m.key !== clipFilter) continue
            let first = true
            for (const c of (clipItems[m.key] || [])) {
                if (ql && !c.title.toLowerCase().includes(ql) && !(c.text && c.text.toLowerCase().includes(ql))) continue
                out.push(first && sections ? Object.assign({ section: m.label }, c) : c)
                first = false
            }
        }
        return out
    }

    // machines with nothing to list in the current filter: still asking, or unreachable
    readonly property var clipQuiet: clipMachines.filter(m => (clipFilter === "all" || clipFilter === m.key)
                                                         && clipState[m.key] !== "ready" && !(clipItems[m.key] || []).length)

    // pictures: decoded lazily, only for rows on screen, a batch per machine at a time
    function wantThumb(c) {
        if (!c || !c.img || thumbWant[c.key]) return
        thumbWant[c.key] = true
        const q = thumbQueue[c.machine] || (thumbQueue[c.machine] = [])
        q.push(c.id + "@" + c.w + "x" + c.h)
        thumbFlush.restart()
    }
    // after layout or a scroll: ask for the pictures of the rows on screen (plus a row or two)
    Timer {
        id: thumbScan
        interval: 40
        onTriggered: {
            if (!win.visible || win.mode !== "clipboard") return
            const top = clipFlick.contentY - 90, bottom = clipFlick.contentY + clipFlick.height + 90
            for (let i = 0; i < clipRep.count; i++) {
                const it = clipRep.itemAt(i)
                if (it && it.y + it.height >= top && it.y <= bottom) win.wantThumb(it.modelData)
            }
        }
    }
    Timer {
        id: thumbFlush
        interval: 30
        onTriggered: {
            if (thumbProc.running) return               // onExited flushes the rest
            const m = Object.keys(win.thumbQueue).find(k => win.thumbQueue[k].length)
            if (!m) return
            const specs = win.thumbQueue[m].splice(0, 24)
            thumbProc.command = [Shell.bin + "orchard-clip", "thumbs", m].concat(specs)
            thumbProc.running = true
        }
    }
    Process {
        id: thumbProc
        stdout: SplitParser {
            onRead: data => {
                const f = data.split("\t")
                if (f.length < 3) return
                const t = Object.assign({}, win.thumbs)
                t[f[0] + "/" + f[1]] = f[2] ? "file://" + f[2] : ""
                win.thumbs = t
            }
        }
        onExited: thumbFlush.restart()
    }

    // the preview pane's full text: remote entries bring it along, this machine's is decoded on demand
    readonly property var selClip: mode === "clipboard" ? (results[sel] || null) : null
    onSelClipChanged: {
        const c = selClip
        if (!c || c.key === previewKey) return
        if (c.img) { wantThumb(c); return }
        if (c.text || c.machine !== "local" || c.bin) { previewKey = c.key; previewText = c.text; return }
        textTimer.restart()
    }
    Timer {
        id: textTimer
        interval: 60
        onTriggered: {
            const c = win.selClip
            if (!c || c.img || c.machine !== "local") return
            if (textProc.running) { textProc.again = true; return }
            textProc.key = c.key
            textProc.command = [Shell.bin + "orchard-clip", "text", "local", String(c.id)]
            textProc.running = true
        }
    }
    Process {
        id: textProc
        property string key
        property bool again: false
        stdout: StdioCollector {
            onStreamFinished: { win.previewKey = textProc.key; win.previewText = text }
        }
        onExited: if (again) { again = false; textTimer.restart() }
    }

    readonly property var results: {
        if (mode === "emoji") return []
        if (mode === "clipboard") return clipResults
        if (mode === "files") return fileHits
        if (mode === "actions") return actionHits
        if (mode === "apps") return appHits
        if (!ql) return []
        let out = []
        if (calcHit) out.push(Object.assign({ section: "Calculator" }, calcHit))
        appHits.forEach((h, i) => out.push(Object.assign({ section: i === 0 ? (calcHit ? "Applications" : "Top Hit") : (i === 1 ? "Applications" : "") }, h)))
        actionHits.slice(0, 3).forEach((h, i) => out.push(Object.assign({ section: i === 0 ? "Actions" : "" }, h)))
        fileHits.forEach((h, i) => out.push(Object.assign({ section: i === 0 ? "Documents" : "" }, h)))
        out.push({ section: "Web", kind: "web", title: "Search the web for “" + q + "”", sub: "Google", glyph: "globe" })
        return out
    }

    readonly property var settingsPanes: [
        { id: "wifi", title: "Wi-Fi", k: "network wireless internet" },
        { id: "bluetooth", title: "Bluetooth", k: "devices headphones" },
        { id: "battery", title: "Battery", k: "power energy" },
        { id: "general", title: "General", k: "about software update" },
        { id: "appearance", title: "Appearance", k: "dark mode light accent colour color" },
        { id: "controlcenter", title: "Control Centre", k: "menu bar clock battery percentage" },
        { id: "desktop", title: "Desktop & Dock", k: "dock magnification hide windows" },
        { id: "displays", title: "Displays", k: "brightness resolution scale monitor" },
        { id: "wallpaper", title: "Wallpaper", k: "background desktop picture" },
        { id: "notifications", title: "Notifications", k: "focus do not disturb" },
        { id: "sound", title: "Sound", k: "volume output audio" },
        { id: "lockscreen", title: "Lock Screen", k: "password sleep idle" },
        { id: "keyboard", title: "Keyboard", k: "input sources layout shortcuts" },
        { id: "trackpad", title: "Trackpad", k: "mouse scroll natural" }
    ]
    readonly property var actions: [
        { title: "Lock Screen", k: "lock", glyph: "lock.fill", run: () => Shell.power("lock") },
        { title: "Sleep", k: "suspend", glyph: "moon.fill", run: () => Shell.power("sleep") },
        { title: "Restart…", k: "reboot", glyph: "arrow.clockwise", run: () => Shell.confirm("restart") },
        { title: "Shut Down…", k: "power off poweroff", glyph: "power", run: () => Shell.confirm("shutdown") },
        { title: "Log Out…", k: "logout sign out", glyph: "person.fill", run: () => Shell.confirm("logout") },
        { title: "Toggle Dark Mode", k: "appearance light night", glyph: "moon.fill", run: () => Settings.s.appearance = Theme.dark ? "light" : "dark" },
        { title: "Toggle Do Not Disturb", k: "focus notifications", glyph: "moon.fill", run: () => Settings.s.doNotDisturb = !Settings.s.doNotDisturb },
        { title: "Empty Bin", k: "trash", glyph: "trash", run: () => Shell.confirm("emptytrash") },
        { title: "Take Screenshot", k: "screen capture", glyph: "camera", run: () => { Shell.closeAll(); Shell.screenshotBarOpen = true } },
        { title: "Mission Control", k: "spaces windows expose", glyph: "rectangle.on.rectangle", run: () => Shell.toggleMission() },
        { title: "Show Apps", k: "launchpad applications", glyph: "square.grid", run: () => Shell.toggleLaunchpad() },
        { title: "Force Quit Applications…", k: "kill", glyph: "xmark", run: () => { Shell.closeAll(); Shell.forceQuitOpen = true } }
    ]

    function open(r) {
        if (!r) return
        Shell.spotlightOpen = false
        switch (r.kind) {
        case "app": Apps.launch(r.e); break
        case "pane": Shell.openSettings(r.pane); break
        case "action": r.run(); break
        case "file": Quickshell.execDetached(["xdg-open", r.path]); break
        case "calc": Quickshell.execDetached(["wl-copy", r.value]); break
        case "clip": Quickshell.execDetached([Shell.bin + "orchard-clip", "copy", r.machine, String(r.id)]); break
        case "web": Quickshell.execDetached(["xdg-open", "https://www.google.com/search?q=" + encodeURIComponent(win.q)]); break
        }
    }
    function reveal(r) {
        if (r && r.kind === "file") { Shell.spotlightOpen = false; Apps.openFinder(r.path.substring(0, r.path.lastIndexOf("/"))) }
    }
    function setMode(m) {
        mode = mode === m ? "all" : m
        sel = 0
        if (mode === "clipboard") clipLoad()
        if (mode === "files") fileDebounce.restart()
        field.forceActiveFocus()
    }

    MouseArea { anchors.fill: parent; onPressed: Shell.spotlightOpen = false }

    // ---- view ---------------------------------------------------------------------------
    Item {
        id: box
        width: Math.min(win.mode === "clipboard" ? 860 : 700, win.width - 80)
        x: (win.width - width) / 2
        y: Math.round(win.height * 0.24)
        height: pill.height + (list.visible ? list.height + 10 : 0) + (emojiGrid.visible ? emojiGrid.height + 10 : 0) + (clipPanel.visible ? clipPanel.height + 10 : 0)
        MouseArea { anchors.fill: parent }   // swallow clicks

        Popover {
            id: pill
            width: parent.width
            height: 54
            radius: 27
            tint: Theme.menu
            Glyph {
                id: mag
                x: 18; anchors.verticalCenter: parent.verticalCenter
                name: "magnifyingglass"; size: 20; color: Theme.textSecondary
            }
            TextInput {
                id: field
                anchors.left: mag.right; anchors.leftMargin: 12
                anchors.right: modes.left; anchors.rightMargin: 10
                anchors.verticalCenter: parent.verticalCenter
                font.family: Theme.fontDisplay
                font.pixelSize: 22
                color: Theme.text
                selectionColor: Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.4)
                selectedTextColor: Theme.text
                clip: true
                Text {
                    visible: !parent.text
                    anchors.verticalCenter: parent.verticalCenter
                    text: win.mode === "apps" ? "Search Apps" : win.mode === "files" ? "Search Files" : win.mode === "actions" ? "Search Actions"
                        : win.mode === "clipboard" ? "Search Clipboard" : win.mode === "emoji" ? "Search Emoji" : "Spotlight Search"
                    font: parent.font
                    color: Theme.textTertiary
                }
                Keys.onPressed: ev => {
                    const n = win.mode === "emoji" ? win.emojiHits.length : win.results.length
                    const cmd = ev.modifiers & Qt.ControlModifier || ev.modifiers & Qt.MetaModifier
                    if (ev.key === Qt.Key_Escape) { if (text) text = ""; else if (win.mode !== "all") win.mode = "all"; else Shell.spotlightOpen = false; ev.accepted = true }
                    else if (ev.key === Qt.Key_Down) { win.sel = Math.min(n - 1, win.sel + (win.mode === "emoji" ? 12 : 1)); ev.accepted = true }
                    else if (ev.key === Qt.Key_Up) { win.sel = Math.max(0, win.sel - (win.mode === "emoji" ? 12 : 1)); ev.accepted = true }
                    else if (win.mode === "emoji" && ev.key === Qt.Key_Right && !text) { win.sel = Math.min(n - 1, win.sel + 1); ev.accepted = true }
                    else if (win.mode === "emoji" && ev.key === Qt.Key_Left && !text) { win.sel = Math.max(0, win.sel - 1); ev.accepted = true }
                    else if (ev.key === Qt.Key_Return || ev.key === Qt.Key_Enter) {
                        if (win.mode === "emoji") { const e = win.emojiHits[win.sel]; if (e) { Quickshell.execDetached(["sh", "-c", "wl-copy \"$1\"; sleep 0.15; wtype \"$1\"", "sh", e.e]); Shell.spotlightOpen = false } }
                        else if (cmd) win.reveal(win.results[win.sel])
                        else win.open(win.results[win.sel])
                        ev.accepted = true
                    }
                    else if (win.mode === "clipboard" && (ev.key === Qt.Key_Tab || ev.key === Qt.Key_Backtab) && win.clipMachines.length > 1) {
                        const keys = ["all"].concat(win.clipMachines.map(m => m.key))
                        const i = keys.indexOf(win.clipFilter) + (ev.key === Qt.Key_Backtab ? keys.length - 1 : 1)
                        win.clipFilter = keys[i % keys.length]; win.sel = 0; ev.accepted = true
                    }
                    else if (cmd && ev.key >= Qt.Key_1 && ev.key <= Qt.Key_4) { win.setMode(["apps", "files", "actions", "clipboard"][ev.key - Qt.Key_1]); ev.accepted = true }
                }
            }
            // Tahoe's mode buttons on the right of the field
            Row {
                id: modes
                anchors.right: parent.right; anchors.rightMargin: 12
                anchors.verticalCenter: parent.verticalCenter
                spacing: 4
                Repeater {
                    model: [{ m: "apps", g: "square.grid", t: "Apps ⌃1" }, { m: "files", g: "doc", t: "Files ⌃2" },
                            { m: "actions", g: "power", t: "Actions ⌃3" }, { m: "clipboard", g: "doc.on.clipboard", t: "Clipboard ⌃4" }]
                    Rectangle {
                        id: mb
                        required property var modelData
                        width: 30; height: 30; radius: 15
                        color: win.mode === modelData.m ? Theme.accent : (mbm.containsMouse ? Theme.fillStrong : "transparent")
                        Glyph { anchors.centerIn: parent; name: mb.modelData.g; size: 15; color: win.mode === mb.modelData.m ? "white" : Theme.textSecondary }
                        MouseArea { id: mbm; anchors.fill: parent; hoverEnabled: true; onClicked: win.setMode(mb.modelData.m) }
                    }
                }
            }
        }

        // results
        Popover {
            id: list
            visible: win.results.length > 0 && win.mode !== "clipboard"
            y: pill.height + 10
            width: parent.width
            height: Math.min(470, col.implicitHeight + 16)
            radius: 22
            tint: Theme.menu
            Flickable {
                id: flick
                anchors.fill: parent; anchors.margins: 8
                contentHeight: col.implicitHeight
                clip: true
                boundsBehavior: Flickable.StopAtBounds
                Column {
                    id: col
                    width: flick.width
                    Repeater {
                        model: win.results
                        Column {
                            id: rr
                            required property var modelData
                            required property int index
                            width: col.width
                            Text {
                                visible: !!rr.modelData.section
                                x: 10; height: 24
                                verticalAlignment: Text.AlignVCenter
                                text: rr.modelData.section || ""
                                font.family: Theme.font; font.pixelSize: 11; font.weight: Font.DemiBold
                                color: Theme.textSecondary
                            }
                            Rectangle {
                                id: rowRect
                                width: col.width; height: rr.modelData.kind === "clip" ? 34 : 40
                                radius: 10
                                readonly property bool hl: win.sel === rr.index
                                color: hl ? Theme.accent : "transparent"
                                onHlChanged: if (hl) {
                                    const top = rr.y + rowRect.y
                                    if (top < flick.contentY) flick.contentY = top
                                    else if (top + height > flick.contentY + flick.height) flick.contentY = top + height - flick.height
                                }
                                Image {
                                    id: ri
                                    visible: !!rr.modelData.icon
                                    x: 8; anchors.verticalCenter: parent.verticalCenter
                                    width: 28; height: 28
                                    source: rr.modelData.icon || ""
                                    sourceSize: Qt.size(64, 64)
                                    fillMode: Image.PreserveAspectFit
                                    asynchronous: true
                                }
                                Rectangle {
                                    visible: !rr.modelData.icon
                                    x: 8; anchors.verticalCenter: parent.verticalCenter
                                    width: 28; height: 28; radius: 7
                                    color: rowRect.hl ? Qt.rgba(1, 1, 1, 0.2) : Theme.fillStrong
                                    Glyph {
                                        anchors.centerIn: parent
                                        name: rr.modelData.kind === "calc" ? "function" : (rr.modelData.glyph || "app")
                                        size: 16; color: rowRect.hl ? "white" : Theme.text
                                    }
                                }
                                Text {
                                    x: 46; anchors.verticalCenter: parent.verticalCenter
                                    width: parent.width - 46 - sub.implicitWidth - 24
                                    text: rr.modelData.title
                                    elide: Text.ElideRight
                                    maximumLineCount: 1
                                    font.family: Theme.font; font.pixelSize: rr.modelData.kind === "calc" ? 17 : 14
                                    font.weight: rr.modelData.kind === "calc" ? Font.DemiBold : Font.Normal
                                    color: rowRect.hl ? "white" : Theme.text
                                }
                                Text {
                                    id: sub
                                    anchors.right: parent.right; anchors.rightMargin: 12
                                    anchors.verticalCenter: parent.verticalCenter
                                    width: Math.min(implicitWidth, parent.width * 0.45)
                                    elide: Text.ElideMiddle
                                    text: rr.modelData.sub || ""
                                    font.family: Theme.font; font.pixelSize: 12
                                    color: rowRect.hl ? Qt.rgba(1, 1, 1, 0.8) : Theme.textSecondary
                                }
                                MouseArea {
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    onEntered: win.sel = rr.index
                                    onClicked: win.open(rr.modelData)
                                }
                            }
                        }
                    }
                }
            }
        }

        // clipboard history: machine filter on top, list on the left, preview on the right
        Popover {
            id: clipPanel
            visible: win.mode === "clipboard"
            y: pill.height + 10
            width: parent.width
            height: 440
            radius: 22
            tint: Theme.menu

            // macOS segmented control: All · This Mac · other machines
            Item {
                id: segBar
                visible: win.clipMachines.length > 1
                x: 0; y: 0
                width: parent.width; height: visible ? 46 : 0
                Rectangle {
                    anchors.centerIn: parent
                    width: segRow.width + 4; height: 26; radius: 8
                    color: Theme.fill
                    Row {
                        id: segRow
                        x: 2; anchors.verticalCenter: parent.verticalCenter
                        Repeater {
                            model: [{ key: "all", label: "All" }].concat(win.clipMachines)
                            Rectangle {
                                id: seg
                                required property var modelData
                                readonly property bool on: win.clipFilter === modelData.key
                                readonly property string st: modelData.key === "all" ? "ready" : (win.clipState[modelData.key] || "loading")
                                width: segText.implicitWidth + (segDot.visible ? 14 : 0) + 26; height: 22; radius: 6
                                color: on ? Theme.control : (segMouse.containsMouse ? Theme.fill : "transparent")
                                border.width: on && !Theme.dark ? 1 : 0
                                border.color: Theme.controlBorder
                                Rectangle {
                                    id: segDot
                                    // grey while asking, red when that machine can't be reached
                                    visible: seg.st !== "ready"
                                    x: 11; anchors.verticalCenter: parent.verticalCenter
                                    width: 6; height: 6; radius: 3
                                    color: seg.st === "loading" ? Theme.textTertiary : Theme.red
                                }
                                Text {
                                    id: segText
                                    anchors.verticalCenter: parent.verticalCenter
                                    x: segDot.visible ? 25 : 13
                                    text: seg.modelData.label
                                    font.family: Theme.font; font.pixelSize: 12
                                    font.weight: seg.on ? Font.DemiBold : Font.Normal
                                    color: seg.st === "ready" || seg.st === "loading" ? Theme.text : Theme.textSecondary
                                }
                                MouseArea {
                                    id: segMouse
                                    anchors.fill: parent; hoverEnabled: true
                                    onClicked: { win.clipFilter = seg.modelData.key; win.sel = 0; field.forceActiveFocus() }
                                }
                            }
                        }
                    }
                }
                Rectangle { anchors.bottom: parent.bottom; x: 12; width: parent.width - 24; height: 1; color: Theme.separator }
            }

            // ---- list ----
            Flickable {
                id: clipFlick
                x: 8; y: segBar.height + 8
                width: Math.round(parent.width * 0.5) - 12
                height: parent.height - y - 8
                contentHeight: clipCol.implicitHeight
                clip: true
                boundsBehavior: Flickable.StopAtBounds
                onContentYChanged: thumbScan.restart()
                onHeightChanged: thumbScan.restart()
                Column {
                    id: clipCol
                    width: clipFlick.width
                    Repeater {
                        id: clipRep
                        model: win.mode === "clipboard" ? win.results : []
                        onItemAdded: thumbScan.restart()
                        Column {
                            id: cr
                            required property var modelData
                            required property int index
                            width: clipCol.width
                            readonly property string thumb: win.thumbs[modelData.key] || ""
                            Text {
                                visible: !!cr.modelData.section
                                x: 10; height: 26
                                verticalAlignment: Text.AlignBottom
                                bottomPadding: 4
                                text: cr.modelData.section || ""
                                font.family: Theme.font; font.pixelSize: 11; font.weight: Font.DemiBold
                                color: Theme.textSecondary
                            }
                            Rectangle {
                                id: crRect
                                width: cr.width; height: 42
                                radius: 10
                                readonly property bool hl: win.sel === cr.index
                                color: hl ? Theme.accent : "transparent"
                                onHlChanged: if (hl) {
                                    const top = cr.y + crRect.y
                                    if (top < clipFlick.contentY) clipFlick.contentY = top
                                    else if (top + height > clipFlick.contentY + clipFlick.height) clipFlick.contentY = top + height - clipFlick.height
                                }
                                Rectangle {
                                    id: crIcon
                                    x: 7; anchors.verticalCenter: parent.verticalCenter
                                    width: 30; height: 30; radius: 7
                                    color: cr.thumb ? "transparent" : (crRect.hl ? Qt.rgba(1, 1, 1, 0.2) : Theme.fillStrong)
                                    Glyph {
                                        visible: !cr.thumb
                                        anchors.centerIn: parent
                                        name: cr.modelData.img ? "camera" : "doc.on.clipboard"
                                        size: 15; color: crRect.hl ? "white" : Theme.textSecondary
                                    }
                                    Image {
                                        anchors.fill: parent
                                        visible: !!cr.thumb && status === Image.Ready
                                        source: cr.thumb
                                        sourceSize: Qt.size(60, 60)
                                        fillMode: Image.PreserveAspectCrop
                                        asynchronous: true
                                        layer.enabled: visible
                                        layer.effect: MultiEffect { maskEnabled: true; maskSource: thumbMask }
                                    }
                                    Rectangle {
                                        visible: !!cr.thumb
                                        anchors.fill: parent; radius: 7
                                        color: "transparent"
                                        border.width: 1; border.color: crRect.hl ? Qt.rgba(1, 1, 1, 0.35) : Theme.separator
                                    }
                                }
                                Text {
                                    x: 46; anchors.verticalCenter: parent.verticalCenter
                                    width: parent.width - 46 - crSub.width - 18
                                    text: cr.modelData.title
                                    elide: Text.ElideRight
                                    maximumLineCount: 1
                                    font.family: Theme.font; font.pixelSize: 13
                                    color: crRect.hl ? "white" : Theme.text
                                }
                                Text {
                                    id: crSub
                                    anchors.right: parent.right; anchors.rightMargin: 10
                                    anchors.verticalCenter: parent.verticalCenter
                                    text: cr.modelData.sub
                                    font.family: Theme.font; font.pixelSize: 11
                                    color: crRect.hl ? Qt.rgba(1, 1, 1, 0.8) : Theme.textSecondary
                                }
                                MouseArea {
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    onEntered: win.sel = cr.index
                                    onClicked: win.open(cr.modelData)
                                }
                            }
                        }
                    }
                    // machines with nothing to list (still asking, or unreachable)
                    Repeater {
                        model: win.clipQuiet
                        Column {
                            id: mr
                            required property var modelData
                            readonly property string st: win.clipState[modelData.key] || "loading"
                            width: clipCol.width
                            Text {
                                visible: win.clipFilter === "all"
                                x: 10; height: 26
                                verticalAlignment: Text.AlignBottom
                                bottomPadding: 4
                                text: mr.modelData.label
                                font.family: Theme.font; font.pixelSize: 11; font.weight: Font.DemiBold
                                color: Theme.textSecondary
                            }
                            Text {
                                x: 10; height: 30
                                verticalAlignment: Text.AlignVCenter
                                width: parent.width - 20
                                elide: Text.ElideRight
                                text: mr.st === "loading" ? "Connecting…" : "Not available · " + mr.st
                                font.family: Theme.font; font.pixelSize: 12
                                color: Theme.textTertiary
                            }
                        }
                    }
                }
            }
            Text {
                visible: win.results.length === 0 && win.clipMachines.length > 0 && (!!win.ql || win.clipQuiet.length === 0)
                anchors.centerIn: clipFlick
                text: win.ql ? "No Results" : "Clipboard history is empty"
                font.family: Theme.font; font.pixelSize: 13
                color: Theme.textSecondary
            }

            Rectangle { x: clipFlick.x + clipFlick.width + 6; y: clipFlick.y; width: 1; height: clipFlick.height; color: Theme.separator }

            // ---- preview (like Tahoe's Spotlight preview pane) ----
            Item {
                id: pv
                readonly property var c: win.selClip
                x: clipFlick.x + clipFlick.width + 13
                y: clipFlick.y
                width: parent.width - x - 14
                height: clipFlick.height
                visible: !!c

                Item {
                    id: pvArea
                    width: parent.width; y: 6
                    height: parent.height - pvMeta.height - 18
                    // an image, at its own aspect ratio, never upscaled
                    Item {
                        id: pvImg
                        visible: !!pv.c && pv.c.img
                        readonly property string src: pv.c && pv.c.img ? (win.thumbs[pv.c.key] || "") : ""
                        readonly property real ar: pv.c && pv.c.h ? pv.c.w / pv.c.h : 1
                        width: Math.round(Math.min(pvArea.width, pvArea.height * ar, pv.c && pv.c.w ? pv.c.w : 1e6))
                        height: Math.round(width / ar)
                        anchors.centerIn: parent
                        Rectangle { anchors.fill: parent; radius: 10; color: Theme.fill; visible: pvPic.status !== Image.Ready }
                        Glyph { anchors.centerIn: parent; visible: pvPic.status !== Image.Ready; name: "camera"; size: 28; color: Theme.textTertiary }
                        Image {
                            id: pvPic
                            anchors.fill: parent
                            source: pvImg.src
                            sourceSize: Qt.size(pvImg.width, pvImg.height)
                            fillMode: Image.Stretch
                            asynchronous: true
                            visible: status === Image.Ready
                            layer.enabled: visible
                            layer.effect: MultiEffect { maskEnabled: true; maskSource: pvMask }
                        }
                        Rectangle {
                            id: pvMask
                            anchors.fill: parent; radius: 10
                            visible: false; layer.enabled: true
                        }
                        Rectangle { anchors.fill: parent; radius: 10; color: "transparent"; border.width: 1; border.color: Theme.separator }
                    }
                    // text, as much as fits
                    Rectangle {
                        visible: !!pv.c && !pv.c.img
                        anchors.fill: parent
                        radius: 10
                        color: Theme.fill
                        Text {
                            anchors.fill: parent; anchors.margins: 12
                            text: !pv.c ? "" : pv.c.bin ? "No preview for this kind of data."
                                : (win.previewKey === pv.c.key && win.previewText ? win.previewText : pv.c.title)
                            textFormat: Text.PlainText
                            wrapMode: Text.Wrap
                            elide: Text.ElideRight
                            font.family: Theme.font; font.pixelSize: 13
                            lineHeight: 1.15
                            color: pv.c && pv.c.bin ? Theme.textSecondary : Theme.text
                        }
                    }
                }
                Column {
                    id: pvMeta
                    anchors.bottom: parent.bottom; anchors.bottomMargin: 4
                    x: 2; width: parent.width - 4
                    spacing: 2
                    Text {
                        width: parent.width; elide: Text.ElideRight
                        text: !pv.c ? "" : pv.c.img ? pv.c.fmt + " Image" : pv.c.bin ? "Data" : "Text"
                        font.family: Theme.font; font.pixelSize: 13; font.weight: Font.DemiBold
                        color: Theme.text
                    }
                    Text {
                        width: parent.width; elide: Text.ElideRight
                        text: !pv.c ? "" : (pv.c.img ? pv.c.w + " × " + pv.c.h + "  ·  " + pv.c.size + "  ·  " : "")
                              + (pv.c.machine === "local" ? "This Mac" : "From " + win.machineLabel(pv.c.machine))
                        font.family: Theme.font; font.pixelSize: 11
                        color: Theme.textSecondary
                    }
                    Text {
                        width: parent.width; elide: Text.ElideRight
                        topPadding: 4
                        text: "↩ Copy to Clipboard" + (win.clipMachines.length > 1 ? "   ⇥ Next Machine" : "")
                        font.family: Theme.font; font.pixelSize: 11
                        color: Theme.textTertiary
                    }
                }
            }
            Rectangle { id: thumbMask; width: 30; height: 30; radius: 7; visible: false; layer.enabled: true }
        }

        // emoji grid
        Popover {
            id: emojiGrid
            visible: win.mode === "emoji"
            y: pill.height + 10
            width: parent.width
            height: Math.min(380, Math.ceil(win.emojiHits.length / 12) * 52 + 20)
            radius: 22
            tint: Theme.menu
            Flickable {
                anchors.fill: parent; anchors.margins: 10
                contentHeight: grid.height
                clip: true
                Grid {
                    id: grid
                    columns: 12
                    Repeater {
                        model: win.emojiHits
                        Rectangle {
                            id: em
                            required property var modelData
                            required property int index
                            width: (emojiGrid.width - 20) / 12; height: 52
                            radius: 10
                            color: win.sel === index ? Theme.accent : "transparent"
                            Text { anchors.centerIn: parent; text: em.modelData.e; font.pixelSize: 28 }
                            MouseArea {
                                anchors.fill: parent; hoverEnabled: true
                                onEntered: win.sel = em.index
                                onClicked: { Quickshell.execDetached(["sh", "-c", "wl-copy \"$1\"; sleep 0.15; wtype \"$1\"", "sh", em.modelData.e]); Shell.spotlightOpen = false }
                            }
                        }
                    }
                }
            }
        }
    }
}
