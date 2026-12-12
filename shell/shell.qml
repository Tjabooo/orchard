//@ pragma IconTheme MacTahoe
//@ pragma UseQApplication
//@ pragma Env QT_QUICK_FLICKABLE_WHEEL_DECELERATION=10000
pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import qs.config
import qs.services
import qs.bar
import qs.desktop
import qs.dock
import qs.overlays
import qs.settings

// orchard: a macOS Tahoe desktop for Hyprland.
ShellRoot {
    Variants { model: Quickshell.screens; Desktop {} }
    Variants { model: Quickshell.screens; MenuBar {} }
    Variants { model: Quickshell.screens; Dock {} }
    Variants { model: Quickshell.screens; PopupLayer {} }
    Variants { model: Quickshell.screens; Banners {} }
    Variants { model: Quickshell.screens; Spotlight {} }
    Variants { model: Quickshell.screens; AppSwitcher {} }
    Variants { model: Quickshell.screens; Osd {} }
    Variants { model: Quickshell.screens; ScreenshotThumb {} }
    Variants { model: Quickshell.screens; ScreenshotBar {} }
    Variants { model: Quickshell.screens; MinimizeFx {} }
    Variants { model: Quickshell.screens; Dialogs {} }
    Variants { model: Quickshell.screens; MissionControl {} }
    Variants { model: Quickshell.screens; Launchpad {} }

    SystemSettings {}
    AboutMac {}

    // live-reload while editing, but never show Quickshell's own reload banner
    Connections {
        target: Quickshell
        function onReloadCompleted() { Quickshell.inhibitReloadPopup() }
        function onReloadFailed() { Quickshell.inhibitReloadPopup() }
    }

    Ipc {}
    Globals {}
}
