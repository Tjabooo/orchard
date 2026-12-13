import QtQuick
import Quickshell
import Quickshell.Io
import qs.config

// `orchard ipc <target> <fn>` / `qs ipc call …` entry points used by the Hyprland binds.
Item {
    IpcHandler {
        target: "shell"
        function spotlight(): void { Shell.toggleSpotlight() }
        function glassPlugin(): void { Theme.refreshGlassPlugin() }
        function launchpad(): void { Shell.toggleLaunchpad() }
        function mission(): void { Shell.toggleMission() }
        function forceQuit(): void { Shell.closeAll(); Shell.forceQuitOpen = true }
        function settings(pane: string): void { Shell.openSettings(pane) }
        function about(): void { Shell.openAbout("") }
        function launch(id: string): void { Apps.launchId(id) }
        function controlCenter(): void { Shell.togglePopup("cc", Shell.mainScreen, 0, 99999) }
        function notifications(): void { Shell.togglePopup("nc", Shell.mainScreen, 0, 99999) }
        function confirm(kind: string): void { Shell.confirm(kind) }
        function screenshotBar(): void { Shell.closeAll(); Shell.screenshotBarOpen = true }
        function close(): void { Shell.closeAll() }
        function popup(id: string, x: real): void { Shell.openPopup(id, Shell.mainScreen, x, x + 30) }
        function appearance(mode: string): void { Settings.s.appearance = mode }
        function dock(): void { Settings.s.dockAutohide = !Settings.s.dockAutohide }
        function screenShared(): bool { return Notifs.screenShared }
        function screenReaders(): string { return Notifs.screenReaders.join(", ") }
    }
    IpcHandler {
        target: "switcher"
        function next(): void { Shell.switcherStep(1) }
        function prev(): void { Shell.switcherStep(-1) }
        function commit(): void { Shell.switcherCommit() }
        function cancel(): void { Shell.switcherOpen = false }
    }
    IpcHandler {
        target: "osd"
        function volume(): void { Shell.showOsd("volume") }
        function brightness(): void { Sys.refreshBrightness(); Shell.showOsd("brightness") }
        function keyboard(): void { Shell.showOsd("keyboard") }
    }
    IpcHandler {                         // one window by address ("0x…"), not the focused one
        target: "window"
        function minimize(address: string): void { const c = Wm.clients.find(w => w.address === address); if (c) Wm.minimize(c) }
        function restore(address: string): void { const c = Wm.clients.find(w => w.address === address); if (c) Wm.unminimize(c) }
    }
    IpcHandler {
        target: "shot"
        function show(path: string): void { Shell.showShot(path) }
    }
}
