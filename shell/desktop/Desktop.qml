pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Effects
import Qt.labs.folderlistmodel
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import qs.config
import qs.services
import qs.widgets

// Wallpaper + desktop: the Tahoe day/night wallpaper, files on ~/Desktop as icons down the
// right edge, and the desktop's right-click menu.
PanelWindow {
    id: desk
    required property ShellScreen modelData
    screen: modelData
    anchors { top: true; bottom: true; left: true; right: true }
    exclusionMode: ExclusionMode.Ignore
    WlrLayershell.layer: WlrLayer.Background
    WlrLayershell.namespace: "orchard-desktop"
    color: "black"

    readonly property string wpDir: Settings.dataDir + "/wallpapers/"
    readonly property string wallpaper: Theme.wallpaperUrl

    // crossfade between wallpapers
    property bool flip: false
    Image {
        id: imgA
        anchors.fill: parent
        fillMode: Image.PreserveAspectCrop
        sourceSize: Qt.size(desk.width * 2, desk.height * 2)
        asynchronous: true
        opacity: desk.flip ? 0 : 1
        Behavior on opacity { NumberAnimation { duration: 700; easing.type: Easing.InOutQuad } }
    }
    Image {
        id: imgB
        anchors.fill: parent
        fillMode: Image.PreserveAspectCrop
        sourceSize: Qt.size(desk.width * 2, desk.height * 2)
        asynchronous: true
        opacity: desk.flip ? 1 : 0
        Behavior on opacity { NumberAnimation { duration: 700; easing.type: Easing.InOutQuad } }
    }
    onWallpaperChanged: {
        const target = flip ? imgA : imgB
        target.source = wallpaper
    }
    Component.onCompleted: { imgA.source = wallpaper; sampler.go() }
    Connections {
        target: imgA
        function onStatusChanged() { if (imgA.status === Image.Ready && imgA.source == desk.wallpaper) { desk.flip = false; sampler.go() } }
    }
    Connections {
        target: imgB
        function onStatusChanged() { if (imgB.status === Image.Ready && imgB.source == desk.wallpaper) { desk.flip = true; sampler.go() } }
    }

    // how bright the strip under the menu bar is -> dark or light menu bar text
    Canvas {
        id: sampler
        width: 48; height: 4
        visible: false
        property string src: ""
        function go() {
            if (Quickshell.screens[0] !== desk.modelData) return
            src = desk.wallpaper
            loadImage(src)
            requestPaint()
        }
        onImageLoaded: requestPaint()
        onPaint: {
            if (!src || !isImageLoaded(src)) return
            const c = getContext("2d")
            c.drawImage(src, 0, 0, 48, 4)
            const d = c.getImageData(0, 0, 48, 1).data
            let sum = 0
            for (let i = 0; i < d.length; i += 4) sum += 0.2126 * d[i] + 0.7152 * d[i + 1] + 0.0722 * d[i + 2]
            Theme.wallpaperTopLuma = sum / (d.length / 4) / 255
        }
    }

    // ---- desktop icons --------------------------------------------------------------------
    FolderListModel {
        id: files
        folder: "file://" + Settings.home + "/Desktop"
        showDirsFirst: true
        showHidden: false
        sortField: FolderListModel.Name
    }
    property int selected: -1

    function iconFor(name, isDir) {
        if (isDir) return Quickshell.iconPath("folder", true)
        const ext = name.split(".").pop().toLowerCase()
        const map = {
            pdf: "application-pdf", txt: "text-x-generic", md: "text-markdown", zip: "package-x-generic",
            gz: "package-x-generic", xz: "package-x-generic", tar: "package-x-generic", mp4: "video-x-generic",
            mkv: "video-x-generic", webm: "video-x-generic", mov: "video-x-generic", mp3: "audio-x-generic",
            flac: "audio-x-generic", ogg: "audio-x-generic", wav: "audio-x-generic", sh: "text-x-script",
            py: "text-x-python", js: "text-x-javascript", html: "text-html", json: "text-x-generic",
            desktop: "application-x-executable", iso: "application-x-cd-image", deb: "package-x-generic"
        }
        return Quickshell.iconPath(map[ext] || "text-x-generic", true)
    }
    function isImage(name) { return /\.(png|jpe?g|gif|webp|bmp|svg)$/i.test(name) }

    MouseArea {
        anchors.fill: parent
        acceptedButtons: Qt.LeftButton | Qt.RightButton
        onPressed: ev => {
            desk.selected = -1
            Shell.closePopup()
            if (ev.button === Qt.RightButton) {
                Shell.contextMenu(desk.modelData, ev.x, ev.y, [
                    { text: "New Folder", action: () => Quickshell.execDetached(["sh", "-c", "d=\"$HOME/Desktop/untitled folder\"; n=\"$d\"; i=2; while [ -e \"$n\" ]; do n=\"$d $i\"; i=$((i+1)); done; mkdir -p \"$n\""]) },
                    { sep: true },
                    { text: "Get Info", enabled: false },
                    { text: "Change Wallpaper…", action: () => Shell.openSettings("wallpaper") },
                    { text: "Edit Widgets…", enabled: false },
                    { sep: true },
                    { text: "Use Stacks", enabled: false },
                    { text: "Sort By", submenu: [{ text: "Name", checked: true }, { text: "Kind", enabled: false }, { text: "Date Modified", enabled: false }] },
                    { text: "Clean Up", enabled: false },
                    { text: "Show View Options", enabled: false },
                    { sep: true },
                    { text: "Open in Terminal", action: () => Apps.openTerminal() }
                ])
            }
        }
    }

    Grid {
        visible: Settings.s.desktopIcons
        flow: Grid.TopToBottom
        layoutDirection: Qt.RightToLeft
        anchors.right: parent.right
        anchors.rightMargin: 14
        y: Theme.barHeight + 12
        height: desk.height - Theme.barHeight - 110
        rows: Math.max(1, Math.floor(height / 104))
        columnSpacing: 6
        rowSpacing: 4

        Repeater {
            model: files
            Item {
                id: ic
                required property int index
                required property string fileName
                required property string filePath
                required property bool fileIsDir
                width: 92; height: 100
                readonly property bool sel: desk.selected === index
                Rectangle {
                    anchors.horizontalCenter: parent.horizontalCenter
                    y: 2; width: 68; height: 68; radius: 6
                    color: Qt.rgba(0, 0, 0, 0.22)
                    border.width: 1; border.color: Qt.rgba(1, 1, 1, 0.35)
                    visible: ic.sel
                }
                Image {
                    anchors.horizontalCenter: parent.horizontalCenter
                    y: 6; width: 60; height: 60
                    fillMode: Image.PreserveAspectFit
                    asynchronous: true
                    sourceSize: Qt.size(128, 128)
                    source: desk.isImage(ic.fileName) ? "file://" + ic.filePath : desk.iconFor(ic.fileName, ic.fileIsDir)
                }
                Rectangle {
                    anchors.horizontalCenter: parent.horizontalCenter
                    y: 72
                    width: Math.min(parent.width, label.implicitWidth + 8); height: label.height + 2
                    radius: 4
                    color: ic.sel ? Theme.accent : "transparent"
                    Text {
                        id: label
                        anchors.centerIn: parent
                        width: Math.min(88, implicitWidth)
                        text: ic.fileName
                        horizontalAlignment: Text.AlignHCenter
                        wrapMode: Text.WrapAnywhere
                        maximumLineCount: 2
                        elide: Text.ElideMiddle
                        font.family: Theme.font; font.pixelSize: 12; font.weight: Font.Medium
                        color: "white"
                        layer.enabled: !ic.sel
                        layer.effect: MultiEffect { shadowEnabled: true; shadowBlur: 0.3; shadowColor: Qt.rgba(0, 0, 0, 0.8); shadowVerticalOffset: 1 }
                    }
                }
                MouseArea {
                    anchors.fill: parent
                    acceptedButtons: Qt.LeftButton | Qt.RightButton
                    onPressed: ev => {
                        desk.selected = ic.index
                        Shell.closePopup()
                        if (ev.button === Qt.RightButton) {
                            const p = mapToItem(null, ev.x, ev.y)
                            Shell.contextMenu(desk.modelData, p.x, p.y, [
                                { text: "Open", action: () => Quickshell.execDetached(["xdg-open", ic.filePath]) },
                                { sep: true },
                                { text: "Move to Bin", action: () => { Quickshell.execDetached(["gio", "trash", ic.filePath]); Shell.sound("trash") } },
                                { sep: true },
                                { text: "Get Info", enabled: false },
                                { text: "Rename", enabled: false },
                                { text: "Copy", action: () => Quickshell.execDetached(["sh", "-c", "printf 'file://%s' \"$1\" | wl-copy -t text/uri-list", "sh", ic.filePath]) },
                                { sep: true },
                                { text: "Show in Finder", action: () => Apps.openFinder(Settings.home + "/Desktop") }
                            ])
                        }
                    }
                    onDoubleClicked: Quickshell.execDetached(["xdg-open", ic.filePath])
                }
            }
        }
    }
}
