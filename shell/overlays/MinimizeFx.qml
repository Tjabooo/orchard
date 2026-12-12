pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland
import qs.config
import qs.services

// Minimise / restore animation (Dock ▸ Minimise windows using: Genie or Scale).
// A still frame of the window is put exactly over it, the window is swapped away underneath,
// and the frame flies into the Dock (restore: the reverse, then the window comes back).
// Click-through and only mapped while an animation runs.
PanelWindow {
    id: win
    required property ShellScreen modelData
    screen: modelData
    readonly property var job: Shell.minFx && Shell.minFx.screen === modelData.name ? Shell.minFx : null
    visible: job !== null
    anchors { top: true; bottom: true; left: true; right: true }
    exclusionMode: ExclusionMode.Ignore
    color: "transparent"
    mask: Region {}
    WlrLayershell.namespace: "orchard-fx"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None

    property real p: 0                     // 0 = window where it is, 1 = in the Dock
    property bool started: false
    readonly property bool genie: Settings.s.dockMinimizeEffect !== "scale"

    onJobChanged: {
        started = false
        if (!job) return
        p = job.restore ? 1 : 0
        giveUp.restart()
    }
    function begin() {
        if (!job || started) return
        started = true
        giveUp.stop()
        if (!job.restore) job.swap()      // frame is on screen: take the real window away
        anim.from = p; anim.to = job.restore ? 0 : 1
        anim.restart()
    }
    function finish() {
        const j = job
        if (!j) return
        if (j.restore) { j.swap(); doneLater.restart() }   // window back first, then drop the frame
        else Shell.minFx = null
    }
    // no frame within 250 ms (capture unsupported, window gone): just do it without the show
    Timer { id: giveUp; interval: 450; onTriggered: { if (win.job) { win.job.swap(); Shell.minFx = null } } }
    Timer { id: doneLater; interval: 60; onTriggered: Shell.minFx = null }
    Timer { id: settle; interval: 50; onTriggered: win.begin() }   // let a frame reach the texture
    NumberAnimation {
        id: anim; target: win; property: "p"
        duration: win.genie ? 520 : 320
        easing.type: win.genie ? Easing.InOutSine : Easing.InOutQuad
        onFinished: win.finish()
    }

    readonly property var toplevel: job ? (Hyprland.toplevels.values.find(t => ("0x" + t.address) === job.address || t.address === job.address) ?? null) : null

    ScreencopyView {
        id: shot
        x: win.job ? win.job.x : 0
        y: win.job ? win.job.y : 0
        width: win.job ? win.job.w : 1
        height: win.job ? win.job.h : 1
        captureSource: win.toplevel ? win.toplevel.wayland : null
        live: true                          // one-shot captures fail on 0.57; stream, then freeze
        onHasContentChanged: if (hasContent) settle.restart()
    }
    ShaderEffectSource {                    // the frame as a texture; hides the plain copy
        id: frame
        sourceItem: shot
        hideSource: true
        live: !win.started                  // frozen from the moment the window is swapped away
        visible: false
    }

    // genie
    ShaderEffect {
        visible: win.started && win.genie
        x: shot.x; y: shot.y; width: shot.width; height: shot.height
        property variant source: frame
        property real progress: win.p
        property real tx: win.job ? win.job.tx - win.job.x : 0
        property real ty: win.job ? win.job.ty - win.job.y : 0
        property real tw: win.job ? win.job.tw : 48
        property real ww: width
        property real wh: height
        mesh: GridMesh { resolution: Qt.size(2, 48) }
        vertexShader: Qt.resolvedUrl("../shaders/genie.vert.qsb")
        fragmentShader: Qt.resolvedUrl("../shaders/genie.frag.qsb")
    }

    // scale
    ShaderEffectSource {
        visible: win.started && !win.genie
        sourceItem: frame
        readonly property real tw: win.job ? win.job.tw : 48
        readonly property real th: tw * shot.height / Math.max(1, shot.width)
        x: win.job ? shot.x + (win.job.tx - tw / 2 - shot.x) * win.p : 0
        y: win.job ? shot.y + (win.job.ty - th / 2 - shot.y) * win.p : 0
        width: shot.width + (tw - shot.width) * win.p
        height: shot.height + (th - shot.height) * win.p
        opacity: 1 - Math.max(0, win.p - 0.85) / 0.15
    }
}
