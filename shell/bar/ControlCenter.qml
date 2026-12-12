pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Effects
import Quickshell
import qs.config
import qs.services
import qs.widgets

// Control Center (Tahoe): glass panel of glass modules.
Item {
    id: root
    implicitWidth: 340
    implicitHeight: col.implicitHeight + 28

    readonly property int gap: 10
    readonly property int half: (width - 28 - gap) / 2

    Popover { anchors.fill: parent; radius: 26 }

    component Module: Rectangle {
        radius: Theme.moduleRadius
        color: Theme.module
        border.width: 0.5
        border.color: Theme.dark ? Qt.rgba(1, 1, 1, 0.08) : Qt.rgba(1, 1, 1, 0.9)
    }
    component Circle: Rectangle {
        id: c
        property string glyph
        property bool on: false
        property real glyphSize: 15
        signal clicked()
        width: 30; height: 30; radius: 15
        color: on ? Theme.accent : (Theme.dark ? Qt.rgba(1, 1, 1, 0.14) : Qt.rgba(0, 0, 0, 0.08))
        Glyph { anchors.centerIn: parent; name: c.glyph; size: c.glyphSize; color: c.on ? "white" : Theme.text }
        MouseArea { anchors.fill: parent; onClicked: c.clicked() }
    }
    component Label2: Item {
        id: l
        property string title
        property string sub
        property bool clickable: false
        signal clicked()
        implicitWidth: lc.implicitWidth; implicitHeight: lc.implicitHeight
        Column {
            id: lc
            Text { text: l.title; font.family: Theme.font; font.pixelSize: 13; font.weight: Font.DemiBold; color: Theme.text }
            Text { visible: l.sub !== ""; text: l.sub; font.family: Theme.font; font.pixelSize: 11; color: Theme.textSecondary; elide: Text.ElideRight; width: 110 }
        }
        MouseArea { anchors.fill: parent; enabled: l.clickable; onClicked: l.clicked() }
    }

    Column {
        id: col
        x: 14; y: 14
        width: root.width - 28
        spacing: root.gap

        Row {
            spacing: root.gap
            // connectivity
            Module {
                width: root.half; height: 152
                Column {
                    anchors.fill: parent; anchors.margins: 12
                    spacing: 12
                    Row {
                        spacing: 9
                        Circle {
                            on: Sys.wifiEnabled
                            onClicked: Sys.setWifi(!Sys.wifiEnabled)
                            WifiGlyph { anchors.centerIn: parent; size: 15; off: false; signal: 100; color: Sys.wifiEnabled ? "white" : Theme.text }
                        }
                        Label2 {
                            anchors.verticalCenter: parent.verticalCenter
                            title: "Wi-Fi"
                            sub: !Sys.wifiEnabled ? "Off" : Sys.activeNetwork ? Sys.activeNetwork.name : (Sys.wiredDevice ? "Ethernet" : "Not Connected")
                            clickable: true; onClicked: Shell.openPopup("wifi", Shell.popupScreen, Shell.popupX, Shell.popupRight)
                        }
                    }
                    Row {
                        spacing: 9
                        Circle { glyph: "bluetooth"; on: Sys.btEnabled; onClicked: Sys.setBt(!Sys.btEnabled) }
                        Label2 {
                            anchors.verticalCenter: parent.verticalCenter
                            title: "Bluetooth"
                            sub: Sys.btAdapter ? (Sys.btEnabled ? (Sys.btDevices.filter(d => d.connected).map(d => d.name)[0] || "On") : "Off") : "Unavailable"
                            clickable: true; onClicked: Shell.openPopup("bt", Shell.popupScreen, Shell.popupX, Shell.popupRight)
                        }
                    }
                    Row {
                        spacing: 9
                        Circle {
                            glyph: Sys.hasBattery ? "bolt.fill" : "network"
                            on: Sys.hasBattery ? Sys.lowPower : Sys.wiredDevice !== null
                            onClicked: if (Sys.hasBattery) Sys.setLowPower(!Sys.lowPower)
                        }
                        Label2 {
                            anchors.verticalCenter: parent.verticalCenter
                            title: Sys.hasBattery ? "Low Power" : "Ethernet"
                            sub: Sys.hasBattery ? (Sys.lowPower ? "On" : "Off") : (Sys.wiredDevice ? "Connected" : "Not Connected")
                        }
                    }
                }
            }
            // Now Playing
            Module {
                width: root.half; height: 152
                Column {
                    anchors.fill: parent; anchors.margins: 12
                    spacing: 8
                    Rectangle {
                        width: 52; height: 52; radius: 10
                        color: Theme.fillStrong
                        clip: true
                        Image {
                            anchors.fill: parent
                            source: Sys.player ? Sys.player.trackArtUrl : ""
                            fillMode: Image.PreserveAspectCrop
                            sourceSize: Qt.size(128, 128)
                        }
                        Glyph {
                            visible: !Sys.player || !Sys.player.trackArtUrl
                            anchors.centerIn: parent; name: "play.fill"; size: 20; color: Theme.textSecondary
                        }
                    }
                    Text {
                        width: parent.width
                        text: Sys.player ? (Sys.player.trackTitle || Sys.player.identity) : "Not Playing"
                        elide: Text.ElideRight
                        font.family: Theme.font; font.pixelSize: 13; font.weight: Font.DemiBold; color: Theme.text
                    }
                    Text {
                        width: parent.width
                        visible: !!Sys.player
                        text: Sys.player ? (Sys.player.trackArtist || "") : ""
                        elide: Text.ElideRight
                        font.family: Theme.font; font.pixelSize: 11; color: Theme.textSecondary
                    }
                    Row {
                        spacing: 16
                        visible: !!Sys.player
                        Glyph { name: "backward.fill"; size: 15; color: Theme.text; MouseArea { anchors.fill: parent; anchors.margins: -6; onClicked: Sys.player.previous() } }
                        Glyph { name: Sys.player && Sys.player.isPlaying ? "pause.fill" : "play.fill"; size: 17; color: Theme.text; MouseArea { anchors.fill: parent; anchors.margins: -6; onClicked: Sys.player.togglePlaying() } }
                        Glyph { name: "forward.fill"; size: 15; color: Theme.text; MouseArea { anchors.fill: parent; anchors.margins: -6; onClicked: Sys.player.next() } }
                    }
                }
            }
        }

        Row {
            spacing: root.gap
            // Focus
            Module {
                width: root.half; height: 58
                Row {
                    anchors.verticalCenter: parent.verticalCenter
                    x: 12; spacing: 9
                    Circle { glyph: "moon.fill"; on: Sys.dnd; onClicked: Sys.setDnd(!Sys.dnd)
                        color: on ? "#5e5ce6" : (Theme.dark ? Qt.rgba(1, 1, 1, 0.14) : Qt.rgba(0, 0, 0, 0.08)) }
                    Label2 { anchors.verticalCenter: parent.verticalCenter; title: "Focus"; sub: Sys.dnd ? "Do Not Disturb" : "" }
                }
                MouseArea { anchors.fill: parent; z: -1; onClicked: Sys.setDnd(!Sys.dnd) }
            }
            Row {
                spacing: root.gap
                Module {
                    width: (root.half - root.gap) / 2; height: 58
                    Glyph { anchors.centerIn: parent; name: Theme.dark ? "moon.fill" : "sun.max"; size: 20; color: Theme.text }
                    MouseArea { anchors.fill: parent; onClicked: Settings.s.appearance = Theme.dark ? "light" : "dark" }
                }
                Module {
                    width: (root.half - root.gap) / 2; height: 58
                    Glyph { anchors.centerIn: parent; name: "rectangle.on.rectangle"; size: 20; color: Theme.text }
                    MouseArea { anchors.fill: parent; onClicked: { Shell.closePopup(); Shell.openSettings("displays") } }
                }
            }
        }

        // VPN (Mullvad): circle toggles, the rest opens the server menu
        Module {
            visible: Vpn.available
            width: col.width; height: 58
            color: vpnMouse.containsMouse ? Theme.moduleHover : Theme.module
            MouseArea {
                id: vpnMouse
                anchors.fill: parent
                hoverEnabled: true
                onClicked: { Vpn.refresh(); Shell.openPopup("vpn", Shell.popupScreen, Shell.popupX, Shell.popupRight) }
            }
            Circle {
                id: vpnCircle
                x: 12; anchors.verticalCenter: parent.verticalCenter
                on: Vpn.connected
                color: Vpn.connected ? Theme.accent
                    : Vpn.busy ? Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.45)
                    : (Theme.dark ? Qt.rgba(1, 1, 1, 0.14) : Qt.rgba(0, 0, 0, 0.08))
                onClicked: Vpn.toggle()
                VpnBadge { anchors.centerIn: parent; size: 11; color: Vpn.connected || Vpn.busy ? "white" : Theme.text }
            }
            Column {
                anchors.left: vpnCircle.right; anchors.leftMargin: 9
                anchors.right: vpnChevron.left; anchors.rightMargin: 8
                anchors.verticalCenter: parent.verticalCenter
                Text { text: "VPN"; font.family: Theme.font; font.pixelSize: 13; font.weight: Font.DemiBold; color: Theme.text }
                Text {
                    width: parent.width
                    text: Vpn.summary
                    elide: Text.ElideRight
                    font.family: Theme.font; font.pixelSize: 11; color: Theme.textSecondary
                }
            }
            Glyph {
                id: vpnChevron
                anchors.right: parent.right; anchors.rightMargin: 14; anchors.verticalCenter: parent.verticalCenter
                name: "chevron.right"; size: 11; color: Theme.textSecondary
            }
        }

        Module {
            visible: Sys.hasBacklight
            width: col.width; height: 62
            Text { x: 14; y: 9; text: "Display"; font.family: Theme.font; font.pixelSize: 13; font.weight: Font.DemiBold; color: Theme.text }
            MacSlider {
                x: 14; y: 30; width: parent.width - 28
                glyph: "sun.max"
                value: Sys.brightness
                onMoved: v => Sys.setBrightness(v)
            }
        }

        Module {
            width: col.width; height: 62
            Text { x: 14; y: 9; text: "Sound"; font.family: Theme.font; font.pixelSize: 13; font.weight: Font.DemiBold; color: Theme.text }
            MacSlider {
                x: 14; y: 30; width: parent.width - 28 - 30
                glyph: Sys.volumeIcon
                value: Sys.muted ? 0 : Sys.volume
                onMoved: v => Sys.setVolume(v)
            }
            Glyph {
                anchors.right: parent.right; anchors.rightMargin: 14; y: 33
                name: "airplay"; size: 18; color: Theme.text
                MouseArea { anchors.fill: parent; anchors.margins: -6; onClicked: Shell.openPopup("sound", Shell.popupScreen, Shell.popupX, Shell.popupRight) }
            }
        }

        Item {
            width: col.width; height: 26
            Rectangle {
                anchors.centerIn: parent
                width: editText.implicitWidth + 24; height: 24; radius: 12
                color: editMouse.containsMouse ? Theme.moduleHover : Theme.module
                Text { id: editText; anchors.centerIn: parent; text: "Edit Controls"; font.family: Theme.font; font.pixelSize: 12; color: Theme.text }
                MouseArea { id: editMouse; anchors.fill: parent; hoverEnabled: true; onClicked: { Shell.closePopup(); Shell.openSettings("controlcenter") } }
            }
        }
    }
}
