pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Effects
import Qt.labs.folderlistmodel
import Quickshell
import Quickshell.Hyprland
import Quickshell.Io
import Quickshell.Networking
import qs.config
import qs.services
import qs.widgets

// System Settings: a real window with the Tahoe sidebar and working panes.
FloatingWindow {
    id: win
    title: "System Settings"
    visible: Shell.settingsOpen
    implicitWidth: 760
    implicitHeight: 640
    minimumSize: Qt.size(640, 460)
    color: "transparent"
    onVisibleChanged: if (!visible) Shell.settingsOpen = false

    property string pane: Shell.settingsPane
    property var history: []
    function go(p) { if (p !== pane) { history.push(pane); Shell.settingsPane = p } }
    // Quickshell screens report logical (scaled) size; Hyprland knows the panel's real mode.
    function nativeRes(s, sep) {
        const m = Hyprland.monitorFor(s)
        return m && m.width > 0 ? m.width + sep + m.height : s.width + sep + s.height
    }
    function scaledNote(s) {
        const m = Hyprland.monitorFor(s)
        return m && m.scale && Math.abs(m.scale - 1) > 0.01 ? "  ·  looks like " + s.width + " × " + s.height + " (" + (+m.scale.toFixed(2)) + "×)" : ""
    }
    Connections { target: Shell; function onSettingsPaneChanged() { win.pane = Shell.settingsPane } }

    readonly property var panes: [
        { id: "wifi", t: "Wi-Fi", g: "wifi", c: "#0a84ff" },
        { id: "bluetooth", t: "Bluetooth", g: "bluetooth", c: "#0a84ff" },
        { id: "network", t: "Network", g: "globe", c: "#0a84ff" },
        { id: "battery", t: "Battery", g: "bolt.fill", c: "#34c759", needs: "battery" },
        { sep: true },
        { id: "general", t: "General", g: "gearshape.fill", c: "#8e8e93" },
        { id: "appearance", t: "Appearance", g: "sun.max", c: "#1c1c1e" },
        { id: "controlcenter", t: "Control Centre", g: "switch.2", c: "#8e8e93" },
        { id: "desktop", t: "Desktop & Dock", g: "macwindow", c: "#1c1c1e" },
        { id: "displays", t: "Displays", g: "display", c: "#0a84ff" },
        { id: "wallpaper", t: "Wallpaper", g: "sun.min", c: "#32ade6" },
        { sep: true },
        { id: "notifications", t: "Notifications", g: "bell.fill", c: "#ff3b30" },
        { id: "sound", t: "Sound", g: "speaker.3", c: "#ff2d55" },
        { id: "focus", t: "Focus", g: "moon.fill", c: "#5e5ce6" },
        { sep: true },
        { id: "lockscreen", t: "Lock Screen", g: "lock.fill", c: "#1c1c1e" },
        { id: "keyboard", t: "Keyboard", g: "keyboard", c: "#8e8e93" },
        { id: "trackpad", t: "Trackpad", g: "rectangle.on.rectangle", c: "#8e8e93" }
    ]
    readonly property var cur: panes.find(p => p.id === pane) ?? panes[6]
    property string filter: ""

    Rectangle {
        id: body
        anchors.fill: parent
        radius: Theme.windowRadius
        color: Theme.windowGlass
        clip: true

        // ---- sidebar: a floating Liquid Glass pane inside the window (Tahoe) -----------------
        Rectangle {
            id: sidebar
            x: 8; y: 8
            width: 222; height: parent.height - 16
            color: Theme.sidebarGlass
            radius: Theme.windowRadius - 4
            Glass { anchors.fill: parent; radius: parent.radius; band: 10 }

            MouseArea {
                width: parent.width; height: 40
                onPressed: win.contentItem.Window.window.startSystemMove()
            }
            TrafficLights {
                x: 12; y: 12
                active: !!Hyprland.activeToplevel && Hyprland.activeToplevel.title === win.title
                canZoom: false
                onCloseClicked: Shell.settingsOpen = false
                onMinimizeClicked: Shell.settingsOpen = false
            }

            // search
            Rectangle {
                x: 12; y: 52; width: parent.width - 24; height: 28; radius: 8
                color: Theme.fillStrong
                Glyph { id: sg; x: 8; anchors.verticalCenter: parent.verticalCenter; name: "magnifyingglass"; size: 13; color: Theme.textSecondary }
                TextInput {
                    anchors.left: sg.right; anchors.leftMargin: 6; anchors.right: parent.right; anchors.rightMargin: 8
                    anchors.verticalCenter: parent.verticalCenter
                    font.family: Theme.font; font.pixelSize: 13; color: Theme.text
                    clip: true
                    onTextChanged: win.filter = text.toLowerCase()
                    Text { visible: !parent.text; text: "Search"; font: parent.font; color: Theme.textTertiary }
                }
            }

            Flickable {
                x: 10; y: 90
                width: parent.width - 20; height: parent.height - 98
                contentHeight: side.implicitHeight
                clip: true
                boundsBehavior: Flickable.StopAtBounds
                Column {
                    id: side
                    width: parent.width
                    // user card
                    Item {
                        width: parent.width; height: 58
                        visible: !win.filter
                        Rectangle {
                            id: av
                            x: 6; anchors.verticalCenter: parent.verticalCenter
                            width: 40; height: 40; radius: 20
                            color: "#9ba0aa"
                            clip: true
                            Text { anchors.centerIn: parent; text: Settings.fullName.charAt(0).toUpperCase(); font.family: Theme.fontRounded; font.pixelSize: 20; font.weight: Font.Bold; color: "white" }
                            Image { anchors.fill: parent; visible: status === Image.Ready; source: Settings.faceIcon; sourceSize: Qt.size(80, 80); fillMode: Image.PreserveAspectCrop }
                        }
                        Column {
                            anchors.left: av.right; anchors.leftMargin: 10; anchors.verticalCenter: parent.verticalCenter
                            Text { text: Settings.fullName; font.family: Theme.font; font.pixelSize: 13; font.weight: Font.DemiBold; color: Theme.text }
                            Text { text: "Local Account"; font.family: Theme.font; font.pixelSize: 11; color: Theme.textSecondary }
                        }
                    }
                    Repeater {
                        model: win.panes.filter(p => (p.sep && !win.filter) || (!p.sep && (!win.filter || p.t.toLowerCase().includes(win.filter)) && (p.needs !== "battery" || Sys.hasBattery)))
                        Item {
                            id: si
                            required property var modelData
                            width: side.width
                            height: modelData.sep ? 12 : 30
                            Rectangle {
                                visible: !si.modelData.sep && win.pane === si.modelData.id
                                anchors.fill: parent; radius: 7
                                color: Theme.accent
                            }
                            Rectangle {
                                id: sic
                                visible: !si.modelData.sep
                                x: 6; anchors.verticalCenter: parent.verticalCenter
                                width: 22; height: 22; radius: 6
                                color: si.modelData.c || "grey"
                                Glyph { anchors.centerIn: parent; name: si.modelData.g || ""; size: 13; color: "white" }
                            }
                            Text {
                                visible: !si.modelData.sep
                                anchors.left: sic.right; anchors.leftMargin: 9
                                anchors.verticalCenter: parent.verticalCenter
                                text: si.modelData.t || ""
                                font.family: Theme.font; font.pixelSize: 13
                                color: win.pane === si.modelData.id ? "white" : Theme.text
                            }
                            MouseArea { anchors.fill: parent; enabled: !si.modelData.sep; onClicked: win.go(si.modelData.id) }
                        }
                    }
                }
            }
        }

        // ---- content ----------------------------------------------------------------------
        Item {
            id: content
            anchors.left: sidebar.right
            anchors.right: parent.right
            height: parent.height

            MouseArea {
                width: parent.width; height: 52
                onPressed: win.contentItem.Window.window.startSystemMove()
            }
            Row {
                x: 16; y: 14
                spacing: 12
                Glyph {
                    name: "chevron.left"; size: 16; color: win.history.length ? Theme.text : Theme.textTertiary
                    MouseArea { anchors.fill: parent; anchors.margins: -6; onClicked: if (win.history.length) { const h = win.history; Shell.settingsPane = h.pop(); win.history = h } }
                }
                Glyph { name: "chevron.right"; size: 16; color: Theme.textTertiary }
                Text {
                    text: win.cur.t
                    font.family: Theme.font; font.pixelSize: 15; font.weight: Font.Bold
                    color: Theme.text
                }
            }
            Rectangle { y: 51; width: parent.width; height: 1; color: Theme.separator; opacity: flick.contentY > 2 ? 1 : 0 }

            Flickable {
                id: flick
                y: 52
                width: parent.width; height: parent.height - 52
                contentHeight: paneLoader.height + 40
                clip: true
                boundsBehavior: Flickable.StopAtBounds
                Loader {
                    id: paneLoader
                    x: 22; y: 10
                    width: flick.width - 44
                    sourceComponent: ({
                        wifi: wifiPane, bluetooth: btPane, network: networkPane, battery: batteryPane, general: generalPane,
                        appearance: appearancePane, controlcenter: ccPane, desktop: desktopPane, displays: displaysPane,
                        wallpaper: wallpaperPane, notifications: notifPane, sound: soundPane, focus: focusPane,
                        lockscreen: lockPane, keyboard: keyboardPane, trackpad: trackpadPane, update: generalPane
                    })[win.pane] || appearancePane
                }
            }
        }

        // the window's own glass edge (under the pop-up menus, which bring their own)
        Glass { anchors.fill: parent; radius: parent.radius }

        // in-window pop-up menus
        MouseArea {
            anchors.fill: parent
            visible: SettingsMenu.window === win.contentItem.Window.window
            onPressed: SettingsMenu.close()
        }
        MacMenu {
            visible: SettingsMenu.window === win.contentItem.Window.window
            x: SettingsMenu.x; y: SettingsMenu.y
            items: SettingsMenu.items
            onDone: SettingsMenu.close()
        }
    }

    // ---- panes ------------------------------------------------------------------------------
    component PaneHeader: Column {
        id: ph
        property string glyph
        property color tint: "#0a84ff"
        property string title
        property string text
        width: parent ? parent.width : 400
        spacing: 6
        bottomPadding: 14
        Rectangle {
            anchors.horizontalCenter: parent.horizontalCenter
            width: 58; height: 58; radius: 14
            color: ph.tint
            Glyph { anchors.centerIn: parent; name: ph.glyph; size: 32; color: "white" }
        }
        Text { anchors.horizontalCenter: parent.horizontalCenter; text: ph.title; font.family: Theme.font; font.pixelSize: 17; font.weight: Font.Bold; color: Theme.text }
        Text { width: parent.width; horizontalAlignment: Text.AlignHCenter; wrapMode: Text.Wrap; text: ph.text; font.family: Theme.font; font.pixelSize: 12; color: Theme.textSecondary }
    }

    Component {
        id: wifiPane
        Column {
            spacing: 18
            Component.onCompleted: Sys.scan(true)
            Component.onDestruction: Sys.scan(false)
            PaneHeader { glyph: "wifi"; title: "Wi-Fi"; text: "Set up Wi-Fi to wirelessly connect your computer to the internet. Turn on Wi-Fi, then choose a network to join." }
            SGroup {
                SRow { label: "Wi-Fi"; glyph: "wifi"; iconColor: "#0a84ff"; last: !Sys.activeNetwork
                    MacSwitch { checked: Sys.wifiEnabled; onToggled: v => Sys.setWifi(v) } }
                SRow { visible: !!Sys.activeNetwork; label: Sys.activeNetwork ? Sys.activeNetwork.name : ""; sub: "Connected"; last: true
                    SButton { text: "Disconnect"; onClicked: Sys.activeNetwork.disconnect() } }
            }
            SGroup {
                title: "Known Networks"
                visible: Sys.wifiEnabled
                Repeater {
                    model: Sys.networks.filter(n => n.known && !n.connected)
                    SRow {
                        required property var modelData
                        required property int index
                        label: modelData.name
                        last: index === Sys.networks.filter(n => n.known && !n.connected).length - 1
                        SButton { text: "Connect"; onClicked: parent.parent.modelData.connect() }
                        SButton { text: "Forget"; onClicked: parent.parent.modelData.forget() }
                    }
                }
            }
            SGroup {
                title: "Other Networks"
                visible: Sys.wifiEnabled
                Repeater {
                    model: Sys.networks.filter(n => !n.known && n.name).slice(0, 12)
                    SRow {
                        required property var modelData
                        label: modelData.name
                        sub: modelData.security !== 0 ? "Secured" : "Open"
                        WifiGlyph { signal: parent.parent.modelData.signalStrength * 100; size: 16; color: Theme.text }
                        SButton { text: "Connect"; onClicked: { Shell.settingsOpen = false; Shell.openPopup("wifi", Shell.mainScreen, 99999, 99999) } }
                    }
                }
            }
        }
    }

    Component {
        id: btPane
        Column {
            spacing: 18
            PaneHeader { glyph: "bluetooth"; title: "Bluetooth"; text: "Connect to accessories you can use for activities such as streaming music, typing and gaming." }
            SGroup {
                SRow { label: "Bluetooth"; glyph: "bluetooth"; iconColor: "#0a84ff"; last: true
                    MacSwitch { checked: Sys.btEnabled; onToggled: v => Sys.setBt(v) } }
            }
            SGroup {
                title: "My Devices"
                visible: Sys.btEnabled
                Repeater {
                    model: Sys.btDevices
                    SRow {
                        required property var modelData
                        label: modelData.name
                        sub: modelData.connected ? ("Connected" + (modelData.batteryAvailable ? " · " + Math.round(modelData.battery * 100) + " %" : "")) : "Not Connected"
                        SButton { text: parent.parent.modelData.connected ? "Disconnect" : "Connect"
                            onClicked: parent.parent.modelData.connected ? parent.parent.modelData.disconnect() : parent.parent.modelData.connect() }
                    }
                }
                SRow { visible: Sys.btDevices.length === 0; label: "No devices"; last: true }
            }
        }
    }

    Component {
        id: networkPane
        Column {
            spacing: 18
            PaneHeader { glyph: "globe"; title: "Network"; text: "Your internet connections." }
            SGroup {
                Repeater {
                    model: Networking.devices.values
                    SRow {
                        required property var modelData
                        label: modelData.name
                        sub: modelData.connected ? "Connected" : "Not Connected"
                        glyph: modelData.type === DeviceType.Wifi ? "wifi" : "network"
                        iconColor: modelData.connected ? "#34c759" : "#8e8e93"
                    }
                }
            }
        }
    }

    Component {
        id: batteryPane
        Column {
            spacing: 18
            PaneHeader { glyph: "bolt.fill"; tint: "#34c759"; title: "Battery"; text: Math.round(Sys.batteryLevel * 100) + " % · " + (Sys.charging ? "Power Adapter" : "Battery") + (Sys.batteryTime ? " · " + Sys.batteryTime : "") }
            SGroup {
                SRow { label: "Low Power Mode"; sub: "Reduces energy use"; last: true
                    MacSwitch { checked: Sys.lowPower; onToggled: v => Sys.setLowPower(v) } }
            }
            SGroup {
                SRow { label: "Show battery percentage in menu bar"; last: true
                    MacSwitch { checked: Settings.s.batteryPercent; onToggled: v => Settings.s.batteryPercent = v } }
            }
        }
    }

    Component {
        id: generalPane
        Column {
            spacing: 18
            PaneHeader { glyph: "gearshape.fill"; tint: "#8e8e93"; title: "General"; text: "Manage your overall setup and preferences, such as software updates and the desktop itself." }
            SGroup {
                SRow { label: "About"; glyph: "display"; iconColor: "#8e8e93"; chevron: true; onClicked: Shell.openAbout("") }
                SRow { label: "Software Update"; glyph: "arrow.clockwise"; iconColor: "#8e8e93"; last: true
                    SButton { text: "Update Now…"; onClicked: Wm.exec(Shell.bin + "orchard-term -e sh -c 'command -v yay >/dev/null && yay -Syu || sudo pacman -Syu; echo; read -p \"Done. Press Enter to close.\" _'") } }
            }
            SGroup {
                title: "Desktop"
                footer: "orchard runs on top of your own Hyprland setup. Switching back restores your desktop exactly as it was; your windows stay open."
                SRow { label: "Current desktop"; sub: "macOS Tahoe (orchard)"; last: Shell.otherRice === ""
                    Text { text: "Active"; font.family: Theme.font; font.pixelSize: 13; color: Theme.textSecondary } }
                SRow { visible: Shell.otherRice !== ""; label: "Your own desktop"; sub: Shell.otherRiceLabel; last: true
                    SButton { text: "Switch to " + Shell.otherRiceLabel + "…"; onClicked: { Shell.settingsOpen = false; Shell.confirm("switch") } } }
            }
        }
    }

    Component {
        id: appearancePane
        Column {
            spacing: 18
            SGroup {
                SRow {
                    label: "Appearance"
                    height: 130
                    last: false
                    Row {
                        spacing: 16
                        Repeater {
                            model: [{ v: "light", t: "Light" }, { v: "dark", t: "Dark" }, { v: "auto", t: "Auto" }]
                            Column {
                                id: ap
                                required property var modelData
                                spacing: 6
                                Rectangle {
                                    width: 78; height: 52; radius: 8
                                    border.width: Settings.s.appearance === ap.modelData.v ? 3 : 1
                                    border.color: Settings.s.appearance === ap.modelData.v ? Theme.accent : Theme.controlBorder
                                    clip: true
                                    gradient: Gradient {
                                        orientation: Gradient.Horizontal
                                        GradientStop { position: 0; color: ap.modelData.v === "dark" ? "#1c2230" : "#7fb4ff" }
                                        GradientStop { position: ap.modelData.v === "auto" ? 0.5 : 1; color: ap.modelData.v === "dark" ? "#2a3550" : "#cfe2ff" }
                                        GradientStop { position: ap.modelData.v === "auto" ? 0.51 : 1; color: ap.modelData.v === "auto" ? "#1c2230" : (ap.modelData.v === "dark" ? "#2a3550" : "#cfe2ff") }
                                    }
                                    Rectangle {
                                        x: 10; y: 10; width: 46; height: 32; radius: 4
                                        color: ap.modelData.v === "dark" ? "#2c2c2e" : "#f5f5f7"
                                        Rectangle { width: parent.width; height: 7; radius: 4; color: ap.modelData.v === "dark" ? "#3a3a3c" : "#e5e5ea" }
                                    }
                                    MouseArea { anchors.fill: parent; onClicked: Settings.s.appearance = ap.modelData.v }
                                }
                                Text { anchors.horizontalCenter: parent.horizontalCenter; text: ap.modelData.t; font.family: Theme.font; font.pixelSize: 11; color: Theme.text }
                            }
                        }
                    }
                }
                SRow {
                    label: "Theme colour"
                    Row {
                        spacing: 7
                        Repeater {
                            model: ["multicolor", "blue", "purple", "pink", "red", "orange", "yellow", "green", "graphite"]
                            Rectangle {
                                id: acc
                                required property string modelData
                                width: 16; height: 16; radius: 8
                                color: modelData === "multicolor" ? "transparent" : (Theme.accents[modelData])
                                border.width: Settings.s.accent === modelData ? 2 : 0
                                border.color: Theme.text
                                Rectangle {
                                    visible: acc.modelData === "multicolor"
                                    anchors.fill: parent; radius: 8
                                    gradient: Gradient {
                                        orientation: Gradient.Horizontal
                                        GradientStop { position: 0; color: "#ff5f57" }
                                        GradientStop { position: 0.35; color: "#febc2e" }
                                        GradientStop { position: 0.65; color: "#28c840" }
                                        GradientStop { position: 1; color: "#0a84ff" }
                                    }
                                }
                                Rectangle { visible: Settings.s.accent === acc.modelData; anchors.centerIn: parent; width: 6; height: 6; radius: 3; color: "white" }
                                MouseArea { anchors.fill: parent; anchors.margins: -2; onClicked: Settings.s.accent = acc.modelData }
                            }
                        }
                    }
                }
                SRow { label: "Reduce transparency"
                    MacSwitch { checked: Settings.s.reduceTransparency; onToggled: v => Settings.s.reduceTransparency = v } }
                // hyprglass: real refraction behind the glass (a compositor plugin, built on first use)
                SRow { label: "Liquid Glass refraction"; last: true
                    MacSwitch {
                        checked: Theme.glassPlugin
                        onToggled: v => Quickshell.execDetached([Quickshell.shellDir + "/../bin/orchard", "glass", v ? "on" : "off"])
                    } }
            }
            SGroup {
                title: "Menu Bar"
                SRow { label: "Show menu bar background"; last: true
                    MacSwitch { checked: Settings.s.menuBarBackground; onToggled: v => Settings.s.menuBarBackground = v } }
            }
        }
    }

    Component {
        id: ccPane
        Column {
            spacing: 18
            component Tog: SRow {
                id: tg
                property string key
                MacSwitch { checked: Settings.s[tg.key]; onToggled: v => Settings.s[tg.key] = v }
            }
            SGroup {
                title: "Menu Bar Controls"
                footer: "Choose what shows in the menu bar. Everything is always in Control Centre."
                Tog { label: "Wi-Fi"; glyph: "wifi"; iconColor: "#0a84ff"; key: "showWifi" }
                Tog { label: "Bluetooth"; glyph: "bluetooth"; iconColor: "#0a84ff"; key: "showBluetooth" }
                Tog { label: "Sound"; glyph: "speaker.3"; iconColor: "#ff2d55"; key: "showSound" }
                Tog { visible: Vpn.available; label: "VPN"; glyph: "lock.fill"; iconColor: "#0a84ff"; key: "showVpn" }
                Tog { label: "Now Playing"; glyph: "play.fill"; iconColor: "#ff3b30"; key: "showNowPlaying" }
                Tog { label: "Spotlight"; glyph: "magnifyingglass"; iconColor: "#8e8e93"; key: "showSpotlight" }
                Tog { label: "Input Sources"; glyph: "keyboard"; iconColor: "#8e8e93"; key: "showInput" }
                Tog { label: "Battery percentage"; glyph: "bolt.fill"; iconColor: "#34c759"; key: "batteryPercent"; last: true }
            }
            SGroup {
                title: "Clock"
                Tog { label: "Show date"; key: "clockDate" }
                Tog { label: "Show the day of the week"; key: "clockWeekday" }
                Tog { label: "Use a 24-hour clock"; key: "clock24" }
                Tog { label: "Display the time with seconds"; key: "clockSeconds"; last: true }
            }
        }
    }

    Component {
        id: desktopPane
        Column {
            spacing: 18
            SGroup {
                title: "Dock"
                SRow {
                    label: "Size"
                    Text { text: "Small"; font.family: Theme.font; font.pixelSize: 11; color: Theme.textSecondary; anchors.verticalCenter: parent.verticalCenter }
                    MacSlider { width: 180; trackHeight: 14; value: (Settings.s.dockSize - 32) / 64; onMoved: v => Settings.s.dockSize = Math.round(32 + v * 64) }
                    Text { text: "Large"; font.family: Theme.font; font.pixelSize: 11; color: Theme.textSecondary; anchors.verticalCenter: parent.verticalCenter }
                }
                SRow {
                    label: "Magnification"
                    MacSlider { visible: Settings.s.dockMagnify; width: 140; trackHeight: 14; value: (Settings.s.dockMagnifySize - 64) / 64; onMoved: v => Settings.s.dockMagnifySize = Math.round(64 + v * 64) }
                    MacSwitch { checked: Settings.s.dockMagnify; onToggled: v => Settings.s.dockMagnify = v }
                }
                SRow {
                    label: "Minimise windows using"
                    SPopup { options: [{ text: "Genie Effect", value: "genie" }, { text: "Scale Effect", value: "scale" }]; value: Settings.s.dockMinimizeEffect; onPicked: v => Settings.s.dockMinimizeEffect = v }
                }
                Tog { label: "Automatically hide and show the Dock"; key: "dockAutohide" }
                Tog { label: "Animate opening applications"; key: "dockAnimateOpen" }
                Tog { label: "Show indicators for open applications"; key: "dockIndicators" }
                Tog { label: "Show suggested and recent apps in Dock"; key: "dockRecents"; last: true }
            }
            SGroup {
                title: "Desktop & Stage Manager"
                Tog { label: "Show items on Desktop"; key: "desktopIcons" }
                Tog { label: "Double-click a window’s title bar to zoom"; key: "doubleClickZoom"; last: true }
            }
            SGroup {
                title: "Mission Control"
                SRow { label: "Mission Control"; sub: "Super+Tab or F3, or swipe up with four fingers"
                    SButton { text: "Open"; onClicked: { Shell.settingsOpen = false; Shell.toggleMission() } } }
                SRow { label: "Spaces"; sub: "One per screen; windows overlap. Mission Control can add more"; last: true }
            }
        }
    }

    Component {
        id: displaysPane
        Column {
            spacing: 18
            PaneHeader { glyph: "display"; title: "Displays"; text: Quickshell.screens.map(s => s.name + " · " + win.nativeRes(s, "×")).join("   ") }
            SGroup {
                visible: Sys.hasBacklight
                SRow { label: "Brightness"; last: true
                    MacSlider { width: 240; trackHeight: 16; glyph: ""; value: Sys.brightness; onMoved: v => Sys.setBrightness(v) } }
            }
            SGroup {
                footer: "Resolution, refresh rate and arrangement come from your Hyprland monitor settings (~/.config/orchard/host.lua)."
                Repeater {
                    model: Quickshell.screens
                    SRow {
                        required property var modelData
                        label: modelData.name
                        sub: modelData.model || ""
                        Text { text: win.nativeRes(parent.parent.modelData, " × ") + win.scaledNote(parent.parent.modelData); font.family: Theme.font; font.pixelSize: 13; color: Theme.textSecondary }
                    }
                }
            }
        }
    }

    Component {
        id: wallpaperPane
        Column {
            spacing: 18
            readonly property string wpDir: Settings.dataDir + "/wallpapers"
            FolderListModel { id: wps; folder: "file://" + parent.wpDir; nameFilters: ["*.jpg", "*.jpeg", "*.png", "*.webp"]; showDirs: false }
            FolderListModel { id: pics; folder: "file://" + Settings.home + "/Pictures/Wallpapers"; nameFilters: ["*.jpg", "*.jpeg", "*.png", "*.webp"]; showDirs: false }
            SGroup {
                SRow {
                    label: Settings.s.wallpaper ? Settings.s.wallpaper.split("/").pop() : "Tahoe"
                    sub: Settings.s.wallpaper ? "Picture" : "Dynamic · follows Light and Dark"
                    height: 96; last: true
                    Rectangle {
                        width: 120; height: 72; radius: 8; clip: true
                        Image {
                            anchors.fill: parent
                            source: Theme.wallpaperUrl
                            sourceSize: Qt.size(240, 144); fillMode: Image.PreserveAspectCrop
                        }
                    }
                }
            }
            Text { text: "Dynamic Wallpapers"; font.family: Theme.font; font.pixelSize: 13; font.weight: Font.Bold; color: Theme.text }
            Rectangle {
                width: 132; height: 82; radius: 10; clip: true
                border.width: !Settings.s.wallpaper ? 3 : 0; border.color: Theme.accent
                Row {
                    anchors.fill: parent; anchors.margins: parent.border.width
                    Image { width: parent.width / 2; height: parent.height; source: "file://" + Settings.dataDir + "/wallpapers/MacTahoe-day.jpeg"; sourceSize: Qt.size(160, 160); fillMode: Image.PreserveAspectCrop }
                    Image { width: parent.width / 2; height: parent.height; source: "file://" + Settings.dataDir + "/wallpapers/MacTahoe-night.jpeg"; sourceSize: Qt.size(160, 160); fillMode: Image.PreserveAspectCrop }
                }
                MouseArea { anchors.fill: parent; onClicked: Settings.s.wallpaper = "" }
            }
            Text { text: "Pictures"; font.family: Theme.font; font.pixelSize: 13; font.weight: Font.Bold; color: Theme.text }
            Flow {
                width: parent.width
                spacing: 12
                Repeater {
                    model: [wps, pics]
                    Repeater {
                        id: src
                        required property var modelData
                        model: modelData
                        Rectangle {
                            id: wpc
                            required property string filePath
                            width: 132; height: 82; radius: 10; clip: true
                            border.width: Settings.s.wallpaper === filePath ? 3 : 0; border.color: Theme.accent
                            Image { anchors.fill: parent; anchors.margins: parent.border.width; source: "file://" + wpc.filePath; sourceSize: Qt.size(264, 164); fillMode: Image.PreserveAspectCrop; asynchronous: true }
                            MouseArea { anchors.fill: parent; onClicked: Settings.s.wallpaper = wpc.filePath }
                        }
                    }
                }
            }
            Text { width: parent.width; wrapMode: Text.Wrap; text: "Add your own pictures to ~/Pictures/Wallpapers."; font.family: Theme.font; font.pixelSize: 11; color: Theme.textSecondary }
        }
    }

    Component {
        id: notifPane
        Column {
            spacing: 18
            PaneHeader { glyph: "bell.fill"; tint: "#ff3b30"; title: "Notifications"; text: "Choose how notifications appear." }
            SGroup {
                SRow { label: "Allow notifications when the display is sleeping"; MacSwitch { checked: true } }
                SRow { label: "Play sound for notifications"; last: true; MacSwitch { checked: Settings.s.uiSounds; onToggled: v => Settings.s.uiSounds = v } }
            }
            SGroup {
                title: "Recent"
                Repeater {
                    model: Notifs.groups.slice(0, 8)
                    SRow { required property var modelData; label: modelData.app; sub: modelData.items.length + " notification" + (modelData.items.length > 1 ? "s" : ""); iconSource: modelData.icon || "" }
                }
                SRow { visible: Notifs.groups.length === 0; label: "No notifications"; last: true }
            }
        }
    }

    Component {
        id: soundPane
        Column {
            spacing: 18
            SGroup {
                title: "Sound Effects"
                SRow { label: "Play user interface sound effects"; last: true; MacSwitch { checked: Settings.s.uiSounds; onToggled: v => Settings.s.uiSounds = v } }
            }
            SGroup {
                title: "Output"
                SRow { label: "Output volume"
                    MacSlider { width: 220; trackHeight: 14; value: Sys.muted ? 0 : Sys.volume; onMoved: v => Sys.setVolume(v) }
                    MacSwitch { small: true; checked: !Sys.muted; onToggled: v => Sys.toggleMute() } }
                Repeater {
                    model: Sys.sinks
                    SRow {
                        required property var modelData
                        label: modelData.description || modelData.name
                        sub: Sys.sink === modelData ? "Selected" : ""
                        SButton { visible: Sys.sink !== parent.parent.modelData; text: "Use"; onClicked: Sys.setSink(parent.parent.modelData) }
                    }
                }
            }
        }
    }

    Component {
        id: focusPane
        Column {
            spacing: 18
            PaneHeader { glyph: "moon.fill"; tint: "#5e5ce6"; title: "Focus"; text: "Silence notifications while you work. Critical alerts still come through." }
            SGroup {
                SRow { label: "Do Not Disturb"; glyph: "moon.fill"; iconColor: "#5e5ce6"; last: true
                    MacSwitch { checked: Settings.s.doNotDisturb; onToggled: v => Settings.s.doNotDisturb = v } }
            }
            SGroup {
                footer: Notifs.screenShared ? "Your screen is being shared right now." : "Discord messages still go to Notification Center, just without a banner or sound."
                SRow { label: "Hide Discord while sharing the screen"; glyph: "rectangle.on.rectangle"; iconColor: "#5e5ce6"; last: true
                    MacSwitch { checked: Settings.s.hideChatWhenSharing; onToggled: v => Settings.s.hideChatWhenSharing = v } }
            }
        }
    }

    Component {
        id: lockPane
        Column {
            spacing: 18
            SGroup {
                footer: "Idle timing is in hypridle.conf of the orchard repo; the shortcuts are Super+L (lock) and Ctrl+Alt+Del (log out)."
                SRow { label: "Lock Screen now"; last: true; SButton { text: "Lock"; onClicked: Shell.power("lock") } }
            }
            SGroup {
                title: "Screenshots"
                SRow { label: "Show floating thumbnail"; MacSwitch { checked: Settings.s.screenshotThumbnail; onToggled: v => Settings.s.screenshotThumbnail = v } }
                SRow { label: "Save to"; sub: Settings.s.screenshotDir || "~/Desktop"; last: true
                    SPopup { options: [{ text: "Desktop", value: "" }, { text: "Pictures", value: Settings.home + "/Pictures/Screenshots" }]; value: Settings.s.screenshotDir; onPicked: v => Settings.s.screenshotDir = v } }
            }
        }
    }

    Component {
        id: keyboardPane
        Column {
            spacing: 18
            SGroup {
                title: "Text Input"
                SRow { label: "Input Sources"; sub: Sys.layouts.map(l => l.toUpperCase()).join(", "); last: true
                    Text { text: "Super+Space switches"; font.family: Theme.font; font.pixelSize: 12; color: Theme.textSecondary } }
            }
            SGroup {
                title: "Keyboard Shortcuts"
                footer: "The usual Windows / Linux keys, not macOS's ⌘. Apps keep their own Ctrl and Alt shortcuts (Ctrl+C copies, Ctrl+Shift+C in terminals)."
                Repeater {
                    model: [["Spotlight", "Super+S"], ["App Switcher", "Alt+Tab"], ["Mission Control", "Super+Tab · F3"], ["Apps", "F4"],
                            ["Close window", "Alt+F4"], ["Minimise / fill", "Super+↓ · Super+↑"], ["Terminal", "Ctrl+Alt+T"],
                            ["Snap left / right", "Super+← · Super+→"], ["Screenshot", "Print · Super+Print · Super+Shift+S"],
                            ["Lock Screen", "Super+L"], ["Force Quit", "Ctrl+Shift+Esc"], ["Emoji & Symbols", "Super+."], ["Back to your desktop", "Ctrl+Alt+Super+R"]]
                    SRow {
                        required property var modelData
                        required property int index
                        label: modelData[0]
                        last: index === 13
                        Text { text: parent.parent.modelData[1]; font.family: Theme.font; font.pixelSize: 13; color: Theme.textSecondary }
                    }
                }
            }
        }
    }

    Component {
        id: trackpadPane
        Column {
            spacing: 18
            SGroup {
                SRow { label: "Tracking speed"
                    MacSlider { width: 200; trackHeight: 14; value: (Settings.s.pointerSpeed + 1) / 2; onMoved: v => { Settings.s.pointerSpeed = v * 2 - 1; Settings.applyInput() } } }
                SRow { label: "Tap to click"; MacSwitch { checked: Settings.s.tapToClick; onToggled: v => { Settings.s.tapToClick = v; Settings.applyInput() } } }
                SRow { label: "Natural scrolling"; sub: "Content tracks finger movement"; last: true
                    MacSwitch { checked: Settings.s.naturalScroll; onToggled: v => { Settings.s.naturalScroll = v; Settings.applyInput() } } }
            }
            SGroup {
                title: "More Gestures"
                SRow { label: "Swipe between full-screen apps"; sub: "Swipe left or right with three fingers" }
                SRow { label: "Mission Control"; sub: "Swipe up with four fingers" }
                SRow { label: "App Exposé"; sub: "Swipe down with four fingers" }
                SRow { label: "Apps"; sub: "Pinch with four fingers"; last: true }
            }
        }
    }
}
