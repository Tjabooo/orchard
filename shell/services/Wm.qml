pragma Singleton
pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Hyprland
import qs.config

// Windows and apps as macOS sees them: a list of clients (hyprctl clients -j, refreshed on
// every Hyprland event), the frontmost app, and the window actions behind the menus,
// traffic lights, Dock and keyboard shortcuts. Hyprland is driven through its Lua dispatchers.
Singleton {
    id: root

    property var clients: []
    property string activeAddress: ""
    readonly property var activeClient: clients.find(c => c.address === activeAddress) ?? null
    readonly property string activeClass: activeClient ? activeClient["class"] : ""
    // Hidden and minimised windows live on these special workspaces.
    readonly property string hiddenWs: "special:orchard-hidden"
    readonly property string minimizedWs: "special:orchard-minimized"
    property int focusedWorkspace: Hyprland.focusedWorkspace ? Hyprland.focusedWorkspace.id : 1
    property var workspaces: []

    // ---- live client list ------------------------------------------------------------------
    function refresh() { refreshTimer.restart() }
    // Everything floats on a Mac. A window can still end up tiled (it was on a special workspace
    // when orchard came in, or came back from one), and Hyprland draws every floating window over
    // every tiled one, so clicking it would never bring it to the front: float it.
    onClientsChanged: {
        for (const c of clients)
            if (!c.floating && !(c.fullscreen > 0) && c.workspace && c.workspace.id > 0)
                dispatch("hl.dsp.window.float({ action = \"enable\", window = " + sel(c.address) + " })")
    }
    Timer { id: refreshTimer; interval: 40; onTriggered: { clientsProc.running = true; wsProc.running = true } }
    Process {
        id: clientsProc
        command: ["hyprctl", "clients", "-j"]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    root.clients = JSON.parse(text).filter(c => c.mapped && c["class"] !== "" && !c.title.startsWith("orchard-"))
                } catch (e) {}
            }
        }
    }
    Process {
        id: activeProc
        command: ["hyprctl", "activewindow", "-j"]
        stdout: StdioCollector {
            onStreamFinished: {
                try { root.activeAddress = JSON.parse(text).address || "" } catch (e) { root.activeAddress = "" }
            }
        }
    }
    Process {
        id: wsProc
        command: ["hyprctl", "workspaces", "-j"]
        stdout: StdioCollector {
            onStreamFinished: {
                try { root.workspaces = JSON.parse(text).filter(w => w.id > 0).sort((a, b) => a.id - b.id) } catch (e) {}
            }
        }
    }
    Component.onCompleted: { refresh(); activeProc.running = true }

    Connections {
        target: Hyprland
        function onRawEvent(ev) {
            const n = ev.name
            if (n === "activewindowv2") {
                const a = ev.data
                root.activeAddress = (a && a !== ",") ? (a.startsWith("0x") ? a : "0x" + a) : ""
            }
            // an app's own minimise button (xdg-toplevel / X11 request): "ADDRESS,1"
            if (n === "minimized") {
                const [addr, on] = String(ev.data).split(",")
                if (on === "1" && addr) root.minimize({ address: addr.startsWith("0x") ? addr : "0x" + addr })
            }
            if (["openwindow", "closewindow", "movewindowv2", "windowtitlev2", "changefloatingmode",
                 "fullscreen", "activewindowv2", "workspacev2", "createworkspacev2", "destroyworkspacev2",
                 "activespecial", "minimized", "pin", "focusedmonv2"].includes(n))
                root.refresh()
        }
    }

    // A real fullscreen window (a game, a video) on this screen's current workspace that you've
    // switched away from. The menu bar and Dock then come up over it, so they can be used while it runs.
    // Maximised (fullscreen mode 1, a Mac zoom) doesn't count.
    function fullscreenBehind(screen) {
        const m = Hyprland.monitorFor(screen)
        const ws = m && m.activeWorkspace ? m.activeWorkspace.id : null
        if (ws === null) return false
        return clients.some(c => c.fullscreen === 2 && c.workspace.id === ws && c.address !== activeAddress)
    }

    // ---- app helpers -----------------------------------------------------------------------
    function windowsOf(cls) { return clients.filter(c => c["class"] === cls) }
    function visibleWindowsOf(cls) {
        return windowsOf(cls).filter(c => !c.workspace.name.startsWith("special:orchard-"))
    }
    function isHidden(c) { return c.workspace.name === hiddenWs }
    function isMinimized(c) { return c.workspace.name === minimizedWs }
    // Running apps in the order their first window opened (the Dock's order on macOS).
    readonly property var runningClasses: {
        const seen = []
        for (const c of clients.slice().sort((a, b) => (a.pid - b.pid)))
            if (!seen.includes(c["class"])) seen.push(c["class"])
        return seen
    }

    // ---- dispatch --------------------------------------------------------------------------
    function q(s) { return JSON.stringify(String(s)) }              // Lua string literal
    function dispatch(lua) { Hyprland.dispatch(lua) }
    function sel(addr) { return q("address:" + addr) }

    function exec(cmd) { dispatch("hl.dsp.exec_cmd(" + q(cmd) + ")") }
    function focusWindow(c) {
        if (!c) return
        if (c.workspace.name.startsWith("special:orchard-"))
            dispatch("hl.dsp.window.move({ workspace = " + q(focusedWorkspace) + ", window = " + sel(c.address) + " })")
        dispatch("hl.dsp.focus({ window = " + sel(c.address) + " })")
        dispatch("hl.dsp.window.bring_to_top()")   // 0.57: no arguments, acts on the focused window
    }
    // Clicking an app in the Dock / switcher: unhide its windows, then bring the newest forward.
    function activateApp(cls) {
        const wins = windowsOf(cls)
        if (!wins.length) return false
        for (const w of wins) if (isHidden(w)) dispatch("hl.dsp.window.move({ workspace = " + q(focusedWorkspace) + ", window = " + sel(w.address) + " })")
        const shown = wins.filter(w => !isMinimized(w)).sort((a, b) => a.focusHistoryID - b.focusHistoryID)
        focusWindow(shown.length ? shown[0] : wins[0])
        return true
    }
    function closeWindow(c) { if (c) dispatch("hl.dsp.window.close({ window = " + sel(c.address) + " })") }
    function closeActive() { dispatch("hl.dsp.window.close()") }
    function quitApp(cls) { for (const w of windowsOf(cls)) closeWindow(w) }
    function forceQuit(c) { if (c && c.pid > 0) Quickshell.execDetached(["kill", "-9", String(c.pid)]) }
    // The client list is refreshed on events, and Hyprland sends none when a window is moved or
    // resized: ask for the current geometry before animating from it.
    property var freshWaiters: []
    function withFresh(c, fn) {
        freshWaiters.push(list => fn((list && list.find(w => w.address === c.address)) || c))
        if (!freshProc.running) freshProc.running = true
    }
    function flushFresh(list) {
        const ws = freshWaiters
        freshWaiters = []
        for (const w of ws) w(list)
    }
    Process {
        id: freshProc
        command: ["hyprctl", "clients", "-j"]
        stdout: StdioCollector {
            onStreamFinished: {
                let list = null
                try { list = JSON.parse(text) } catch (e) {}
                if (list) root.clients = list.filter(c => c.mapped && c["class"] !== "" && !c.title.startsWith("orchard-"))
                root.flushFresh(list)
            }
        }
        onExited: if (root.freshWaiters.length) root.flushFresh(null)
    }
    function minimize(c) {
        c = c || activeClient
        if (!c) return
        withFresh(c, fresh => minimizeNow(fresh))
    }
    function minimizeNow(c) {
        // remember its Space and screen: restoring puts it back there, like macOS
        if (c.workspace && !String(c.workspace.name).startsWith("special:"))
            minFrom[c.address] = { workspace: c.workspace.name, monitor: c.monitor }
        const go = () => dispatch("hl.dsp.window.move({ workspace = " + q(minimizedWs) + ", window = " + sel(c.address) + ", follow = false })")
        if (!Shell.animateMinimize(c, false, go)) go()
    }
    function hideApp(cls) {
        cls = cls || activeClass
        for (const w of windowsOf(cls)) if (!isMinimized(w))
            dispatch("hl.dsp.window.move({ workspace = " + q(hiddenWs) + ", window = " + sel(w.address) + ", follow = false })")
    }
    function hideOthers(cls) {
        cls = cls || activeClass
        for (const c of runningClasses) if (c !== cls) hideApp(c)
    }
    function showAll() {
        for (const w of clients) if (isHidden(w))
            dispatch("hl.dsp.window.move({ workspace = " + q(focusedWorkspace) + ", window = " + sel(w.address) + ", follow = false })")
    }
    property var minFrom: ({})          // address → { workspace, monitor } it was minimised from
    function unminimize(c) {
        if (c) withFresh(c, fresh => unminimizeNow(fresh))
    }
    function unminimizeNow(c) {
        const from = minFrom[c.address]
        const back = () => {
            delete minFrom[c.address]
            if (!from) { focusWindow(c); return }
            dispatch("hl.dsp.window.move({ workspace = " + q(from.workspace) + ", window = " + sel(c.address) + " })")
            dispatch("hl.dsp.focus({ window = " + sel(c.address) + " })")
            dispatch("hl.dsp.window.bring_to_top()")
        }
        if (!Shell.animateMinimize(c, true, back)) back()
    }
    function toggleZoom(c) {
        c = c || activeClient
        if (c) dispatch("hl.dsp.window.fullscreen({ mode = \"maximized\", window = " + sel(c.address) + " })")
    }
    function toggleFullscreen(c) {
        c = c || activeClient
        if (c) dispatch("hl.dsp.window.fullscreen({ window = " + sel(c.address) + " })")
    }
    function center(c) {
        c = c || activeClient
        if (c) dispatch("hl.dsp.window.center({ window = " + sel(c.address) + " })")
    }
    // Window ▸ Move & Resize: fractions of the usable area of the window's monitor.
    function place(x, y, w, h, c) {
        c = c || activeClient
        if (!c) return
        Quickshell.execDetached([Quickshell.shellDir + "/../bin/orchard", "place", c.address, String(x), String(y), String(w), String(h)])
    }
    // Send a keyboard shortcut to the frontmost window (menu items like Copy, New Tab, Find…).
    function shortcut(mods, key, c) {
        c = c || activeClient
        let s = "hl.dsp.send_shortcut({ mods = " + q(mods) + ", key = " + q(key)
        if (c) s += ", window = " + sel(c.address)
        dispatch(s + " })")
    }
    function workspace(id) { dispatch("hl.dsp.focus({ workspace = " + q(id) + " })") }
    function moveToWorkspace(c, id) {
        if (c) dispatch("hl.dsp.window.move({ workspace = " + q(id) + ", window = " + sel(c.address) + ", follow = false })")
    }
}
