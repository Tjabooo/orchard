import QtQuick
import Quickshell
import Quickshell.Hyprland
import qs.config

// Hyprland binds reach the shell through global shortcuts: hl.dsp.global("orchard:<name>").
Item {
    component G: GlobalShortcut { appid: "orchard" }

    G { name: "spotlight";      onPressed: Shell.toggleSpotlight() }
    G { name: "emoji";          onPressed: Shell.openSpotlight("emoji") }
    G { name: "clipboard";      onPressed: Shell.spotlightOpen && Shell.spotlightQuery === "clipboard" ? Shell.spotlightOpen = false : Shell.openSpotlight("clipboard") }
    G { name: "launchpad";      onPressed: Shell.toggleLaunchpad() }
    G { name: "mission";        onPressed: Shell.toggleMission() }
    G { name: "appExpose";      onPressed: { Shell.exposeApp = Wm.activeClass; Shell.toggleMission() } }
    G { name: "switcherNext";   onPressed: Shell.switcherStep(1) }
    G { name: "switcherPrev";   onPressed: Shell.switcherStep(-1) }
    G { name: "switcherCommit"; onPressed: Shell.switcherCommit() }
    G { name: "switcherCancel"; onPressed: { if (Shell.switcherOpen) Shell.switcherOpen = false; else Shell.closeAll() } }
    G { name: "forceQuit";      onPressed: { Shell.closeAll(); Shell.forceQuitOpen = true } }
    G { name: "logout";         onPressed: Shell.confirm("logout") }
    G { name: "toggleDock";     onPressed: Settings.s.dockAutohide = !Settings.s.dockAutohide }
    G { name: "screenshotBar";  onPressed: { Shell.closeAll(); Shell.screenshotBarOpen = true } }
    G { name: "hideApp";        onPressed: Wm.hideApp("") }
    G { name: "hideOthers";     onPressed: Wm.hideOthers("") }
    G { name: "minimize";       onPressed: Wm.minimize(null) }
    G { name: "controlCenter";  onPressed: Shell.togglePopup("cc", Quickshell.screens[0], 0, 99999) }
    G { name: "notifications";  onPressed: Shell.togglePopup("nc", Quickshell.screens[0], 0, 99999) }

    // Light/Dark reaches GTK, icons, Hyprland borders and Terminal windows too
    Connections {
        target: Theme
        function onDarkChanged() { Quickshell.execDetached([Shell.bin + "orchard", "appearance", Theme.dark ? "dark" : "light"]) }
    }
    Component.onCompleted: Quickshell.execDetached([Shell.bin + "orchard", "appearance", Theme.dark ? "dark" : "light"])
}
