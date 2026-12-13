pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

// macOS Tahoe look: system colours, materials (glass), type and metrics.
Singleton {
    id: root

    property date now: new Date()
    Timer { interval: 30000; running: true; repeat: true; onTriggered: root.now = new Date() }

    readonly property string appearance: Settings.s.appearance
    readonly property bool dark: appearance === "dark"
        || (appearance === "auto" && (now.getHours() < 7 || now.getHours() >= 19))

    // ---- accent -------------------------------------------------------------------------
    // current wallpaper as a URL (the Tahoe day/night pair unless a picture is chosen)
    readonly property string wallpaperUrl: {
        const w = Settings.s.wallpaper
        if (!w) return "file://" + Settings.dataDir + "/wallpapers/" + (dark ? "MacTahoe-night.jpeg" : "MacTahoe-day.jpeg")
        return w.startsWith("/") ? "file://" + w : w
    }
    readonly property var accents: ({
        multicolor: dark ? "#0091ff" : "#0088ff",
        blue:       dark ? "#0091ff" : "#0088ff",
        purple:     dark ? "#a550a7" : "#953d96",
        pink:       dark ? "#f74f9e" : "#e8467c",
        red:        dark ? "#ff5257" : "#e0383e",
        orange:     dark ? "#f7821b" : "#f7821b",
        yellow:     dark ? "#ffc600" : "#fcb827",
        green:      dark ? "#62ba46" : "#62ba46",
        graphite:   dark ? "#8c8c8c" : "#8c8c8c"
    })
    readonly property color accent: accents[Settings.s.accent] || accents.blue
    readonly property color accentText: "#ffffff"

    // ---- text ---------------------------------------------------------------------------
    readonly property color text:       dark ? Qt.rgba(1, 1, 1, 0.88) : Qt.rgba(0, 0, 0, 0.85)
    readonly property color textSecondary: dark ? Qt.rgba(1, 1, 1, 0.55) : Qt.rgba(0, 0, 0, 0.5)
    readonly property color textTertiary:  dark ? Qt.rgba(1, 1, 1, 0.25) : Qt.rgba(0, 0, 0, 0.26)
    readonly property color textDisabled:  dark ? Qt.rgba(1, 1, 1, 0.25) : Qt.rgba(0, 0, 0, 0.25)

    // ---- materials ----------------------------------------------------------------------
    // Hyprland blurs everything behind these layers; the fill only tints the glass and
    // widgets/Glass.qml adds the Liquid Glass rim + lens band on top.
    readonly property bool solid: Settings.s.reduceTransparency
    // hyprglass (`orchard glass on`) bends the light behind the layers: the shell's own rim
    // steps back so the two don't stack
    property bool glassPlugin: false
    function refreshGlassPlugin() { glassFlag.reload() }
    FileView {
        id: glassFlag
        path: Settings.configDir + "/glass-plugin"
        printErrors: false
        onLoaded: root.glassPlugin = true
        onLoadFailed: root.glassPlugin = false
    }
    readonly property color menu:        solid ? (dark ? "#2a2a2c" : "#ececec")
                                               : (dark ? Qt.rgba(0.12, 0.12, 0.13, glassPlugin ? 0.40 : 0.56) : Qt.rgba(0.97, 0.97, 0.98, glassPlugin ? 0.45 : 0.60))
    readonly property color popover:     solid ? (dark ? "#2a2a2c" : "#f0f0f0")
                                               : (dark ? Qt.rgba(0.11, 0.11, 0.12, glassPlugin ? 0.36 : 0.50) : Qt.rgba(0.96, 0.96, 0.97, glassPlugin ? 0.40 : 0.52))
    readonly property color hud:         dark ? Qt.rgba(0.10, 0.10, 0.11, 0.62) : Qt.rgba(0.97, 0.97, 0.98, 0.66)
    readonly property color dock:        solid ? (dark ? "#323234" : "#e6e6e6")
                                               : (dark ? Qt.rgba(0.17, 0.17, 0.18, glassPlugin ? 0.13 : 0.28) : Qt.rgba(1, 1, 1, glassPlugin ? 0.13 : 0.20))
    readonly property color module:      dark ? Qt.rgba(1, 1, 1, 0.10) : Qt.rgba(1, 1, 1, 0.55)
    readonly property color moduleHover: dark ? Qt.rgba(1, 1, 1, 0.16) : Qt.rgba(1, 1, 1, 0.75)
    readonly property color fill:        dark ? Qt.rgba(1, 1, 1, 0.10) : Qt.rgba(0, 0, 0, 0.05)
    readonly property color fillStrong:  dark ? Qt.rgba(1, 1, 1, 0.18) : Qt.rgba(0, 0, 0, 0.10)
    readonly property color separator:   dark ? Qt.rgba(1, 1, 1, 0.12) : Qt.rgba(0, 0, 0, 0.10)
    // the hairline + inner highlight that make Tahoe glass read as glass
    readonly property color rim:         dark ? Qt.rgba(1, 1, 1, 0.16) : Qt.rgba(1, 1, 1, 0.75)
    readonly property color outline:     dark ? Qt.rgba(0, 0, 0, 0.55) : Qt.rgba(0, 0, 0, 0.14)
    readonly property color shadow:      Qt.rgba(0, 0, 0, dark ? 0.55 : 0.28)

    // windows (System Settings, About This Mac, dialogs)
    readonly property color window:      dark ? "#1e1e1e" : "#ffffff"
    readonly property color sidebar:     dark ? Qt.rgba(0.16, 0.16, 0.17, 0.80) : Qt.rgba(0.93, 0.93, 0.94, 0.80)
    // Liquid Glass windows (System Settings, About): translucent body Hyprland blurs, with a
    // floating glass sidebar on top
    readonly property color windowGlass: solid ? window
                                               : (dark ? Qt.rgba(0.11, 0.11, 0.12, glassPlugin ? 0.58 : 0.80) : Qt.rgba(0.985, 0.985, 0.99, glassPlugin ? 0.62 : 0.82))
    readonly property color sidebarGlass: solid ? sidebar
                                                : (dark ? Qt.rgba(1, 1, 1, 0.06) : Qt.rgba(1, 1, 1, 0.50))
    readonly property color group:       dark ? Qt.rgba(1, 1, 1, 0.05) : Qt.rgba(0, 0, 0, 0.035)
    readonly property color groupBorder: dark ? Qt.rgba(1, 1, 1, 0.07) : Qt.rgba(0, 0, 0, 0.06)
    readonly property color control:     dark ? Qt.rgba(1, 1, 1, 0.16) : "#ffffff"
    readonly property color controlBorder: dark ? Qt.rgba(1, 1, 1, 0.08) : Qt.rgba(0, 0, 0, 0.12)
    readonly property color switchOff:   dark ? Qt.rgba(1, 1, 1, 0.16) : Qt.rgba(0, 0, 0, 0.09)

    // traffic lights
    readonly property color close:    "#ff5f57"
    readonly property color minimize: "#febc2e"
    readonly property color zoom:     "#28c840"
    readonly property color lightsIdle: dark ? Qt.rgba(1, 1, 1, 0.18) : Qt.rgba(0, 0, 0, 0.14)

    readonly property color red:    dark ? "#ff453a" : "#ff3b30"
    readonly property color green:  dark ? "#30d158" : "#34c759"
    readonly property color orange: dark ? "#ff9f0a" : "#ff9500"
    readonly property color yellow: dark ? "#ffd60a" : "#ffcc00"

    // ---- menu bar -----------------------------------------------------------------------
    // Tahoe has no menu bar background: the text colour follows the wallpaper behind it.
    property real wallpaperTopLuma: 0.3
    readonly property bool barLight: Settings.s.menuBarBackground ? !dark : wallpaperTopLuma > 0.58
    readonly property color barText: barLight ? Qt.rgba(0, 0, 0, 0.86) : Qt.rgba(1, 1, 1, 0.96)
    readonly property color barTextDim: barLight ? Qt.rgba(0, 0, 0, 0.45) : Qt.rgba(1, 1, 1, 0.5)
    readonly property color barHighlight: barLight ? Qt.rgba(0, 0, 0, 0.10) : Qt.rgba(1, 1, 1, 0.22)
    readonly property color barBackground: dark ? Qt.rgba(0.08, 0.08, 0.09, 0.55) : Qt.rgba(1, 1, 1, 0.55)

    // ---- type ---------------------------------------------------------------------------
    readonly property string font: "SF Pro Text"
    readonly property string fontDisplay: "SF Pro Display"
    readonly property string fontRounded: "SF Pro Rounded"
    readonly property string fontMono: "SF Mono"
    readonly property string appleLogo: ""

    // ---- metrics (logical px = macOS points) ---------------------------------------------
    readonly property int barHeight: 25
    readonly property int menuRadius: 12
    readonly property int menuItemHeight: 24
    readonly property int menuItemRadius: 7
    readonly property int menuPad: 5
    readonly property int popoverRadius: 22
    readonly property int moduleRadius: 18
    readonly property int windowRadius: 16

    // ---- motion -------------------------------------------------------------------------
    readonly property int fast: 120
    readonly property int medium: 220
    readonly property int slow: 380
}
