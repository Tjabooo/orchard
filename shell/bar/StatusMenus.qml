pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Bluetooth
import qs.config
import qs.services
import qs.widgets

// The menus behind the menu bar extras: Wi-Fi, Battery, Bluetooth, Sound, Input Source.
Item {
    id: root
    property string kind
    implicitWidth: 300
    implicitHeight: col.implicitHeight + 12

    Popover {
        anchors.fill: parent
        radius: 14
        tint: Theme.menu
    }

    Column {
        id: col
        x: 6; y: 6
        width: root.width - 12

        Loader {
            width: parent.width
            sourceComponent: root.kind === "wifi" ? wifi
                : root.kind === "battery" ? battery
                : root.kind === "bt" ? bt
                : root.kind === "sound" ? sound
                : root.kind === "input" ? input : null
        }
    }

    // header row: bold title + optional switch
    component Header: Item {
        id: h
        property string title
        property bool hasSwitch: false
        property bool on: false
        property string trailing: ""
        signal toggled(bool v)
        width: parent ? parent.width : 280
        height: 30
        Text {
            x: 10; anchors.verticalCenter: parent.verticalCenter
            text: h.title
            font.family: Theme.font; font.pixelSize: 13; font.weight: Font.Bold
            color: Theme.text
        }
        Text {
            visible: h.trailing !== ""
            anchors.right: parent.right; anchors.rightMargin: 10; anchors.verticalCenter: parent.verticalCenter
            text: h.trailing
            font.family: Theme.font; font.pixelSize: 13
            color: Theme.textSecondary
        }
        MacSwitch {
            visible: h.hasSwitch
            anchors.right: parent.right; anchors.rightMargin: 8; anchors.verticalCenter: parent.verticalCenter
            checked: h.on
            onToggled: v => h.toggled(v)
        }
    }

    // network / device row with the round icon on the left
    component IconRow: Item {
        id: r
        property string glyph
        property string text
        property string sub
        property bool active: false
        property bool locked: false
        property real signal: -1
        property bool busy: false
        signal clicked()
        width: parent ? parent.width : 280
        height: sub ? 40 : 34
        Rectangle { anchors.fill: parent; radius: 8; color: Theme.fillStrong; visible: m.containsMouse }
        Rectangle {
            id: dot
            x: 8; anchors.verticalCenter: parent.verticalCenter
            width: 26; height: 26; radius: 13
            color: r.active ? Theme.accent : Theme.fillStrong
            WifiGlyph {
                visible: r.signal >= 0
                anchors.centerIn: parent
                size: 15
                signal: r.signal
                color: r.active ? "white" : Theme.text
            }
            Glyph {
                visible: r.signal < 0
                anchors.centerIn: parent
                name: r.glyph; size: 14
                color: r.active ? "white" : Theme.text
            }
        }
        Column {
            anchors.left: dot.right; anchors.leftMargin: 9
            anchors.right: lock.left; anchors.rightMargin: 6
            anchors.verticalCenter: parent.verticalCenter
            Text {
                width: parent.width
                text: r.text
                elide: Text.ElideRight
                font.family: Theme.font; font.pixelSize: 13
                color: Theme.text
            }
            Text {
                visible: !!r.sub
                text: r.sub
                font.family: Theme.font; font.pixelSize: 11
                color: Theme.textSecondary
            }
        }
        Glyph {
            id: lock
            visible: r.locked
            name: "lock.fill"; size: 11
            color: Theme.textSecondary
            anchors.right: parent.right; anchors.rightMargin: 12
            anchors.verticalCenter: parent.verticalCenter
        }
        MouseArea { id: m; anchors.fill: parent; hoverEnabled: true; onClicked: r.clicked() }
    }

    // ---- Wi-Fi ----------------------------------------------------------------------------
    Component {
        id: wifi
        Column {
            id: wc
            width: parent ? parent.width : 288
            property bool showOther: false
            property var pskFor: null
            Component.onCompleted: Sys.scan(true)
            Component.onDestruction: Sys.scan(false)

            Header { title: "Wi-Fi"; hasSwitch: true; on: Sys.wifiEnabled; onToggled: v => Sys.setWifi(v) }
            Sep { visible: Sys.wifiEnabled }
            SectionHeader { visible: Sys.wifiEnabled && Sys.networks.some(n => n.known); text: "Known Networks" }
            Repeater {
                model: Sys.wifiEnabled ? Sys.networks.filter(n => n.known).slice(0, 6) : []
                IconRow {
                    required property var modelData
                    text: modelData.name
                    active: modelData.connected
                    signal: modelData.signalStrength * 100
                    locked: modelData.security !== 0
                    onClicked: modelData.connected ? modelData.disconnect() : modelData.connect()
                }
            }
            Item {
                visible: Sys.wifiEnabled
                width: parent.width; height: 28
                Text {
                    x: 10; anchors.verticalCenter: parent.verticalCenter
                    text: "Other Networks"
                    font.family: Theme.font; font.pixelSize: 11; font.weight: Font.DemiBold
                    color: Theme.textSecondary
                }
                Glyph {
                    anchors.right: parent.right; anchors.rightMargin: 12; anchors.verticalCenter: parent.verticalCenter
                    name: wc.showOther ? "chevron.down" : "chevron.right"; size: 10; color: Theme.textSecondary
                }
                MouseArea { anchors.fill: parent; onClicked: wc.showOther = !wc.showOther }
            }
            Repeater {
                model: Sys.wifiEnabled && wc.showOther ? Sys.networks.filter(n => !n.known && n.name).slice(0, 10) : []
                IconRow {
                    required property var modelData
                    text: modelData.name
                    signal: modelData.signalStrength * 100
                    locked: modelData.security !== 0
                    onClicked: {
                        if (modelData.security !== 0) wc.pskFor = modelData
                        else modelData.connect()
                    }
                }
            }
            // password prompt for a new secured network
            Item {
                visible: wc.pskFor !== null
                width: parent.width; height: 64
                Text {
                    x: 10; y: 4
                    text: wc.pskFor ? "Password for “" + wc.pskFor.name + "”" : ""
                    font.family: Theme.font; font.pixelSize: 11; color: Theme.textSecondary
                }
                Rectangle {
                    x: 8; y: 24; width: parent.width - 16; height: 28; radius: 7
                    color: Theme.control; border.width: 1; border.color: Theme.accent
                    TextInput {
                        id: psk
                        anchors.fill: parent; anchors.leftMargin: 8; anchors.rightMargin: 8
                        verticalAlignment: TextInput.AlignVCenter
                        echoMode: TextInput.Password
                        font.family: Theme.font; font.pixelSize: 13; color: Theme.text
                        focus: wc.pskFor !== null
                        onAccepted: { if (wc.pskFor) wc.pskFor.connectWithPsk(text); wc.pskFor = null; text = "" }
                    }
                }
            }
            Sep {}
            MenuRow { text: "Wi-Fi Settings…"; onClicked: { Shell.closePopup(); Shell.openSettings("wifi") } }
        }
    }

    // ---- Battery --------------------------------------------------------------------------
    Component {
        id: battery
        Column {
            width: parent ? parent.width : 288
            Header { title: "Battery"; trailing: Math.round(Sys.batteryLevel * 100) + " %" }
            MenuRow {
                enabledRow: false
                text: Sys.charging ? (Sys.batteryLevel >= 0.995 ? "Battery Is Fully Charged" : "Power Source: Power Adapter") : "Power Source: Battery"
            }
            MenuRow {
                visible: Sys.batteryTime !== ""
                enabledRow: false
                text: (Sys.charging ? "Time until full: " : "Time remaining: ") + Sys.batteryTime
            }
            Sep {}
            Item {
                width: parent.width; height: 30
                Text { x: 10; anchors.verticalCenter: parent.verticalCenter; text: "Low Power Mode"; font.family: Theme.font; font.pixelSize: 13; color: Theme.text }
                MacSwitch {
                    anchors.right: parent.right; anchors.rightMargin: 8; anchors.verticalCenter: parent.verticalCenter
                    checked: Sys.lowPower
                    onToggled: v => Sys.setLowPower(v)
                }
            }
            Sep {}
            MenuRow { text: "Battery Settings…"; onClicked: { Shell.closePopup(); Shell.openSettings("battery") } }
        }
    }

    // ---- Bluetooth ------------------------------------------------------------------------
    Component {
        id: bt
        Column {
            width: parent ? parent.width : 288
            Header { title: "Bluetooth"; hasSwitch: true; on: Sys.btEnabled; onToggled: v => Sys.setBt(v) }
            Sep { visible: Sys.btEnabled }
            SectionHeader { visible: Sys.btEnabled && Sys.btDevices.length > 0; text: "Devices" }
            Repeater {
                model: Sys.btEnabled ? Sys.btDevices : []
                IconRow {
                    required property var modelData
                    glyph: "bluetooth"
                    text: modelData.name
                    sub: modelData.connected && modelData.batteryAvailable ? Math.round(modelData.battery * 100) + " %" : ""
                    active: modelData.connected
                    onClicked: modelData.connected ? modelData.disconnect() : modelData.connect()
                }
            }
            Sep {}
            MenuRow { text: "Bluetooth Settings…"; onClicked: { Shell.closePopup(); Shell.openSettings("bluetooth") } }
        }
    }

    // ---- Sound ----------------------------------------------------------------------------
    Component {
        id: sound
        Column {
            width: parent ? parent.width : 288
            spacing: 2
            Header { title: "Sound" }
            MacSlider {
                x: 10; width: parent.width - 20
                value: Sys.muted ? 0 : Sys.volume
                onMoved: v => Sys.setVolume(v)
            }
            Item { width: 1; height: 6 }
            Sep {}
            SectionHeader { text: "Output" }
            Repeater {
                model: Sys.sinks
                IconRow {
                    required property var modelData
                    glyph: "speaker.2"
                    text: modelData.description || modelData.nickname || modelData.name
                    active: Sys.sink === modelData
                    onClicked: Sys.setSink(modelData)
                }
            }
            Sep {}
            MenuRow { text: "Sound Settings…"; onClicked: { Shell.closePopup(); Shell.openSettings("sound") } }
        }
    }

    // ---- Input source ---------------------------------------------------------------------
    Component {
        id: input
        Column {
            width: parent ? parent.width : 288
            Repeater {
                model: Sys.layouts
                MenuRow {
                    required property string modelData
                    required property int index
                    accentHover: true
                    text: (Sys.layoutShort === modelData.toUpperCase().slice(0, 2) ? "✓  " : "     ") + modelData.toUpperCase()
                    onClicked: { Sys.setLayout(index); Shell.closePopup() }
                }
            }
            Sep {}
            MenuRow { accentHover: true; text: "Show Emoji & Symbols"; onClicked: { Shell.closePopup(); Shell.openSpotlight("emoji") } }
            MenuRow { accentHover: true; text: "Open Keyboard Settings…"; onClicked: { Shell.closePopup(); Shell.openSettings("keyboard") } }
        }
    }
}
