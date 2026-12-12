pragma Singleton
pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import qs.config

// The menu bar's menus. Linux apps don't export their menus on Wayland, so every app gets
// the standard macOS menus, wired to the shortcuts that do the same thing in that app.
// Item fields: text, key (shortcut label), action(), enabled, checked, submenu, sep, header, search.
Singleton {
    id: root

    readonly property string app: Wm.activeClass
    readonly property string appName: Apps.nameFor(app)
    readonly property string kind: {
        const c = app.toLowerCase()
        if (!app || Apps.isFinder(app)) return "finder"
        if (Apps.isTerminal(app)) return "terminal"
        if (/vivaldi|firefox|chrom|brave|zen|librewolf|edge|floorp|epiphany|qutebrowser/.test(c)) return "browser"
        if (/^(code|code-oss|vscodium|codium|cursor|dev\.zed\.zed)$/.test(c)) return "code"
        return "generic"
    }
    readonly property bool isFirefox: /firefox|librewolf|zen|floorp/.test(app.toLowerCase())

    // sc() sends a shortcut to the app; its menu label is generated from what it really sends
    // (orchard doesn't remap ⌘ to Ctrl, so "Copy" reads ⌃C, the key you press yourself).
    function sc(mods, key) {
        const f = () => Wm.shortcut(mods, key)
        f.keyLabel = keyLabel(mods, key)
        return f
    }
    readonly property var keyNames: ({ comma: ",", period: ".", equal: "+", minus: "-", grave: "`",
        left: "←", right: "→", up: "↑", down: "↓", Return: "↩", BackSpace: "⌫", Delete: "⌦",
        Home: "↖", End: "↘", Tab: "⇥", Escape: "⎋", space: "Space" })
    function keyLabel(mods, key) {
        const m = mods.split(" ")
        return (m.includes("CTRL") ? "⌃" : "") + (m.includes("ALT") ? "⌥" : "") + (m.includes("SHIFT") ? "⇧" : "")
             + (m.includes("SUPER") ? "⌘" : "") + (keyNames[key] || key.toUpperCase())
    }
    function withRealKeys(items) {
        for (const it of items) {
            if (it.submenu) withRealKeys(it.submenu)
            else if (it.key && it.action && it.action.keyLabel) it.key = it.action.keyLabel
        }
        return items
    }
    function sep() { return { sep: true } }
    function open(path) { return () => Apps.openFinder(path) }
    function home(p) { return Settings.home + (p ? "/" + p : "") }

    // ---- Apple menu ------------------------------------------------------------------------
    readonly property var appleMenu: [
        { text: "About This Mac", action: () => Shell.openAbout() },
        sep(),
        { text: "System Settings…", action: () => Shell.openSettings("") },
        { text: "App Store…", action: () => Shell.openSettings("update") },
        sep(),
        { text: "Recent Items", submenu: recentItems() },
        sep(),
        { text: "Force Quit…", key: "⌥⌘⎋", action: () => Shell.forceQuitOpen = true },
        sep(),
        { text: "Sleep", action: () => Shell.power("sleep") },
        { text: "Restart…", action: () => Shell.confirm("restart") },
        { text: "Shut Down…", action: () => Shell.confirm("shutdown") },
        sep(),
        { text: "Lock Screen", key: "⌃⌘Q", action: () => Shell.power("lock") },
        { text: "Log Out " + Settings.fullName + "…", key: "⇧⌘Q", action: () => Shell.confirm("logout") },
        sep(),
        { text: "Switch to " + Shell.otherRiceLabel + "…", enabled: Shell.otherRice !== "", action: () => Shell.confirm("switch") }
    ]

    function recentItems() {
        const out = [{ header: true, text: "Applications" }]
        for (const id of Settings.s.recentApps.slice(0, 10)) {
            const e = DesktopEntries.byId(id)
            if (e) out.push({ text: e.name, icon: Apps.entryIcon(e), action: () => Apps.launch(e) })
        }
        if (out.length === 1) out.push({ text: "No recent apps", enabled: false })
        out.push(sep(), { text: "Clear Menu", enabled: Settings.s.recentApps.length > 0, action: () => Settings.s.recentApps = [] })
        return out
    }

    // ---- app menus -------------------------------------------------------------------------
    readonly property var appMenus: buildApp()

    function appMenu() {
        const n = appName
        return [
            { text: "About " + n, action: () => Shell.openAbout(app) },
            sep(),
            { text: "Settings…", key: "⌘,", enabled: kind !== "finder" || !!app, action: sc("CTRL", "comma") },
            sep(),
            { text: "Services", submenu: [{ text: "No Services Apply", enabled: false }, sep(), { text: "Services Settings…", action: () => Shell.openSettings("keyboard") }] },
            sep(),
            { text: "Hide " + n, key: "⌘H", enabled: !!app, action: () => Wm.hideApp(app) },
            { text: "Hide Others", key: "⌥⌘H", action: () => Wm.hideOthers(app) },
            { text: "Show All", action: () => Wm.showAll() },
            sep(),
            { text: "Quit " + n, key: "⌘Q", enabled: !!app, action: () => Wm.quitApp(app) }
        ]
    }

    function editMenu(term) {
        const C = term ? "CTRL SHIFT" : "CTRL"
        return [
            { text: "Undo", key: "⌘Z", enabled: !term, action: sc("CTRL", "Z") },
            { text: "Redo", key: "⇧⌘Z", enabled: !term, action: sc("CTRL SHIFT", "Z") },
            sep(),
            { text: "Cut", key: "⌘X", enabled: !term, action: sc("CTRL", "X") },
            { text: "Copy", key: "⌘C", action: sc(C, "C") },
            { text: "Paste", key: "⌘V", action: sc(C, "V") },
            { text: "Paste and Match Style", key: "⌥⇧⌘V", enabled: !term, action: sc("CTRL SHIFT", "V") },
            { text: "Delete", enabled: !term, action: sc("", "Delete") },
            { text: "Select All", key: "⌘A", action: term ? sc("CTRL SHIFT", "A") : sc("CTRL", "A") },
            sep(),
            { text: "Find", submenu: [
                { text: "Find…", key: "⌘F", action: term ? sc("CTRL SHIFT", "F") : sc("CTRL", "F") },
                { text: "Find Next", key: "⌘G", action: term ? sc("CTRL SHIFT", "G") : sc("CTRL", "G") },
                { text: "Find Previous", key: "⇧⌘G", action: sc("CTRL SHIFT", "G") },
                { text: "Use Selection for Find", enabled: false }
            ] },
            { text: "Spelling and Grammar", submenu: [{ text: "Show Spelling and Grammar", enabled: false }, { text: "Check Document Now", enabled: false }] },
            { text: "Substitutions", submenu: [{ text: "Show Substitutions", enabled: false }] },
            { text: "Transformations", submenu: [{ text: "Make Upper Case", enabled: false }, { text: "Make Lower Case", enabled: false }, { text: "Capitalise", enabled: false }] },
            { text: "Speech", submenu: [{ text: "Start Speaking", enabled: false }, { text: "Stop Speaking", enabled: false }] },
            sep(),
            { text: "AutoFill", submenu: [{ text: "Passwords…", enabled: false }, { text: "Contact…", enabled: false }] },
            { text: "Start Dictation…", enabled: false },
            { text: "Emoji & Symbols", key: "⌃⌘Space", action: () => Shell.openSpotlight("emoji") }
        ]
    }

    function windowMenu() {
        const wins = app ? Wm.windowsOf(app) : []
        const m = [
            { text: "Minimise", key: "⌘M", enabled: !!app, action: () => Wm.minimize() },
            { text: "Zoom", enabled: !!app, action: () => Wm.toggleZoom() },
            sep(),
            { text: "Fill", key: "⌥⌘F", enabled: !!app, action: () => Wm.place(0, 0, 1, 1) },
            { text: "Centre", key: "⌥⌘C", enabled: !!app, action: () => Wm.place(0.15, 0.1, 0.7, 0.8) },
            { text: "Move & Resize", enabled: !!app, submenu: [
                { header: true, text: "Halves" },
                { text: "Left", key: "⌥⌘←", action: () => Wm.place(0, 0, 0.5, 1) },
                { text: "Right", key: "⌥⌘→", action: () => Wm.place(0.5, 0, 0.5, 1) },
                { text: "Top", key: "⌥⌘↑", action: () => Wm.place(0, 0, 1, 0.5) },
                { text: "Bottom", key: "⌥⌘↓", action: () => Wm.place(0, 0.5, 1, 0.5) },
                sep(),
                { header: true, text: "Quarters" },
                { text: "Top Left", action: () => Wm.place(0, 0, 0.5, 0.5) },
                { text: "Top Right", action: () => Wm.place(0.5, 0, 0.5, 0.5) },
                { text: "Bottom Left", action: () => Wm.place(0, 0.5, 0.5, 0.5) },
                { text: "Bottom Right", action: () => Wm.place(0.5, 0.5, 0.5, 0.5) },
                sep(),
                { text: "Return to Previous Size", key: "⌥⌘R", action: () => Wm.place(-1, -1, -1, -1) }
            ] },
            { text: "Full Screen Tile", enabled: !!app, submenu: [
                { text: "Left of Screen", action: () => Wm.place(0, 0, 0.5, 1) },
                { text: "Right of Screen", action: () => Wm.place(0.5, 0, 0.5, 1) }
            ] },
            sep(),
            { text: "Bring All to Front", enabled: !!app, action: () => { for (const w of Wm.windowsOf(app)) Wm.focusWindow(w); if (Wm.activeClient) Wm.focusWindow(Wm.activeClient) } }
        ]
        if (wins.length) {
            m.push(sep())
            for (const w of wins)
                m.push({ text: w.title || appName, checked: w.address === Wm.activeAddress,
                         dot: Wm.isMinimized(w), action: () => Wm.focusWindow(w) })
        }
        return m
    }

    function helpMenu() {
        return [
            { search: true },
            sep(),
            { text: appName + " Help", action: () => Wm.exec("xdg-open https://wiki.archlinux.org/title/Special:Search?search=" + encodeURIComponent(appName)) }
        ]
    }

    function fullscreenItem() { return { text: "Enter Full Screen", key: "⌃⌘F", enabled: !!app, action: () => Wm.toggleFullscreen() } }

    function buildApp() {
        const k = kind
        const menus = [{ title: appName, bold: true, items: appMenu() }]
        if (k === "finder") {
            menus.push({ title: "File", items: [
                { text: "New Finder Window", key: "⌥⌘Space", action: () => Apps.openFinder(Settings.home) },
                { text: "New Folder", key: "⇧⌘N", enabled: !!app, action: sc("CTRL SHIFT", "N") },
                { text: "New Tab", key: "⌘T", enabled: !!app, action: sc("CTRL", "T") },
                { text: "Open", key: "⌘O", enabled: !!app, action: sc("", "Return") },
                { text: "Close Window", key: "⌘W", enabled: !!app, action: () => Wm.closeActive() },
                sep(),
                { text: "Get Info", key: "⌘I", enabled: !!app, action: sc("ALT", "Return") },
                { text: "Rename", enabled: !!app, action: sc("", "F2") },
                sep(),
                { text: "Move to Bin", key: "⌘⌫", enabled: !!app, action: sc("", "Delete") },
                sep(),
                { text: "Find", key: "⌘F", enabled: !!app, action: sc("CTRL", "F") }
            ] })
            menus.push({ title: "Edit", items: editMenu(false) })
            menus.push({ title: "View", items: [
                { text: "as Icons", key: "⌘1", enabled: !!app, action: sc("CTRL", "1") },
                { text: "as List", key: "⌘2", enabled: !!app, action: sc("CTRL", "2") },
                sep(),
                { text: "Show Hidden Files", key: "⇧⌘.", enabled: !!app, action: sc("CTRL", "H") },
                { text: "Show Sidebar", key: "⌃⌘S", enabled: !!app, action: sc("", "F9") },
                sep(),
                fullscreenItem()
            ] })
            menus.push({ title: "Go", items: [
                { text: "Back", key: "⌘[", enabled: !!app, action: sc("ALT", "left") },
                { text: "Forward", key: "⌘]", enabled: !!app, action: sc("ALT", "right") },
                { text: "Enclosing Folder", key: "⌘↑", enabled: !!app, action: sc("ALT", "up") },
                sep(),
                { text: "Recents", action: open("recent:///") },
                { text: "Documents", action: open(home("Documents")) },
                { text: "Desktop", action: open(home("Desktop")) },
                { text: "Downloads", action: open(home("Downloads")) },
                { text: "Home", action: open(home("")) },
                { text: "Computer", action: open("/") },
                { text: "Network", action: open("network:///") },
                { text: "Applications", key: "⇧⌘A", action: () => Shell.toggleLaunchpad() },
                { text: "Utilities", action: () => Shell.openSpotlight("Utilities") },
                sep(),
                { text: "Go to Folder…", action: () => Shell.openSpotlight("~/") },
                { text: "Connect to Server…", enabled: false }
            ] })
        } else if (k === "terminal") {
            menus.push({ title: "Shell", items: [
                { text: "New Window", key: "⌘T", action: () => Apps.openTerminal() },
                { text: "New Tab", key: "⌘T", action: sc("CTRL SHIFT", "T") },
                sep(),
                { text: "Close Tab", key: "⌘W", action: sc("CTRL SHIFT", "Q") },
                { text: "Close Window", key: "⇧⌘W", action: () => Wm.closeActive() },
                sep(),
                { text: "Export Text As…", enabled: false },
                { text: "Print…", enabled: false }
            ] })
            menus.push({ title: "Edit", items: editMenu(true) })
            menus.push({ title: "View", items: [
                { text: "Default Font Size", key: "⌘0", action: sc("CTRL SHIFT", "BackSpace") },
                { text: "Bigger", key: "⌘+", action: sc("CTRL SHIFT", "equal") },
                { text: "Smaller", key: "⌘-", action: sc("CTRL SHIFT", "minus") },
                sep(),
                fullscreenItem()
            ] })
        } else if (k === "browser") {
            menus.push({ title: "File", items: [
                { text: "New Window", key: "⌘N", action: sc("CTRL", "N") },
                { text: "New Private Window", key: "⇧⌘N", action: sc("CTRL SHIFT", isFirefox ? "P" : "N") },
                { text: "New Tab", key: "⌘T", action: sc("CTRL", "T") },
                { text: "Open Location…", key: "⌘L", action: sc("CTRL", "L") },
                { text: "Open File…", key: "⌘O", action: sc("CTRL", "O") },
                sep(),
                { text: "Close Window", key: "⇧⌘W", action: sc("CTRL SHIFT", "W") },
                { text: "Close Tab", key: "⌘W", action: sc("CTRL", "W") },
                { text: "Save Page As…", key: "⌘S", action: sc("CTRL", "S") },
                sep(),
                { text: "Print…", key: "⌘P", action: sc("CTRL", "P") }
            ] })
            menus.push({ title: "Edit", items: editMenu(false) })
            menus.push({ title: "View", items: [
                { text: "Reload Page", key: "⌘R", action: sc("CTRL", "R") },
                { text: "Force Reload Page", key: "⇧⌘R", action: sc("CTRL SHIFT", "R") },
                sep(),
                { text: "Actual Size", key: "⌘0", action: sc("CTRL", "0") },
                { text: "Zoom In", key: "⌘+", action: sc("CTRL", "equal") },
                { text: "Zoom Out", key: "⌘-", action: sc("CTRL", "minus") },
                sep(),
                { text: "Developer Tools", key: "⌥⌘I", action: sc("CTRL SHIFT", "I") },
                { text: "View Source", key: "⌥⌘U", action: sc("CTRL", "U") },
                sep(),
                fullscreenItem()
            ] })
            menus.push({ title: "History", items: [
                { text: "Back", key: "⌘[", action: sc("ALT", "left") },
                { text: "Forward", key: "⌘]", action: sc("ALT", "right") },
                { text: "Home", key: "⇧⌘H", action: sc("ALT", "Home") },
                sep(),
                { text: "Reopen Closed Tab", key: "⇧⌘T", action: sc("CTRL SHIFT", "T") },
                { text: "Show All History", key: "⌘Y", action: sc("CTRL", "H") }
            ] })
            menus.push({ title: "Bookmarks", items: [
                { text: "Bookmark This Page…", key: "⌘D", action: sc("CTRL", "D") },
                { text: "Show All Bookmarks", key: "⌥⌘B", action: sc("CTRL SHIFT", isFirefox ? "O" : "B") }
            ] })
        } else if (k === "code") {
            menus.push({ title: "File", items: [
                { text: "New Text File", key: "⌘N", action: sc("CTRL", "N") },
                { text: "New Window", key: "⇧⌘N", action: sc("CTRL SHIFT", "N") },
                sep(),
                { text: "Open…", key: "⌘O", action: sc("CTRL", "O") },
                { text: "Open Recent", key: "⌃R", action: sc("CTRL", "R") },
                sep(),
                { text: "Save", key: "⌘S", action: sc("CTRL", "S") },
                { text: "Save As…", key: "⇧⌘S", action: sc("CTRL SHIFT", "S") },
                { text: "Save All", key: "⌥⌘S", action: sc("CTRL ALT", "S") },
                sep(),
                { text: "Close Editor", key: "⌘W", action: sc("CTRL", "W") },
                { text: "Close Window", key: "⇧⌘W", action: sc("CTRL SHIFT", "W") }
            ] })
            menus.push({ title: "Edit", items: editMenu(false) })
            menus.push({ title: "Selection", items: [
                { text: "Select All", key: "⌘A", action: sc("CTRL", "A") },
                { text: "Expand Selection", key: "⌃⇧⌘→", action: sc("SHIFT ALT", "right") },
                sep(),
                { text: "Copy Line Up", key: "⌥⇧↑", action: sc("SHIFT ALT", "up") },
                { text: "Copy Line Down", key: "⌥⇧↓", action: sc("SHIFT ALT", "down") },
                { text: "Add Cursor Above", key: "⌥⌘↑", action: sc("CTRL ALT", "up") },
                { text: "Add Cursor Below", key: "⌥⌘↓", action: sc("CTRL ALT", "down") }
            ] })
            menus.push({ title: "View", items: [
                { text: "Command Palette…", key: "⇧⌘P", action: sc("CTRL SHIFT", "P") },
                sep(),
                { text: "Explorer", key: "⇧⌘E", action: sc("CTRL SHIFT", "E") },
                { text: "Search", key: "⇧⌘F", action: sc("CTRL SHIFT", "F") },
                { text: "Source Control", key: "⌃⇧G", action: sc("CTRL SHIFT", "G") },
                { text: "Extensions", key: "⇧⌘X", action: sc("CTRL SHIFT", "X") },
                sep(),
                { text: "Terminal", key: "⌃`", action: sc("CTRL", "grave") },
                sep(),
                fullscreenItem()
            ] })
            menus.push({ title: "Go", items: [
                { text: "Back", key: "⌃-", action: sc("CTRL ALT", "minus") },
                { text: "Go to File…", key: "⌘P", action: sc("CTRL", "P") },
                { text: "Go to Symbol…", key: "⇧⌘O", action: sc("CTRL SHIFT", "O") },
                { text: "Go to Definition", key: "F12", action: sc("", "F12") },
                { text: "Go to Line…", key: "⌃G", action: sc("CTRL", "G") }
            ] })
            menus.push({ title: "Run", items: [
                { text: "Start Debugging", key: "F5", action: sc("", "F5") },
                { text: "Run Without Debugging", key: "⌃F5", action: sc("CTRL", "F5") },
                { text: "Stop Debugging", key: "⇧F5", action: sc("SHIFT", "F5") }
            ] })
            menus.push({ title: "Terminal", items: [
                { text: "New Terminal", key: "⌃⇧`", action: sc("CTRL SHIFT", "grave") },
                { text: "Run Task…", action: sc("CTRL SHIFT", "P") }
            ] })
        } else {
            menus.push({ title: "File", items: [
                { text: "New", key: "⌘N", action: sc("CTRL", "N") },
                { text: "Open…", key: "⌘O", action: sc("CTRL", "O") },
                sep(),
                { text: "Close", key: "⌘W", action: sc("CTRL", "W") },
                { text: "Save", key: "⌘S", action: sc("CTRL", "S") },
                { text: "Save As…", key: "⇧⌘S", action: sc("CTRL SHIFT", "S") },
                sep(),
                { text: "Print…", key: "⌘P", action: sc("CTRL", "P") }
            ] })
            menus.push({ title: "Edit", items: editMenu(false) })
            menus.push({ title: "View", items: [
                { text: "Actual Size", key: "⌘0", action: sc("CTRL", "0") },
                { text: "Zoom In", key: "⌘+", action: sc("CTRL", "equal") },
                { text: "Zoom Out", key: "⌘-", action: sc("CTRL", "minus") },
                sep(),
                fullscreenItem()
            ] })
        }
        menus.push({ title: "Window", items: windowMenu() })
        menus.push({ title: "Help", items: helpMenu() })
        for (const m of menus) withRealKeys(m.items)
        return menus
    }

    // Help ▸ Search: every enabled item of the current app's menus, with its path.
    function searchItems(query) {
        const q = query.trim().toLowerCase()
        if (!q) return []
        const out = []
        const walk = (items, path) => {
            for (const it of items) {
                if (it.sep || it.header || it.search) continue
                if (it.submenu) walk(it.submenu, path.concat(it.text))
                else if (it.text && it.text.toLowerCase().includes(q) && it.enabled !== false)
                    out.push(Object.assign({}, it, { path: path.join(" ▸ ") }))
            }
        }
        for (const m of appMenus.slice(0, -1)) walk(m.items, [m.title])
        return out.slice(0, 12)
    }
}
