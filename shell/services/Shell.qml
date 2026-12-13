pragma Singleton
pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Hyprland
import qs.config

// What is open right now (menus, Spotlight, Mission Control, dialogs …) and the
// system actions behind the Apple menu.
Singleton {
    id: root

    // ---- bar popups (menus, Control Center, status menus) -----------------------------------
    // the "main display" (Dock, banners, Alt+Tab, Spotlight …): Settings.mainScreen, else the first
    // screen. Output order can change when the compositor restarts, so set it on multi-screen setups.
    readonly property var mainScreen: {
        const want = Settings.s.mainScreen
        const list = Quickshell.screens
        for (let i = 0; i < list.length; i++) if (want && list[i].name === want) return list[i]
        return list.length ? list[0] : null
    }
    property string popup: ""            // "apple" | "app:N" | "cc" | "nc" | "wifi" | "battery" | "bt" | "sound" | "input" | "tray:N" | "media"
    property var popupScreen: null
    property real popupX: 0              // left edge of the menu title that opened it
    property real popupRight: 0          // right edge (status menus hang off it)
    property var popupData: null
    property bool menuMode: false
    property int walkRequest: -99        // keyboard ←/→ in a menu: index of the next title (-1 = Apple)        // a menu-bar menu is open: hovering other titles switches
    function openPopup(id, screen, x, right, data) {
        popupScreen = screen; popupX = x; popupRight = right ?? x; popupData = data ?? null
        popup = id
        menuMode = id === "apple" || id.startsWith("app:") || id.startsWith("tray:")
    }
    function togglePopup(id, screen, x, right, data) {
        if (popup === id && popupScreen === screen) closePopup()
        else openPopup(id, screen, x, right, data)
    }
    function closePopup() { popup = ""; menuMode = false; popupData = null }
    // right-click menus (Desktop, Dock): items at a point
    property real popupY: 0
    property bool popupAbove: false      // true: popupY is the menu's bottom edge (Dock menus)
    function contextMenu(screen, x, y, items, above) {
        popupScreen = screen; popupX = x; popupY = y; popupData = items; popupAbove = !!above
        menuMode = false
        popup = "ctx"
    }

    // ---- minimise / restore animation (overlays/MinimizeFx.qml) -------------------------------
    property var docks: ({})             // screen name → Dock (registers itself)
    property var minFx: null             // { screen, address, x, y, w, h, tx, ty, tw, restore, swap }
    function animateMinimize(c, restore, swap) {
        if (minFx || !c || !c.at || !c.size) return false
        // the window's own screen (restore: the screen it was minimised from); no visible Dock
        // there (it only shows on the primary screen) = no animation, just do it
        const monId = restore && Wm.minFrom[c.address] ? Wm.minFrom[c.address].monitor : c.monitor
        const mon = Hyprland.monitors.values.find(m => m.id === monId)
        if (!mon) return false
        const screen = mon.name
        const dock = docks[screen]
        if (!dock || !dock.minTarget || !dock.visible) return false
        const sm = Hyprland.monitors.values.find(m => m.name === screen) || mon
        const t = dock.minTarget(c.address, restore)
        minFx = { screen: screen, address: c.address, x: c.at[0] - sm.x, y: c.at[1] - sm.y,
                  w: c.size[0], h: c.size[1], tx: t.x, ty: t.y, tw: t.w, restore: restore, swap: swap }
        return true
    }

    // still frames of minimised windows (grabbed by MinimizeFx on the way in): the Dock shows
    // them as the window's tile and restore plays the genie backwards from them, since a window
    // parked on the special workspace isn't rendered and can't be captured
    property var minShots: ({})          // address → ItemGrabResult (keeps the image alive)
    property int minShotsRev: 0
    function minShot(addr) { minShotsRev; const r = minShots[addr]; return r ? String(r.url) : "" }
    function setMinShot(addr, res) { minShots[addr] = res; minShotsRev++ }
    function dropMinShot(addr) { if (minShots[addr]) { delete minShots[addr]; minShotsRev++ } }

    // Dock icon being dragged, drawn by MinimizeFx above everything:
    // { screen, icon, size, x, y (icon centre, screen coords), mode: drag|settle|poof|fade, out }
    property var dockDrag: null

    // ---- full-screen overlays ----------------------------------------------------------------
    property bool spotlightOpen: false
    property string spotlightQuery: ""
    property bool launchpadOpen: false
    property bool missionOpen: false
    property string exposeApp: ""        // App Exposé: Mission Control for one app
    property bool switcherOpen: false
    property bool forceQuitOpen: false
    property bool screenshotBarOpen: false
    property string dialog: ""           // "restart" | "shutdown" | "logout" | "switch"
    property bool aboutOpen: false
    property string aboutApp: ""
    property bool settingsOpen: false
    property string settingsPane: "appearance"

    function closeAll() {
        closePopup(); spotlightOpen = false; launchpadOpen = false; missionOpen = false
        switcherOpen = false; forceQuitOpen = false; screenshotBarOpen = false; dialog = ""
    }
    function openSpotlight(q) { closeAll(); spotlightQuery = q || ""; spotlightOpen = true }
    function toggleSpotlight() { if (spotlightOpen) spotlightOpen = false; else openSpotlight("") }
    function toggleLaunchpad() { const o = launchpadOpen; closeAll(); launchpadOpen = !o }
    function toggleMission() { const o = missionOpen; closeAll(); missionOpen = !o; if (o) exposeApp = "" }
    function openAbout(app) { closePopup(); aboutApp = app || ""; aboutOpen = true }
    function openSettings(pane) { closePopup(); if (pane) settingsPane = pane; settingsOpen = true }
    function confirm(kind) { closeAll(); dialog = kind }

    // ---- Alt+Tab app switcher------------------------------------------------------------------
    property int switcherIndex: 0
    property var switcherApps: []
    function switcherStep(d) {
        if (!switcherOpen) {
            const order = Wm.clients.slice().sort((a, b) => a.focusHistoryID - b.focusHistoryID)
            const apps = []
            for (const c of order) if (!apps.includes(c["class"])) apps.push(c["class"])
            if (!apps.length) return
            switcherApps = apps
            switcherIndex = apps.length > 1 ? (d > 0 ? 1 : apps.length - 1) : 0
            closePopup()
            switcherOpen = true
        } else {
            switcherIndex = (switcherIndex + d + switcherApps.length) % switcherApps.length
        }
    }
    function switcherCommit() {
        if (!switcherOpen) return
        switcherPick = switcherApps[switcherIndex] || ""
        switcherOpen = false
        // the switcher holds the keyboard while open; when it closes Hyprland hands focus back to
        // the window that had it, so activate the pick only after the overlay is gone
        if (switcherPick) switcherActivate.restart()
    }
    property string switcherPick: ""
    property Timer switcherActivate: Timer {
        interval: 40
        onTriggered: if (root.switcherPick) Wm.activateApp(root.switcherPick)
    }

    // ---- volume / brightness HUD -----------------------------------------------------------
    property string osd: ""
    property int osdSerial: 0
    function showOsd(kind) { osd = kind; osdSerial++ }

    // ---- screenshot thumbnail --------------------------------------------------------------
    property string shot: ""
    property int shotSerial: 0
    function showShot(path) { shot = path; shotSerial++ }

    // ---- power / session ----------------------------------------------------------------------
    readonly property string bin: Quickshell.shellDir + "/../bin/"
    function power(what) {
        closeAll()
        Quickshell.execDetached([bin + "orchard", "power", what])
    }

    // ---- rice switching (the Apple menu's last item) -----------------------------------------
    property string otherRice: ""
    property string otherRiceLabel: "previous desktop"
    Process {
        running: true
        command: [root.bin + "rice", "previous"]
        stdout: StdioCollector {
            onStreamFinished: {
                const name = text.trim()
                root.otherRice = name
                if (name) root.otherRiceLabel = name.charAt(0).toUpperCase() + name.slice(1)
            }
        }
    }
    // rice runs from Hyprland, not from here: the switch stops orchard-session.target, which kills
    // everything in this service's cgroup (a detached child too), so rice died half-way through
    function switchRice() {
        const cmd = "'" + bin + "rice' switch '" + otherRice + "'"
        Quickshell.execDetached(["hyprctl", "dispatch", "hl.dsp.exec_cmd(" + JSON.stringify(cmd) + ")"])
    }

    // ---- sounds ----------------------------------------------------------------------------
    function sound(name) {
        if (!Settings.s.uiSounds) return
        Quickshell.execDetached([bin + "orchard", "sound", name])
    }
}
