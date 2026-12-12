pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Effects
import Quickshell
import qs.config
import qs.services
import qs.widgets

// Notification Center (click the clock): notifications grouped by app, then widgets.
Item {
    id: root
    property real maxHeight: 900
    implicitWidth: 356
    implicitHeight: Math.min(maxHeight, flick.contentHeight + 4)

    Flickable {
        id: flick
        anchors.fill: parent
        contentHeight: col.implicitHeight
        clip: true
        boundsBehavior: Flickable.StopAtBounds

        Column {
            id: col
            width: root.width
            spacing: 10

            Item {
                visible: Notifs.list.length > 0
                width: parent.width; height: 24
                Text {
                    x: 8; anchors.verticalCenter: parent.verticalCenter
                    text: "Notifications"
                    font.family: Theme.fontDisplay; font.pixelSize: 15; font.weight: Font.Bold
                    color: "white"
                    layer.enabled: true
                    layer.effect: MultiEffect { shadowEnabled: true; shadowBlur: 0.4; shadowColor: Qt.rgba(0, 0, 0, 0.5) }
                }
                Rectangle {
                    anchors.right: parent.right; anchors.rightMargin: 4; anchors.verticalCenter: parent.verticalCenter
                    width: clearText.implicitWidth + 18; height: 22; radius: 11
                    color: Theme.popover
                    Text { id: clearText; anchors.centerIn: parent; text: "Clear All"; font.family: Theme.font; font.pixelSize: 11; font.weight: Font.Medium; color: Theme.text }
                    MouseArea { anchors.fill: parent; onClicked: Notifs.clearAll() }
                }
            }

            Repeater {
                model: Notifs.groups
                NotificationCard {
                    required property var modelData
                    width: col.width
                    item: modelData.items[0]
                    stackCount: modelData.items.length
                }
            }

            // ---- widgets ----------------------------------------------------------------
            Row {
                spacing: 10
                CalendarWidget { width: (col.width - 10) / 2; height: (col.width - 10) / 2 }
                Popover {
                    width: (col.width - 10) / 2; height: (col.width - 10) / 2
                    radius: 22
                    Column {
                        anchors.centerIn: parent
                        spacing: 2
                        Text {
                            anchors.horizontalCenter: parent.horizontalCenter
                            text: Qt.formatDateTime(Clock.now, "HH:mm")
                            font.family: Theme.fontRounded; font.pixelSize: 40; font.weight: Font.DemiBold
                            color: Theme.text
                        }
                        Text {
                            anchors.horizontalCenter: parent.horizontalCenter
                            text: Qt.formatDateTime(Clock.now, "dddd")
                            font.family: Theme.font; font.pixelSize: 12; font.weight: Font.DemiBold
                            color: Theme.red
                        }
                        Text {
                            anchors.horizontalCenter: parent.horizontalCenter
                            text: Qt.formatDateTime(Clock.now, "d MMMM yyyy")
                            font.family: Theme.font; font.pixelSize: 11
                            color: Theme.textSecondary
                        }
                    }
                }
            }

            Popover {
                visible: Sys.hasBattery || Sys.btDevices.some(d => d.batteryAvailable)
                width: col.width; height: 100
                radius: 22
                Row {
                    anchors.centerIn: parent
                    spacing: 26
                    Repeater {
                        model: {
                            const out = []
                            if (Sys.hasBattery) out.push({ name: Sys.about.model || "This Computer", level: Sys.batteryLevel, charging: Sys.charging, glyph: "display" })
                            for (const d of Sys.btDevices) if (d.batteryAvailable && d.connected) out.push({ name: d.name, level: d.battery, charging: false, glyph: "bluetooth" })
                            return out.slice(0, 4)
                        }
                        Column {
                            id: bc
                            required property var modelData
                            spacing: 6
                            Item {
                                width: 52; height: 52
                                Canvas {
                                    anchors.fill: parent
                                    property real lvl: bc.modelData.level
                                    onLvlChanged: requestPaint()
                                    onPaint: {
                                        const c = getContext("2d"); c.reset()
                                        c.lineWidth = 5; c.lineCap = "round"
                                        c.strokeStyle = Theme.dark ? "rgba(255,255,255,0.15)" : "rgba(0,0,0,0.1)"
                                        c.beginPath(); c.arc(26, 26, 22, 0, Math.PI * 2); c.stroke()
                                        c.strokeStyle = lvl <= 0.2 ? "#ff3b30" : "#34c759"
                                        c.beginPath(); c.arc(26, 26, 22, -Math.PI / 2, -Math.PI / 2 + Math.PI * 2 * lvl); c.stroke()
                                    }
                                }
                                Glyph { anchors.centerIn: parent; name: bc.modelData.charging ? "bolt.fill" : bc.modelData.glyph; size: 18; color: Theme.text }
                            }
                            Text {
                                anchors.horizontalCenter: parent.horizontalCenter
                                text: Math.round(bc.modelData.level * 100) + "%"
                                font.family: Theme.font; font.pixelSize: 12; font.weight: Font.DemiBold; color: Theme.text
                            }
                        }
                    }
                }
            }

            Item {
                width: col.width; height: 30
                Rectangle {
                    anchors.horizontalCenter: parent.horizontalCenter
                    width: ew.implicitWidth + 24; height: 26; radius: 13
                    color: Theme.popover
                    Text { id: ew; anchors.centerIn: parent; text: "Edit Widgets"; font.family: Theme.font; font.pixelSize: 12; font.weight: Font.Medium; color: Theme.text }
                }
            }
        }
    }
}
