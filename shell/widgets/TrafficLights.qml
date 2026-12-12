import QtQuick
import qs.config

// ● ● ●  close / minimise / zoom, glyphs on hover (for orchard's own windows).
Row {
    id: root
    property bool active: true
    property bool canMinimize: true
    property bool canZoom: true
    signal closeClicked()
    signal minimizeClicked()
    signal zoomClicked()
    spacing: 8
    readonly property bool hovered: h1.containsMouse || h2.containsMouse || h3.containsMouse

    component Light: Rectangle {
        id: l
        property color fill
        property string glyph
        property bool enabledLight: true
        property alias mouse: m
        signal clicked()
        width: 13; height: 13; radius: 6.5
        color: !root.active && !root.hovered || !enabledLight ? Theme.lightsIdle : fill
        border.width: 0.5
        border.color: Qt.rgba(0, 0, 0, 0.12)
        Glyph {
            anchors.centerIn: parent
            visible: root.hovered && l.enabledLight
            name: l.glyph; size: 9; weight: 1.5
            color: Qt.rgba(0, 0, 0, 0.55)
        }
        MouseArea { id: m; anchors.fill: parent; anchors.margins: -2; hoverEnabled: true; onClicked: if (l.enabledLight) l.clicked() }
    }
    Light { fill: Theme.close; glyph: "xmark"; onClicked: root.closeClicked(); id: c1 }
    Light { fill: Theme.minimize; glyph: "minus"; enabledLight: root.canMinimize; onClicked: root.minimizeClicked(); id: c2 }
    Light { fill: Theme.zoom; glyph: "plus"; enabledLight: root.canZoom; onClicked: root.zoomClicked(); id: c3 }
    property alias h1: c1.mouse
    property alias h2: c2.mouse
    property alias h3: c3.mouse
}
