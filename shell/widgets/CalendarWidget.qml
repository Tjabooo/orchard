import QtQuick
import qs.config
import qs.services

// The small Calendar widget: month name in red, the month grid, today in a red circle.
Popover {
    id: root
    radius: 22
    readonly property date now: Clock.now
    readonly property int year: now.getFullYear()
    readonly property int month: now.getMonth()
    readonly property int firstDow: (new Date(year, month, 1).getDay() + 6) % 7   // Monday first
    readonly property int days: new Date(year, month + 1, 0).getDate()

    Column {
        anchors.fill: parent
        anchors.margins: 12
        spacing: 4
        Text {
            text: Qt.formatDate(root.now, "MMMM").toUpperCase()
            font.family: Theme.font; font.pixelSize: 10; font.weight: Font.Bold
            color: Theme.red
        }
        Grid {
            columns: 7
            columnSpacing: 0
            rowSpacing: 1
            Repeater {
                model: ["M", "T", "W", "T", "F", "S", "S"]
                Text {
                    required property string modelData
                    width: (root.width - 24) / 7; height: 14
                    horizontalAlignment: Text.AlignHCenter
                    text: modelData
                    font.family: Theme.font; font.pixelSize: 8; font.weight: Font.Bold
                    color: Theme.textSecondary
                }
            }
            Repeater {
                model: 42
                Item {
                    required property int index
                    readonly property int day: index - root.firstDow + 1
                    readonly property bool inMonth: day >= 1 && day <= root.days
                    readonly property bool today: inMonth && day === root.now.getDate()
                    visible: index < Math.ceil((root.firstDow + root.days) / 7) * 7
                    width: (root.width - 24) / 7; height: 16
                    Rectangle {
                        anchors.centerIn: parent
                        width: 15; height: 15; radius: 7.5
                        color: Theme.red
                        visible: parent.today
                    }
                    Text {
                        anchors.centerIn: parent
                        text: parent.inMonth ? parent.day : ""
                        font.family: Theme.font; font.pixelSize: 9; font.weight: Font.DemiBold
                        color: parent.today ? "white" : (index % 7 >= 5 ? Theme.textSecondary : Theme.text)
                    }
                }
            }
        }
    }
}
