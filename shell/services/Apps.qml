pragma Singleton
pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Io
import qs.config

// Desktop entries as macOS apps: names, icons, launching, and the two apps macOS renames
// (the file manager is "Finder", the terminal is "Terminal").
Singleton {
    id: root

    readonly property var all: DesktopEntries.applications.values
        .filter(e => !e.noDisplay && !e.runInTerminal)
        .sort((a, b) => a.name.localeCompare(b.name))

    // First match wins; override in settings.json ("finder" / "terminal" desktop ids).
    readonly property var finderIds: ["org.gnome.Nautilus", "thunar", "org.kde.dolphin", "nemo", "pcmanfm"]
    readonly property var terminalIds: ["kitty", "com.mitchellh.ghostty", "Alacritty", "org.gnome.Console", "foot", "org.kde.konsole"]
    readonly property var finder: pick(finderIds)
    readonly property var terminal: pick(terminalIds)
    property string defaultBrowser: ""
    Process {
        running: true
        command: ["xdg-settings", "get", "default-web-browser"]
        stdout: StdioCollector { onStreamFinished: root.defaultBrowser = text.trim().replace(/\.desktop$/, "") }
    }
    readonly property var settingsApp: ({ id: "orchard:settings", name: "System Settings", icon: "preferences-system" })

    // Some apps register a hidden helper entry under their own window class (T3 Code writes a
    // NoDisplay URL handler "com.t3tools.T3Code.desktop" on every start). Launching that helper
    // skips the real launcher's env and flags, so a hidden entry resolves to the visible entry
    // that claims its id as StartupWMClass, when there is one.
    function visible(e) {
        if (!e || !e.noDisplay) return e
        const id = e.id.toLowerCase()
        return all.find(a => a.startupClass && a.startupClass.toLowerCase() === id) ?? e
    }
    function byId(id) { return visible(DesktopEntries.byId(id)) }

    function pick(ids) {
        for (const id of ids) {
            const e = byId(id)
            if (e) return e
        }
        return null
    }

    // Window class -> desktop entry (cached; Hyprland classes rarely match ids exactly).
    property var _cache: ({})
    function entryFor(cls) {
        if (!cls) return null
        if (isWrapper(cls)) return wrappedEntry(cls)
        if (_cache[cls] !== undefined) return _cache[cls]
        let e = byId(cls) || byId(cls.toLowerCase())
            || visible(DesktopEntries.heuristicLookup(cls))
        _cache[cls] = e || null
        return _cache[cls]
    }
    Connections {
        target: DesktopEntries
        function onApplicationsChanged() { root._cache = {} }
    }

    // Windows whose class names a wrapper, not the app inside it (a game run in gamescope):
    // the app is found by the window's title instead ("Counter-Strike 2" -> Steam's
    // "Counter-Strike 2.desktop" and its logo). Not cached: the title can change.
    function isWrapper(cls) { return /^gamescope$/i.test(cls) }
    function wrappedEntry(cls) {
        const w = Wm.clients.find(c => c["class"] === cls && c.title)
        if (!w) return null
        const t = w.title.trim().toLowerCase()
        return all.find(e => e.name.toLowerCase() === t) ?? null
    }
    // Steam games under XWayland are steam_app_<appid>; Steam installs their icon as steam_icon_<appid>.
    function steamIcon(cls) {
        const m = /^steam_app_(\d+)$/.exec(cls || "")
        return m ? "steam_icon_" + m[1] : ""
    }

    function isFinder(cls) {
        const e = entryFor(cls)
        return !!(e && finder && e.id === finder.id) || /^(org\.gnome\.nautilus|thunar|org\.kde\.dolphin|nemo|pcmanfm)$/i.test(cls)
    }
    function isTerminal(cls) {
        const e = entryFor(cls)
        return !!(e && terminal && e.id === terminal.id) || /^(kitty|alacritty|foot|com\.mitchellh\.ghostty|org\.gnome\.console|org\.kde\.konsole|xterm)$/i.test(cls)
    }
    function nameFor(cls) {
        if (!cls) return "Finder"
        if (/^(org\.quickshell|quickshell)$/i.test(cls)) return "System Settings"
        if (isFinder(cls)) return "Finder"
        if (isTerminal(cls)) return "Terminal"
        const e = entryFor(cls)
        if (e) return e.name
        const tail = cls.split(".").pop()
        return tail.charAt(0).toUpperCase() + tail.slice(1)
    }
    function iconNameFor(cls) {
        if (isFinder(cls)) return "file-manager"
        if (isTerminal(cls)) return "utilities-terminal"
        const e = entryFor(cls)
        return e && e.icon ? e.icon : (steamIcon(cls) || cls || "application-x-executable")
    }
    function icon(name) {
        if (!name) return Quickshell.iconPath("application-x-executable", true)
        if (name.startsWith("/")) return "file://" + name
        return Quickshell.iconPath(name, "application-x-executable")
    }
    // the name shown for a desktop entry (the chosen file manager / terminal get macOS names)
    function displayName(e) {
        if (!e) return ""
        if (finder && e.id === finder.id) return "Finder"
        if (terminal && e.id === terminal.id) return "Terminal"
        return e.name
    }
    function iconFor(cls) { return icon(iconNameFor(cls)) }
    function entryIcon(e) {
        if (!e) return icon("")
        if (finder && e.id === finder.id) return icon("file-manager")
        if (terminal && e.id === terminal.id) return icon("utilities-terminal")
        return icon(e.icon)
    }

    // Launch through Hyprland so window rules and the session environment apply.
    function launch(e) {
        if (!e) return
        e = typeof e === "string" ? byId(e) : visible(e)
        if (!e) return
        const cmd = e.command.map(a => "'" + String(a).replace(/'/g, "'\\''") + "'").join(" ")
        Wm.exec(e.workingDirectory ? "cd '" + e.workingDirectory + "' && " + cmd : cmd)
        noteRecent(e.id)
    }
    function launchId(id) {
        if (id === "orchard:settings") { Shell.openSettings(""); return }
        if (id === "orchard:launchpad") { Shell.toggleLaunchpad(); return }
        launch(byId(id))
    }
    // Finder = the default file manager, launched directly: xdg-open hands URIs like trash:///
    // to whatever claims the scheme (often nobody, so the browser).
    function openFinder(path) {
        const p = JSON.stringify(path || Settings.home)
        Wm.exec("sh -c 'fm=$(xdg-mime query default inode/directory); if [ -n \"$fm\" ]; then exec gtk-launch \"${fm%.desktop}\" \"$1\"; else exec xdg-open \"$1\"; fi' _ " + p)
    }
    function openTerminal() { if (terminal) launch(terminal) }

    function noteRecent(id) {
        let r = Settings.s.recentApps.filter(x => x !== id)
        r.unshift(id)
        Settings.s.recentApps = r.slice(0, 10)
    }

    // Open the app of a window class (Dock click on a pinned app that isn't running).
    function openOrActivate(id) {
        const e = byId(id)
        const cls = e ? (e.startupClass || e.id) : id
        if (Wm.activateApp(cls)) return
        const running = Wm.runningClasses.find(c => entryFor(c) && e && entryFor(c).id === e.id)
        if (running && Wm.activateApp(running)) return
        launchId(id)
    }
}
