import QtQuick
import qs.config
Item {
    implicitHeight: 11
    width: parent ? parent.width : 100
    Rectangle { x: 10; width: parent.width - 20; height: 1; anchors.verticalCenter: parent.verticalCenter; color: Theme.separator }
}
