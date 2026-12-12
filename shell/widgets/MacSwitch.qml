import QtQuick
import QtQuick.Effects
import qs.config

// macOS toggle switch (accent when on).
Item {
    id: root
    property bool checked: false
    property bool small: false
    signal toggled(bool on)
    implicitWidth: small ? 26 : 38
    implicitHeight: small ? 15 : 22
    Rectangle {
        anchors.fill: parent
        radius: height / 2
        color: root.checked ? Theme.accent : Theme.switchOff
        Behavior on color { ColorAnimation { duration: 150 } }
    }
    Rectangle {
        id: knob
        width: root.height - 4; height: width; radius: width / 2
        y: 2
        x: root.checked ? root.width - width - 2 : 2
        color: "#ffffff"
        Behavior on x { NumberAnimation { duration: 170; easing.type: Easing.OutCubic } }
        layer.enabled: true
        layer.effect: MultiEffect { shadowEnabled: true; shadowBlur: 0.2; shadowVerticalOffset: 1; shadowColor: Qt.rgba(0, 0, 0, 0.25) }
    }
    MouseArea {
        anchors.fill: parent
        onClicked: { root.checked = !root.checked; root.toggled(root.checked) }
    }
}
