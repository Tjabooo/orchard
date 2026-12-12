pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Effects
import Quickshell
import Quickshell.Wayland
import Quickshell.Services.SystemTray
import qs.config
import qs.services
import qs.widgets

// The macOS menu bar:  Apple menu · app name · app menus  …  extras · Control Center · clock
PanelWindow {
    id: bar
    required property ShellScreen modelData
    screen: modelData

    anchors { top: true; left: true; right: true }
    implicitHeight: Theme.barHeight
    exclusiveZone: Theme.barHeight
    color: "transparent"
    WlrLayershell.namespace: "orchard-bar"
    // over a fullscreen game only while you're tabbed out of it
    readonly property bool overGame: Wm.fullscreenBehind(modelData)
    WlrLayershell.layer: overGame ? WlrLayer.Overlay : WlrLayer.Top
    // a mapped layer surface keeps its layer, so remap to move it
    property bool remapping: false
    onOverGameChanged: { remapping = true; remapTimer.restart() }
    Timer { id: remapTimer; interval: 30; onTriggered: bar.remapping = false }
    visible: !Shell.missionOpen && !remapping

    readonly property color fg: Theme.barText

    Connections {
        target: Shell
        function onWalkRequestChanged() {
            if (Shell.walkRequest === -99 || Shell.popupScreen !== bar.modelData) return
            const i = Shell.walkRequest
            Shell.walkRequest = -99
            if (i < 0) appleBtn.openIt(false)
            else { const t = titles.itemAt(i); if (t) t.openIt(false) }
        }
    }

    Rectangle {
        anchors.fill: parent
        visible: Settings.s.menuBarBackground
        color: Theme.barBackground
    }

    Item {
        id: content
        anchors.fill: parent
        layer.enabled: !Settings.s.menuBarBackground
        layer.effect: MultiEffect {
            shadowEnabled: true
            shadowColor: Theme.barLight ? Qt.rgba(1, 1, 1, 0.35) : Qt.rgba(0, 0, 0, 0.35)
            shadowBlur: 0.35
            shadowVerticalOffset: 0
            shadowHorizontalOffset: 0
        }

        // ---- left: Apple menu + app menus ------------------------------------------------
        Row {
            id: left
            x: 8
            height: parent.height

            BarButton {
                id: appleBtn
                popupId: "apple"
                screen: bar.modelData
                hpad: 11
                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    anchors.verticalCenterOffset: -1
                    text: Theme.appleLogo
                    font.family: Theme.font
                    font.pixelSize: 16
                    color: bar.fg
                }
            }

            Repeater {
                id: titles
                model: Menus.appMenus
                BarButton {
                    id: title
                    required property var modelData
                    required property int index
                    popupId: "app:" + index
                    screen: bar.modelData
                    data: modelData
                    hpad: 9
                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        text: title.modelData.title
                        font.family: Theme.font
                        font.pixelSize: 13
                        font.weight: title.modelData.bold ? Font.Bold : Font.Medium
                        color: bar.fg
                    }
                }
            }
        }

        // ---- right: menu bar extras ------------------------------------------------------
        Row {
            id: right
            anchors.right: parent.right
            anchors.rightMargin: 8
            height: parent.height
            spacing: 2
            layoutDirection: Qt.LeftToRight

            // app status items (StatusNotifierItems), monochrome like macOS extras
            Repeater {
                model: SystemTray.items
                Item {
                    id: tray
                    required property SystemTrayItem modelData
                    width: 26; height: bar.height
                    Rectangle {
                        anchors.centerIn: parent
                        width: parent.width; height: Theme.barHeight - 3; radius: height / 2
                        color: Theme.barHighlight
                        opacity: trayMouse.pressed ? 1 : 0
                    }
                    Image {
                        id: trayIcon
                        anchors.centerIn: parent
                        width: 16; height: 16
                        sourceSize: Qt.size(32, 32)
                        source: tray.modelData.icon
                        // symbolic icons are templates: tint them like macOS menu bar extras
                        layer.enabled: String(tray.modelData.icon).includes("symbolic")
                        layer.effect: MultiEffect { colorization: 1; colorizationColor: bar.fg; brightness: 1 }
                    }
                    MouseArea {
                        id: trayMouse
                        anchors.fill: parent
                        acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
                        onClicked: ev => {
                            const it = tray.modelData
                            if (ev.button === Qt.MiddleButton) it.secondaryActivate()
                            else if (ev.button === Qt.RightButton || it.onlyMenu) {
                                if (it.hasMenu) { const p = tray.mapToItem(null, 0, bar.height); it.display(bar, p.x, p.y) }
                            } else it.activate()
                        }
                    }
                }
            }

            BarButton {
                visible: Settings.s.showNowPlaying && Sys.player !== null
                popupId: "media"
                screen: bar.modelData
                menuLike: false
                Glyph {
                    anchors.verticalCenter: parent.verticalCenter
                    name: Sys.player && Sys.player.isPlaying ? "pause.fill" : "play.fill"
                    size: 14; color: bar.fg
                }
            }

            BarButton {
                visible: Settings.s.showInput && Sys.layouts.length > 1
                popupId: "input"
                screen: bar.modelData
                menuLike: false
                hpad: 7
                Rectangle {
                    anchors.verticalCenter: parent.verticalCenter
                    width: inputText.implicitWidth + 8; height: 15; radius: 4
                    color: "transparent"
                    border.width: 1.2
                    border.color: bar.fg
                    Text {
                        id: inputText
                        anchors.centerIn: parent
                        text: Sys.layoutShort
                        font.family: Theme.font; font.pixelSize: 10; font.weight: Font.DemiBold
                        color: bar.fg
                    }
                }
            }

            // mic mute: click toggles; red slash while muted
            Item {
                visible: Settings.s.showMic
                implicitWidth: 16 + 14
                implicitHeight: Theme.barHeight
                Rectangle {
                    anchors.centerIn: parent
                    width: parent.width; height: Theme.barHeight - 3; radius: height / 2
                    color: Theme.barHighlight
                    opacity: micMouse.pressed ? 1 : 0
                    Behavior on opacity { NumberAnimation { duration: 90 } }
                }
                Glyph {
                    anchors.centerIn: parent
                    name: Sys.micMuted ? "mic.slash" : "mic"
                    size: 15
                    color: Sys.micMuted ? "#ff453a" : bar.fg
                }
                MouseArea { id: micMouse; anchors.fill: parent; onClicked: Sys.toggleMic() }
            }

            BarButton {
                visible: Settings.s.showSound
                popupId: "sound"
                screen: bar.modelData
                menuLike: false
                Glyph { anchors.verticalCenter: parent.verticalCenter; name: Sys.volumeIcon; size: 16; color: bar.fg }
            }

            BarButton {
                visible: Settings.s.showBluetooth && Sys.btAdapter !== null
                popupId: "bt"
                screen: bar.modelData
                menuLike: false
                Glyph { anchors.verticalCenter: parent.verticalCenter; name: "bluetooth"; size: 15; color: Sys.btEnabled ? bar.fg : Theme.barTextDim }
            }

            BarButton {
                visible: Settings.s.showVpn && Vpn.available
                popupId: "vpn"
                screen: bar.modelData
                menuLike: false
                onActivated: Vpn.refresh()
                VpnBadge {
                    anchors.verticalCenter: parent.verticalCenter
                    size: 14
                    filled: Vpn.connected
                    color: Vpn.wantsOn ? bar.fg : Theme.barTextDim
                    opacity: Vpn.busy ? 0.6 : 1
                }
            }

            BarButton {
                visible: Sys.hasBattery
                popupId: "battery"
                screen: bar.modelData
                menuLike: false
                Row {
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 5
                    Text {
                        visible: Settings.s.batteryPercent
                        anchors.verticalCenter: parent.verticalCenter
                        text: Math.round(Sys.batteryLevel * 100) + "%"
                        font.family: Theme.font; font.pixelSize: 12; font.weight: Font.Medium
                        color: bar.fg
                    }
                    BatteryGlyph {
                        anchors.verticalCenter: parent.verticalCenter
                        level: Sys.batteryLevel
                        charging: Sys.charging
                        color: bar.fg
                    }
                }
            }

            BarButton {
                visible: Settings.s.showWifi && Sys.wifiDevice !== null
                popupId: "wifi"
                screen: bar.modelData
                menuLike: false
                WifiGlyph {
                    anchors.verticalCenter: parent.verticalCenter
                    size: 17
                    off: !Sys.wifiEnabled || !Sys.activeNetwork
                    signal: Sys.wifiSignal * 100
                    color: bar.fg
                }
            }

            BarButton {
                visible: Settings.s.showSpotlight
                popupId: "spotlight-btn"
                screen: bar.modelData
                menuLike: false
                onActivated: { Shell.closePopup(); Shell.toggleSpotlight() }
                Glyph { anchors.verticalCenter: parent.verticalCenter; name: "magnifyingglass"; size: 15; color: bar.fg }
            }

            BarButton {
                popupId: "cc"
                screen: bar.modelData
                menuLike: false
                Glyph { anchors.verticalCenter: parent.verticalCenter; name: "switch.2"; size: 16; color: bar.fg }
            }

            BarButton {
                popupId: "nc"
                screen: bar.modelData
                menuLike: false
                hpad: 9
                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    font.family: Theme.font
                    font.pixelSize: 13
                    font.weight: Font.Medium
                    font.features: { "tnum": 1 }
                    color: bar.fg
                    text: Qt.formatDateTime(Clock.now,
                        (Settings.s.clockWeekday ? "ddd " : "") + (Settings.s.clockDate ? "d MMM  " : " ")
                        + (Settings.s.clock24 ? "HH:mm" : "h:mm") + (Settings.s.clockSeconds ? ":ss" : "")
                        + (Settings.s.clock24 ? "" : " AP"))
                }
            }
        }
    }
}
