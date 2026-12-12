pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Wayland
import qs.config
import qs.services
import qs.widgets

// Full-screen transparent overlay that holds whatever the menu bar opened. A click anywhere
// outside closes it (and is swallowed, like macOS); the menu bar strip stays live so
// hovering other titles switches menus.
PanelWindow {
    id: layer
    required property ShellScreen modelData
    screen: modelData

    readonly property bool active: Shell.popup !== "" && Shell.popup !== "spotlight-btn" && Shell.popupScreen === modelData
    visible: active
    anchors { top: true; bottom: true; left: true; right: true }
    exclusionMode: ExclusionMode.Ignore
    color: "transparent"
    WlrLayershell.namespace: "orchard-popup"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: active ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None

    mask: Region {
        item: catcher
        Region { item: Shell.popup === "ctx" ? null : barStrip; intersection: Intersection.Subtract }
    }

    readonly property string kind: Shell.popup === "apple" || Shell.popup.startsWith("app:") || Shell.popup === "ctx" ? "menu" : Shell.popup
    readonly property var menuItems: Shell.popup === "apple" ? Menus.appleMenu
        : Shell.popup.startsWith("app:") ? (Menus.appMenus[parseInt(Shell.popup.slice(4))] || { items: [] }).items
        : Shell.popup === "ctx" ? (Shell.popupData || []) : []

    Item { id: barStrip; width: parent.width; height: Theme.barHeight }
    MouseArea {
        id: catcher
        anchors.fill: parent
        acceptedButtons: Qt.AllButtons
        onPressed: Shell.closePopup()
    }

    Item {
        id: keys
        anchors.fill: parent
        focus: layer.active
        Keys.onPressed: ev => {
            if (ev.key === Qt.Key_Escape) { Shell.closePopup(); ev.accepted = true; return }
            if (layer.kind === "menu" && loader.item) {
                if (loader.item.key(ev)) { ev.accepted = true; return }
                // ← / → walk along the menu bar
                if (ev.key === Qt.Key_Left || ev.key === Qt.Key_Right) {
                    const n = Menus.appMenus.length
                    const cur = Shell.popup === "apple" ? -1 : parseInt(Shell.popup.slice(4))
                    let next = cur + (ev.key === Qt.Key_Right ? 1 : -1)
                    if (next < -1) next = n - 1
                    if (next >= n) next = -1
                    layer.walkTo(next)
                    ev.accepted = true
                }
            }
        }
    }
    // keyboard walking needs the title positions: ask the bar to re-open at the next title
    function walkTo(i) { Shell.walkRequest = i }

    Loader {
        id: loader
        active: layer.active
        sourceComponent: layer.kind === "menu" ? menuComp
            : layer.kind === "cc" ? ccComp
            : layer.kind === "nc" ? ncComp
            : ["wifi", "battery", "bt", "sound", "input", "vpn"].includes(layer.kind) ? statusComp
            : null
        x: {
            if (!item) return 0
            if (layer.kind === "menu") return Math.min(Shell.popupX, layer.width - item.width - 6)
            if (layer.kind === "nc") return layer.width - item.width - 10
            return Math.max(8, Math.min(Shell.popupRight - item.width + 6, layer.width - item.width - 8))
        }
        y: Shell.popup === "ctx"
            ? (Shell.popupAbove ? Math.max(Theme.barHeight + 3, Shell.popupY - (item ? item.height : 0))
                                : Math.min(Shell.popupY, layer.height - (item ? item.height : 0) - 6))
            : Theme.barHeight + (layer.kind === "menu" ? 3 : 6)

        // open animation: macOS menus appear instantly; panels fade + drop slightly
        opacity: 0
        onLoaded: { opacity = 0; appear.restart() }
        NumberAnimation { id: appear; target: loader; property: "opacity"; from: layer.kind === "menu" ? 0.6 : 0; to: 1; duration: layer.kind === "menu" ? 60 : 140; easing.type: Easing.OutCubic }
    }

    Component {
        id: menuComp
        MacMenu {
            items: layer.menuItems
            minWidth: Shell.popup === "apple" ? 230 : 200
            availRight: layer.width - 6
        }
    }
    Component { id: ccComp; ControlCenter {} }
    Component { id: ncComp; NotificationCenter { maxHeight: layer.height - Theme.barHeight - 20 } }
    Component { id: statusComp; StatusMenus { kind: layer.kind } }
}
