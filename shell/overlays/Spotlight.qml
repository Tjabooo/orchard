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
    property var clipHits: []

    onVisibleChanged: {
        if (!visible) return
        const q = Shell.spotlightQuery
        mode = q === "emoji" || q === "clipboard" ? q : "all"     // Shell.openSpotlight("clipboard"): history
        field.text = mode === "all" ? q : ""
        field.forceActiveFocus()
        field.selectAll()
        sel = 0
        if (mode === "clipboard") clipProc.running = true
    }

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
    Process {
        id: clipProc
        command: [Shell.bin + "orchard", "clip-list"]
        stdout: StdioCollector {
            onStreamFinished: win.clipHits = text.split("\n").filter(x => x).map(l => {
                const t = l.split("\t").slice(1).join("\t")
                // cliphist shows images as "[[ binary data 157 KiB png 832x533 ]]"
                const img = t.match(/^\[\[ binary data ([\d.]+ \w+) (\w+) (\d+)x(\d+) \]\]$/)
                const title = img ? img[2].toUpperCase() + " image, " + img[3] + " × " + img[4] + " (" + img[1] + ")" : t.slice(0, 120)
                return { kind: "clip", title: title, sub: img || t.startsWith("[[ binary") ? "Image" : "Text", line: l, glyph: "doc.on.clipboard" }
            })
        }
    }

    readonly property var results: {
        if (mode === "emoji") return []
        if (mode === "clipboard") return clipHits.filter(c => !ql || c.title.toLowerCase().includes(ql))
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
        case "clip": Quickshell.execDetached([Shell.bin + "orchard", "clip-copy", r.line]); break
        case "web": Quickshell.execDetached(["xdg-open", "https://www.google.com/search?q=" + encodeURIComponent(win.q)]); break
        }
    }
    function reveal(r) {
        if (r && r.kind === "file") { Shell.spotlightOpen = false; Apps.openFinder(r.path.substring(0, r.path.lastIndexOf("/"))) }
    }
    function setMode(m) {
        mode = mode === m ? "all" : m
        sel = 0
        if (mode === "clipboard") clipProc.running = true
        if (mode === "files") fileDebounce.restart()
        field.forceActiveFocus()
    }

    MouseArea { anchors.fill: parent; onPressed: Shell.spotlightOpen = false }

    // ---- view ---------------------------------------------------------------------------
    Item {
        id: box
        width: Math.min(700, win.width - 80)
        x: (win.width - width) / 2
        y: Math.round(win.height * 0.24)
        height: pill.height + (list.visible ? list.height + 10 : 0) + (emojiGrid.visible ? emojiGrid.height + 10 : 0)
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
            visible: win.results.length > 0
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
                                    const y = rr.y + y
                                    if (y < flick.contentY) flick.contentY = y
                                    else if (y + height > flick.contentY + flick.height) flick.contentY = y + height - flick.height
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
