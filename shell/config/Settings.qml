pragma Singleton
pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Io

// Everything the user can change (System Settings writes here). Lives in
// ~/.config/orchard/settings.json and is reloaded when the file changes.
Singleton {
    id: root

    readonly property alias s: adapter
    readonly property string home: Quickshell.env("HOME")
    readonly property string configDir: (Quickshell.env("XDG_CONFIG_HOME") || home + "/.config") + "/orchard"
    readonly property string dataDir: (Quickshell.env("XDG_DATA_HOME") || home + "/.local/share") + "/orchard"
    readonly property string stateDir: (Quickshell.env("XDG_STATE_HOME") || home + "/.local/state") + "/orchard"
    readonly property string userName: Quickshell.env("USER")
    property string fullName: userName
    property bool loaded: false

    function save() { file.writeAdapter() }

    FileView {
        id: file
        path: root.configDir + "/settings.json"
        watchChanges: true
        onFileChanged: reload()
        onLoaded: root.loaded = true
        onLoadFailed: err => {
            if (err === FileViewError.FileNotFound) { writeAdapter(); root.loaded = true }
        }
        onAdapterUpdated: writeAdapter()

        JsonAdapter {
            id: adapter
            // Appearance
            property string appearance: "auto"      // light | dark | auto (light 07–19)
            property string accent: "blue"          // multicolor | blue | purple | pink | red | orange | yellow | green | graphite
            property string highlight: "accent"
            property string wallpaper: ""           // empty = the Tahoe day/night pair
            property bool wallpaperDynamic: true    // day/night pair follows appearance
            property bool reduceTransparency: false
            // Menu bar
            property bool menuBarBackground: false  // Tahoe draws no menu bar background by default
            property bool batteryPercent: false
            property bool clock24: true
            property bool clockSeconds: false
            property bool clockDate: true
            property bool clockWeekday: true
            property bool showSpotlight: true
            property bool showWifi: true
            property bool showBluetooth: false
            property bool showSound: false
            property bool showMic: true
            property string mainScreen: ""        // connector (e.g. "DP-1") with the Dock and banners; empty = the first screen
            property bool showVpn: true             // only when the mullvad CLI is installed
            // mic button in the menu bar: empty = mute the default input with wpctl; set these to
            // use your own mic tool (status output containing "mute" = muted)
            property string micStatusCmd: ""
            property string micToggleCmd: ""
            property bool showInput: true
            property bool showNowPlaying: false
            // Dock
            property int dockSize: 52
            property bool dockMagnify: true
            property int dockMagnifySize: 92
            property bool dockAutohide: false
            property bool dockRecents: true
            property bool dockIndicators: true
            property bool dockAnimateOpen: true
            property string dockMinimizeEffect: "genie"
            property list<string> dockPinned: []
            // Desktop
            property bool desktopIcons: true
            property bool clickWallpaperToReveal: false
            // Windows
            property bool doubleClickZoom: true
            property bool tileByDefault: false
            // Notifications
            property bool doNotDisturb: false
            property bool hideChatWhenSharing: true   // no Discord banners while the screen is shared
            // Screenshots
            property string screenshotDir: ""       // empty = ~/Desktop
            property bool screenshotThumbnail: true
            // Spotlight
            property list<string> recentApps: []
            // Lock screen
            property int lockAfterMinutes: 5
            property int displayOffMinutes: 10
            // Sounds
            property bool uiSounds: true
            // Trackpad / mouse (applied to Hyprland live and through runtime.lua at login)
            property bool naturalScroll: true
            property bool tapToClick: true
            property real pointerSpeed: 0
        }
    }

    // Hyprland-side settings: ~/.config/orchard/runtime.lua (read by orchard.lua) + live eval
    function applyInput() {
        const lua = "return { input = { sensitivity = " + adapter.pointerSpeed.toFixed(2)
            + ", touchpad = { natural_scroll = " + adapter.naturalScroll + ", tap_to_click = " + adapter.tapToClick + " } } }\n"
        runtime.setText(lua)
        Quickshell.execDetached(["hyprctl", "eval", "hl.config({ input = { sensitivity = " + adapter.pointerSpeed.toFixed(2)
            + ", touchpad = { natural_scroll = " + adapter.naturalScroll + ", tap_to_click = " + adapter.tapToClick + " } } })"])
    }
    FileView { id: runtime; path: root.configDir + "/runtime.lua"; blockWrites: false; printErrors: false }
    // user picture: ~/.face (or ~/.face.icon), else initials
    property string faceIcon: ""
    Process {
        running: true
        command: ["sh", "-c", "for f in \"$HOME/.face\" \"$HOME/.face.icon\"; do [ -s \"$f\" ] && { echo \"$f\"; break; }; done"]
        stdout: StdioCollector { onStreamFinished: if (text.trim()) root.faceIcon = "file://" + text.trim() }
    }

    Process {
        running: true
        command: ["getent", "passwd", root.userName]
        stdout: StdioCollector {
            onStreamFinished: {
                const gecos = (text.split(":")[4] || "").split(",")[0].trim()
                if (gecos) root.fullName = gecos
            }
        }
    }
}
