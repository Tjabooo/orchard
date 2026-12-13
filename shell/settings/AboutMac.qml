pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Io
import qs.config
import qs.services
import qs.widgets

// About This Mac (Tahoe layout), or "About <App>" when Shell.aboutApp is set.
FloatingWindow {
    id: win
    title: Shell.aboutApp ? "About " + Apps.nameFor(Shell.aboutApp) : "About This Mac"
    visible: Shell.aboutOpen
    implicitWidth: 290
    implicitHeight: Shell.aboutApp ? 300 : 540
    color: "transparent"
    onVisibleChanged: if (!visible) Shell.aboutOpen = false

    readonly property var a: Sys.about
    property string version: ""
    Process {
        id: ver
        running: false
        stdout: StdioCollector { onStreamFinished: win.version = text.trim() ? "Version " + text.trim().split(" ").pop() : "" }
    }
    Connections {
        target: Shell
        function onAboutOpenChanged() {
            if (!Shell.aboutOpen || !Shell.aboutApp) return
            win.version = ""
            const e = Apps.entryFor(Shell.aboutApp)
            const exe = e && e.command && e.command.length ? e.command[0] : Shell.aboutApp
            ver.command = ["sh", "-c", 'p=$(command -v "$1") && pacman -Qo -q "$(readlink -f "$p")" 2>/dev/null | head -1 | xargs -r pacman -Q', "sh", exe]
            ver.running = true
        }
    }
    readonly property bool laptop: Sys.isLaptop
    readonly property string modelName: {
        const m = (a.model || "").trim()
        if (!m || /to be filled|system product|default string/i.test(m)) return laptop ? "Laptop" : "Desktop"
        // drop SKU codes ("UM5606WA_UM5606WA") so it reads like "MacBook Air"
        const words = m.split("_")[0].split(/\s+/).filter(w => !/^[A-Z]{1,4}\d{3,}[A-Z0-9]*$/.test(w))
        return words.join(" ") || m
    }

    Rectangle {
        anchors.fill: parent
        radius: Theme.windowRadius
        color: Theme.windowGlass
        Glass { anchors.fill: parent; radius: parent.radius; z: 100 }

        MouseArea { anchors.fill: parent; onPressed: win.contentItem.Window.window.startSystemMove() }
        TrafficLights {
            x: 14; y: 14
            active: !!Hyprland.activeToplevel && Hyprland.activeToplevel.title === win.title
            canMinimize: false; canZoom: false
            onCloseClicked: Shell.aboutOpen = false
        }

        // ---- About <App> ----
        Column {
            visible: !!Shell.aboutApp
            anchors.horizontalCenter: parent.horizontalCenter
            y: 52; spacing: 8
            Image {
                anchors.horizontalCenter: parent.horizontalCenter
                width: 96; height: 96; sourceSize: Qt.size(192, 192)
                source: Shell.aboutApp ? Apps.iconFor(Shell.aboutApp) : ""
            }
            Text { anchors.horizontalCenter: parent.horizontalCenter; text: Apps.nameFor(Shell.aboutApp); font.family: Theme.fontDisplay; font.pixelSize: 20; font.weight: Font.Bold; color: Theme.text }
            Text { anchors.horizontalCenter: parent.horizontalCenter; text: win.version; font.family: Theme.font; font.pixelSize: 11; color: Theme.textSecondary }
            Item { width: 1; height: 18 }
            Text { anchors.horizontalCenter: parent.horizontalCenter; text: "Running on orchard"; font.family: Theme.font; font.pixelSize: 10; color: Theme.textTertiary }
        }

        // ---- About This Mac ----
        Column {
            visible: !Shell.aboutApp
            width: parent.width - 40
            anchors.horizontalCenter: parent.horizontalCenter
            y: 46
            spacing: 0

            // device illustration
            Item {
                width: parent.width; height: 150
                // laptop: lid + base;  desktop: display + stand
                Rectangle {
                    id: lid
                    anchors.horizontalCenter: parent.horizontalCenter
                    y: win.laptop ? 14 : 4
                    width: win.laptop ? 170 : 176; height: win.laptop ? 108 : 112
                    radius: win.laptop ? 8 : 6
                    color: "#1d1d1f"
                    border.width: 2; border.color: Theme.dark ? "#6e6e73" : "#c7c7cc"
                    Rectangle {
                        anchors.fill: parent; anchors.margins: win.laptop ? 5 : 6
                        radius: 3; clip: true
                        Image {
                            anchors.fill: parent
                            source: Theme.wallpaperUrl
                            sourceSize: Qt.size(320, 200); fillMode: Image.PreserveAspectCrop
                        }
                        Rectangle { visible: win.laptop; anchors.horizontalCenter: parent.horizontalCenter; width: 22; height: 5; radius: 2; color: "#1d1d1f" }
                    }
                }
                Rectangle {
                    visible: win.laptop
                    anchors.horizontalCenter: parent.horizontalCenter
                    anchors.top: lid.bottom
                    width: 200; height: 7; radius: 3
                    gradient: Gradient {
                        GradientStop { position: 0; color: Theme.dark ? "#a1a1a6" : "#d2d2d7" }
                        GradientStop { position: 1; color: Theme.dark ? "#6e6e73" : "#aeaeb2" }
                    }
                    Rectangle { anchors.horizontalCenter: parent.horizontalCenter; width: 34; height: 3; radius: 1.5; color: Theme.dark ? "#7c7c80" : "#bcbcc0" }
                }
                Rectangle {
                    visible: !win.laptop
                    anchors.horizontalCenter: parent.horizontalCenter
                    anchors.top: lid.bottom
                    width: 34; height: 22
                    color: Theme.dark ? "#8e8e93" : "#c7c7cc"
                }
                Rectangle {
                    visible: !win.laptop
                    anchors.horizontalCenter: parent.horizontalCenter
                    y: lid.y + lid.height + 22
                    width: 70; height: 4; radius: 2
                    color: Theme.dark ? "#a1a1a6" : "#d2d2d7"
                }
            }

            Text {
                width: parent.width; horizontalAlignment: Text.AlignHCenter
                text: win.modelName
                font.family: Theme.fontDisplay; font.pixelSize: 26; font.weight: Font.Bold
                color: Theme.text
                height: 34
                fontSizeMode: Text.HorizontalFit; minimumPixelSize: 15
                verticalAlignment: Text.AlignVCenter
                elide: Text.ElideRight
            }
            Text {
                width: parent.width; horizontalAlignment: Text.AlignHCenter
                text: [win.a.vendor, win.a.year].filter(x => x && !/to be filled/i.test(x)).join(", ")
                font.family: Theme.font; font.pixelSize: 12
                color: Theme.textSecondary
            }
            Item { width: 1; height: 22 }

            Repeater {
                model: [
                    ["Chip", (win.a.cpu || "").replace(/\(R\)|\(TM\)|CPU|Processor/g, "").replace(/\s+@.*$/, "").replace(/\s+/g, " ").trim()],
                    ["Graphics", (win.a.gpu || "").replace(/\[|\]|Corporation|Advanced Micro Devices, Inc\.|\(rev .*\)/g, "").replace(/\s+/g, " ").trim()],
                    ["Memory", win.a.mem ? win.a.mem + " GB" : ""],
                    ["Startup disk", win.a.disk || ""],
                    ["System", (win.a.os || "Linux") + " " + (win.a.kernel ? "(" + win.a.kernel.split("-")[0] + ")" : "")]
                ].filter(r => r[1])
                Row {
                    id: r
                    required property var modelData
                    width: parent.width
                    spacing: 10
                    topPadding: 3; bottomPadding: 3
                    Text { width: (r.width - 10) * 0.42; horizontalAlignment: Text.AlignRight; text: r.modelData[0]; font.family: Theme.font; font.pixelSize: 11; font.weight: Font.DemiBold; color: Theme.text }
                    Text { width: (r.width - 10) * 0.58; text: r.modelData[1]; font.family: Theme.font; font.pixelSize: 11; color: Theme.textSecondary; wrapMode: Text.Wrap; maximumLineCount: 2; elide: Text.ElideRight }
                }
            }
            Item { width: 1; height: 20 }
            SButton {
                anchors.horizontalCenter: parent.horizontalCenter
                text: "More Info…"
                onClicked: { Shell.aboutOpen = false; Shell.openSettings("general") }
            }
            Item { width: 1; height: 26 }
            Text {
                width: parent.width; horizontalAlignment: Text.AlignHCenter
                text: "orchard · macOS Tahoe look for Hyprland\nMIT License"
                font.family: Theme.font; font.pixelSize: 9
                color: Theme.textTertiary
            }
        }
    }
}
