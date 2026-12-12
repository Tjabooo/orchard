pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Wayland
import Quickshell.Services.Notifications
import qs.config
import qs.services
import qs.widgets

// Notification banners: slide in at the top right, stay 5 s (critical ones until handled).
PanelWindow {
    id: win
    required property ShellScreen modelData
    screen: modelData
    readonly property bool primary: Quickshell.screens[0] === modelData
    visible: primary && Notifs.banners.length > 0 && !Shell.missionOpen && !(Shell.popup === "nc")
    anchors { top: true; right: true }
    margins.top: 0
    exclusionMode: ExclusionMode.Ignore
    implicitWidth: 380
    implicitHeight: 600
    color: "transparent"
    WlrLayershell.namespace: "orchard-banner"
    WlrLayershell.layer: WlrLayer.Overlay
    mask: Region { item: list }

    Column {
        id: list
        x: 12; y: Theme.barHeight + 8
        width: 356
        spacing: 8
        Repeater {
            model: Notifs.banners
            NotificationCard {
                id: card
                required property var modelData
                width: 356
                banner: true
                item: Notifs.get(modelData)
                property bool hovered: false
                Timer {
                    running: !!card.item && card.item.urgency !== NotificationUrgency.Critical
                    interval: card.item && card.item.n.expireTimeout > 0 ? Math.max(3000, card.item.n.expireTimeout) : 5000
                    onTriggered: Notifs.hideBanner(card.modelData)
                }
                NumberAnimation on x { from: 380; to: 0; duration: 320; easing.type: Easing.OutCubic }
            }
        }
    }
}
