pragma Singleton
pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Hyprland
import Quickshell.Networking
import Quickshell.Bluetooth
import Quickshell.Services.UPower
import Quickshell.Services.Pipewire
import Quickshell.Services.Mpris
import qs.config

// The hardware side of the menu bar and Control Center.
Singleton {
    id: root

    // ---- sound -------------------------------------------------------------------------------
    readonly property PwNode sink: Pipewire.defaultAudioSink
    readonly property PwNode source: Pipewire.defaultAudioSource
    PwObjectTracker { objects: [root.sink, root.source] }
    readonly property real volume: sink && sink.audio ? sink.audio.volume : 0
    readonly property bool muted: sink && sink.audio ? sink.audio.muted : false
    readonly property var sinks: Pipewire.nodes.values.filter(n => n.isSink && !n.isStream && n.audio)
    function setVolume(v) {
        if (!sink || !sink.audio) return
        sink.audio.muted = false
        sink.audio.volume = Math.max(0, Math.min(1, v))
    }
    function toggleMute() { if (sink && sink.audio) sink.audio.muted = !sink.audio.muted }
    function setSink(n) { Pipewire.preferredDefaultAudioSink = n }
    readonly property string volumeIcon: muted || volume <= 0.001 ? "speaker.slash"
        : volume < 0.34 ? "speaker.1" : volume < 0.67 ? "speaker.2" : "speaker.3"

    // ---- microphone mute (menu-bar button) -------------------------------------------------
    property bool micMuted: false
    function micCmd(custom, fallback) { return custom ? ["sh", "-c", custom] : fallback }
    Process {
        id: micGet
        command: root.micCmd(Settings.s.micStatusCmd, ["wpctl", "get-volume", "@DEFAULT_AUDIO_SOURCE@"])
        running: true
        stdout: StdioCollector { onStreamFinished: root.micMuted = /mute/i.test(text) }
    }
    function refreshMic() { if (!micGet.running) micGet.running = true; else micAgain.restart() }
    function toggleMic() {
        Quickshell.execDetached(micCmd(Settings.s.micToggleCmd, ["wpctl", "set-mute", "@DEFAULT_AUDIO_SOURCE@", "toggle"]))
        micAgain.restart()
    }
    Timer { id: micAgain; interval: 180; onTriggered: root.refreshMic() }
    // PipeWire tells us when a source/sink changes (mute included); no polling
    Process {
        command: ["pactl", "subscribe"]
        running: Settings.s.showMic
        stdout: SplitParser { onRead: line => { if (/on (source|sink) #/.test(line)) micAgain.restart() } }
    }

    // ---- display brightness (brightnessctl) -------------------------------------------------
    property real brightness: 1
    property bool hasBacklight: false
    Process {
        id: blGet
        command: ["brightnessctl", "-m", "-c", "backlight", "info"]
        running: true
        stdout: StdioCollector {
            onStreamFinished: {
                const f = text.trim().split(",")
                if (f.length >= 5) { root.hasBacklight = true; root.brightness = parseInt(f[3]) / 100 }
            }
        }
    }
    Process { id: blSet; property real v: 1; command: ["brightnessctl", "-q", "-c", "backlight", "set", Math.round(v * 100) + "%"] }
    function setBrightness(v) {
        v = Math.max(0.01, Math.min(1, v))
        brightness = v
        blSet.v = v
        blSet.running = true
    }
    function refreshBrightness() { blGet.running = true }

    // ---- battery -----------------------------------------------------------------------------
    readonly property var battery: UPower.displayDevice
    readonly property bool hasBattery: battery && battery.isLaptopBattery && battery.isPresent
    readonly property real batteryLevel: hasBattery ? battery.percentage : 1
    readonly property bool charging: hasBattery && (battery.state === UPowerDeviceState.Charging || battery.state === UPowerDeviceState.FullyCharged || battery.state === UPowerDeviceState.PendingCharge)
    readonly property bool onAC: !UPower.onBattery
    readonly property string batteryTime: {
        if (!hasBattery) return ""
        const s = charging ? battery.timeToFull : battery.timeToEmpty
        if (!s || s <= 0) return ""
        const h = Math.floor(s / 3600), m = Math.round((s % 3600) / 60)
        return h + ":" + (m < 10 ? "0" : "") + m
    }
    readonly property bool lowPower: PowerProfiles.profile === PowerProfile.PowerSaver
    function setLowPower(on) { PowerProfiles.profile = on ? PowerProfile.PowerSaver : PowerProfile.Balanced }

    // ---- Wi-Fi -------------------------------------------------------------------------------
    readonly property var wifiDevice: Networking.devices.values.find(d => d.type === DeviceType.Wifi) ?? null
    readonly property var wiredDevice: Networking.devices.values.find(d => d.type === DeviceType.Wired && d.connected) ?? null
    readonly property bool wifiEnabled: Networking.wifiEnabled
    readonly property var networks: wifiDevice ? wifiDevice.networks.values.slice().sort((a, b) =>
        (b.connected - a.connected) || (b.known - a.known) || (b.signalStrength - a.signalStrength)) : []
    readonly property var activeNetwork: networks.find(n => n.connected) ?? null
    readonly property real wifiSignal: activeNetwork ? activeNetwork.signalStrength : 0
    function setWifi(on) { Networking.wifiEnabled = on }
    function scan(on) { if (wifiDevice) wifiDevice.scannerEnabled = on }

    // ---- Bluetooth ---------------------------------------------------------------------------
    readonly property var btAdapter: Bluetooth.defaultAdapter
    readonly property bool btEnabled: btAdapter ? btAdapter.enabled : false
    readonly property var btDevices: btAdapter ? btAdapter.devices.values.filter(d => d.paired || d.connected)
        .sort((a, b) => (b.connected - a.connected) || a.name.localeCompare(b.name)) : []
    function setBt(on) { if (btAdapter) btAdapter.enabled = on }

    // ---- Now Playing -------------------------------------------------------------------------
    readonly property var players: Mpris.players.values
    readonly property var player: players.find(p => p.isPlaying) ?? players[0] ?? null

    // ---- keyboard input source ---------------------------------------------------------------
    property string layout: ""
    property var layouts: []
    property string keyboard: ""
    Process {
        id: kbProc
        command: ["hyprctl", "devices", "-j"]
        running: true
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const kbs = JSON.parse(text).keyboards
                    const k = kbs.find(k => k.main) || kbs[0]
                    if (!k) return
                    root.keyboard = k.name
                    root.layout = k.active_keymap
                    root.layouts = (k.layout || "").split(",").filter(x => x)
                } catch (e) {}
            }
        }
    }
    Connections {
        target: Hyprland
        function onRawEvent(ev) {
            if (ev.name === "activelayout") root.layout = ev.data.split(",").slice(1).join(",")
        }
    }
    readonly property string layoutShort: {
        const l = layout.toLowerCase()
        if (l.includes("swed")) return "SE"
        if (l.includes("english") || l.includes("us")) return "US"
        if (l.includes("german")) return "DE"
        if (l.includes("french")) return "FR"
        return layout.slice(0, 2).toUpperCase()
    }
    function nextLayout() { Hyprland.dispatch("hl.dsp.exec_cmd(\"hyprctl switchxkblayout all next\")") }
    function setLayout(i) { Quickshell.execDetached(["hyprctl", "switchxkblayout", "all", String(i)]) }

    // ---- Focus / Do Not Disturb --------------------------------------------------------------
    readonly property bool dnd: Settings.s.doNotDisturb
    function setDnd(on) { Settings.s.doNotDisturb = on }

    // ---- uptime / host info (About This Mac) ---------------------------------------------------
    property var about: ({})
    Process {
        running: true
        command: ["sh", "-c", "printf 'host=%s\\n' \"$(cat /etc/hostname 2>/dev/null || uname -n)\"; " +
            "printf 'cpu=%s\\n' \"$(grep -m1 'model name' /proc/cpuinfo | cut -d: -f2- | sed 's/^ *//')\"; " +
            "printf 'mem=%s\\n' \"$(awk '/MemTotal/{printf \"%.0f\", $2/1048576}' /proc/meminfo)\"; " +
            "printf 'gpu=%s\\n' \"$(lspci 2>/dev/null | grep -iE 'vga|3d|display' | head -1 | sed 's/.*: //')\"; " +
            "printf 'kernel=%s\\n' \"$(uname -r)\"; " +
            ". /etc/os-release; printf 'os=%s\\n' \"$PRETTY_NAME\"; " +
            "printf 'model=%s\\n' \"$(cat /sys/class/dmi/id/product_name 2>/dev/null)\"; " +
            "printf 'vendor=%s\\n' \"$(cat /sys/class/dmi/id/sys_vendor 2>/dev/null)\"; " +
            "printf 'disk=%s\\n' \"$(df -h / | awk 'NR==2{print $4\" available of \"$2}')\"; " +
            "printf 'chassis=%s\\n' \"$(cat /sys/class/dmi/id/chassis_type 2>/dev/null)\"; " +
            "printf 'year=%s\\n' \"$(cat /sys/class/dmi/id/bios_date 2>/dev/null | awk -F/ '{print $3}')\""]
        stdout: StdioCollector {
            onStreamFinished: {
                const o = {}
                for (const l of text.split("\n")) { const i = l.indexOf("="); if (i > 0) o[l.slice(0, i)] = l.slice(i + 1) }
                root.about = o
            }
        }
    }
    readonly property bool isLaptop: ["8", "9", "10", "14", "31", "32"].includes(about.chassis || "") || hasBattery
}
