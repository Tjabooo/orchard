pragma Singleton
pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Io

// Mullvad VPN through its CLI (`mullvad`). Everything here stays dormant when the CLI isn't
// installed. Live status comes from `mullvad status --json listen` (no polling); settings and
// the relay list are read when a VPN menu opens.
Singleton {
    id: root

    property bool available: false
    // connected | connecting | disconnected | disconnecting | error | down (daemon not running)
    property string status: "disconnected"
    property string hostname: ""
    property string city: ""
    property string country: ""
    property string ip: ""
    property var features: []
    property string errorText: ""
    readonly property bool connected: status === "connected"
    readonly property bool busy: status === "connecting" || status === "disconnecting"
    readonly property bool wantsOn: status === "connected" || status === "connecting"
    readonly property string place: city && country ? city + ", " + country : (country || city || hostname)
    readonly property string summary: status === "connected" ? (place || "Connected")
        : status === "connecting" ? "Connecting…"
        : status === "disconnecting" ? "Disconnecting…"
        : status === "error" ? (errorText ? "Error" : "Blocked")
        : status === "down" ? "Not Running"
        : "Not Connected"
    readonly property string stateLabel: status === "connected" ? "Connected"
        : status === "connecting" ? "Connecting…"
        : status === "disconnecting" ? "Disconnecting…"
        : status === "error" ? "Error"
        : status === "down" ? "Service Not Running"
        : "Not Connected"

    // settings (read on refresh())
    property string location: ""         // raw "Location:" constraint from `relay get`
    property string ownership: "any"     // any | owned | rented
    property bool autoConnect: false
    property bool lockdown: false
    property bool lanSharing: false
    property var customLists: []         // [{ name, relays: [host], places: ["Stockholm, Sweden"] }]
    property var countries: []           // [{ name, code, cities: [{ name, code, owned, rented }] }]
    property bool relaysLoaded: false

    // what the location constraint points at: { kind: any|country|city|host|list, cc, city, host, name }
    readonly property var selected: parseLocation(location)

    function parseLocation(s) {
        s = (s || "").trim()
        let m
        if (s === "" || s === "any") return { kind: "any" }
        if ((m = /^country (\S+)$/.exec(s))) return { kind: "country", cc: m[1] }
        if ((m = /^city (\S+), (\S+), hostname (\S+)$/.exec(s))) return { kind: "host", city: m[1], cc: m[2], host: m[3] }
        if ((m = /^city (\S+), (\S+)$/.exec(s))) return { kind: "city", city: m[1], cc: m[2] }
        if ((m = /^hostname (\S+)$/.exec(s))) return { kind: "host", host: m[1] }
        return { kind: "list", name: s }
    }

    function applyStatus(o) {
        if (!o || typeof o !== "object") return
        const prev = root.status
        root.status = o.state || "disconnected"
        const d = (o.details && typeof o.details === "object") ? o.details : {}
        const loc = d.location || {}
        if (root.status === "connected" || root.status === "connecting") {
            root.hostname = loc.hostname || ""
            root.city = loc.city || ""
            root.country = loc.country || ""
            root.ip = loc.ipv4 || loc.ipv6 || ""
            root.features = d.feature_indicators || []
        } else if (root.status === "disconnected") {
            root.hostname = ""; root.city = ""; root.country = ""; root.ip = ""; root.features = []
        }
        root.errorText = root.status === "error"
            ? (typeof d.cause === "string" ? d.cause : JSON.stringify(d.cause || d)).slice(0, 120) : ""
        if (prev !== root.status && (root.status === "connected" || root.status === "disconnected")) settingsProc.kick()
    }

    // ---- actions ------------------------------------------------------------------------------
    function run(args) { Quickshell.execDetached(["mullvad"].concat(args)) }
    function setConnected(on) {
        if (!available) return
        if (on) { if (!wantsOn) status = "connecting"; run(["connect"]) }
        else { if (wantsOn) status = "disconnecting"; run(["disconnect"]) }
    }
    function toggle() { setConnected(!wantsOn) }
    function reconnect() { run(["reconnect"]) }
    // `relay set …` changes the constraint; a connected tunnel reconnects by itself
    function afterRelaySet() {
        if (!wantsOn) setConnected(true)
        settingsAgain.restart()
    }
    function setAnywhere() { setLocationArgs(["any"]) }
    function setLocation(cc, cityCode) { setLocationArgs(cityCode ? [cc, cityCode] : [cc]) }
    function setLocationArgs(a) {
        location = a[0] === "any" ? "any" : a.length > 1 ? "city " + a[1] + ", " + a[0] : "country " + a[0]
        setter.command = ["mullvad", "relay", "set", "location"].concat(a)
        setter.running = true
    }
    function setCustomList(name) {
        location = name
        setter.command = ["mullvad", "relay", "set", "custom-list", name]
        setter.running = true
    }
    function setAutoConnect(on) {
        autoConnect = on
        run(["auto-connect", "set", on ? "on" : "off"])
        settingsAgain.restart()
    }
    function refresh() {
        if (!available) return
        settingsProc.kick()
        if (!relayProc.running) relayProc.running = true
    }

    Process {
        id: setter
        onExited: root.afterRelaySet()
    }
    Timer { id: settingsAgain; interval: 600; onTriggered: settingsProc.kick() }

    // ---- is the CLI there? ----------------------------------------------------------------------
    Process {
        running: true
        command: ["sh", "-c", "command -v mullvad"]
        onExited: code => {
            root.available = code === 0
            if (!root.available) return
            once.running = true
            listen.running = true
            settingsProc.kick()
        }
    }

    // one read at start (listen also prints the current status first, this covers a slow start)
    Process {
        id: once
        command: ["mullvad", "status", "--json"]
        stdout: StdioCollector {
            onStreamFinished: {
                const line = text.trim().split("\n").pop()
                try { root.applyStatus(JSON.parse(line)) } catch (e) { }
            }
        }
        onExited: code => { if (code !== 0) root.status = "down" }
    }

    Process {
        id: listen
        command: ["mullvad", "status", "--json", "listen"]
        stdout: SplitParser {
            onRead: line => { try { root.applyStatus(JSON.parse(line)) } catch (e) { } }
        }
        // the daemon went away (restart, upgrade): show it and try again shortly
        onExited: { root.status = "down"; relisten.restart() }
    }
    Timer {
        id: relisten
        interval: 5000
        onTriggered: if (root.available && !listen.running) { once.running = true; listen.running = true }
    }

    // ---- settings -------------------------------------------------------------------------------
    Process {
        id: settingsProc
        function kick() { if (root.available && !running) running = true }
        command: ["sh", "-c", "mullvad relay get; echo @@; mullvad auto-connect get; echo @@; mullvad lockdown-mode get; echo @@; mullvad lan get; echo @@; mullvad custom-list list"]
        stdout: StdioCollector {
            onStreamFinished: {
                const parts = text.split("@@\n")
                if (parts.length < 5) return
                const loc = /Location:\s*(.+)/.exec(parts[0])
                root.location = loc ? loc[1].trim() : ""
                const own = /Ownership:\s*(.+)/.exec(parts[0])
                root.ownership = !own ? "any" : /owned/i.test(own[1]) ? "owned" : /rented/i.test(own[1]) ? "rented" : "any"
                root.autoConnect = /:\s*on\b/i.test(parts[1])
                root.lockdown = /:\s*on\b/i.test(parts[2])
                root.lanSharing = /:\s*allow\b/i.test(parts[3])
                const lists = []
                for (const raw of parts[4].split("\n")) {
                    if (!raw.trim()) continue
                    if (!/^\s/.test(raw)) { lists.push({ name: raw.trim(), relays: [], places: [] }); continue }
                    const cur = lists[lists.length - 1]
                    if (!cur) continue
                    const m = /^\s+(\S+) in ([^(]+?)\s*\(/.exec(raw)
                    if (m) {
                        cur.relays.push(m[1])
                        if (!cur.places.includes(m[2])) cur.places.push(m[2])
                    } else cur.places.push(raw.trim())
                }
                root.customLists = lists
            }
        }
    }

    // ---- relay list -------------------------------------------------------------------------------
    Process {
        id: relayProc
        command: ["mullvad", "relay", "list"]
        stdout: StdioCollector {
            onStreamFinished: {
                const out = []
                let c = null, ci = null
                for (const raw of text.split("\n")) {
                    let m
                    if ((m = /^\t\t\S+ .*\((rented|[^()]*owned)\)\s*$/i.exec(raw))) {
                        if (ci) { if (/owned/i.test(m[1])) ci.owned++; else ci.rented++ }
                    } else if ((m = /^\t([^\t].*?) \(([a-z0-9]+)\)/.exec(raw))) {
                        ci = { name: m[1], code: m[2], owned: 0, rented: 0 }
                        if (c) c.cities.push(ci)
                    } else if ((m = /^(\S.*?) \(([a-z]{2})\)\s*$/.exec(raw))) {
                        c = { name: m[1], code: m[2], cities: [] }; ci = null
                        out.push(c)
                    }
                }
                root.countries = out
                root.relaysLoaded = true
            }
        }
    }
    // does this city have a relay the ownership filter allows?
    function usable(ci) {
        return ownership === "owned" ? ci.owned > 0 : ownership === "rented" ? ci.rented > 0 : ci.owned + ci.rented > 0
    }
}
