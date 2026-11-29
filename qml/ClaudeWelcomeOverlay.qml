import QtQuick
import Quickshell
import Quickshell.Wayland
import Quickshell.Io

// The Claude Panel on screen: an overlay below the Waybar that only takes the pointer over the card
// and the keyboard only while the open Studio shows, so the rest of the desktop keeps working.
PanelWindow {
    id: win
    property var targetScreen: null
    // where the streak starts and folds back to: right under the ✻ Waybar module
    // shortcut: fixed x of that module in the current bar layout, move it if the left modules change
    property real startX: 87
    property real startY: 2
    property real startHoleR: 10
    readonly property alias experience: experience
    signal finished()
    // set by the shell controller so toggle keybinds can fold and unfold it
    property var controller: null
    property var updater: null
    Component.onCompleted: {
        if (controller) controller.overlay = win;
        Quickshell.execDetached(["mkdir", "-p", experience.store.runDir]);
    }

    screen: targetScreen || Quickshell.screens[0]
    WlrLayershell.namespace: "claude-panel"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: experience.wantsKeyboard ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.None
    exclusionMode: ExclusionMode.Normal     // stays below the Waybar instead of covering it
    anchors { left: true; right: true; top: true; bottom: true }
    color: "transparent"

    mask: Region {
        x: experience.capturePointer ? experience.maskX : -1
        y: experience.capturePointer ? experience.maskY : -1
        width: experience.capturePointer ? experience.maskW : 0
        height: experience.capturePointer ? experience.maskH : 0
    }

    PanelSfx { id: sfx }

    // Where the panel is on the desktop (the card, or the folded dome), exposed for compositor keybind scripts.
    readonly property string rectPath: experience.store.runDir + "/panel-rect"
    readonly property string rectText: experience.capturePointer && experience.exitP < 0.5
        ? [Math.round((win.screen ? win.screen.x : 0) + experience.maskX), Math.round((win.screen ? win.screen.y : 0) + experience.maskY),
           Math.round(experience.maskW), Math.round(experience.maskH)].join(" ") + "\n"
        : ""
    onRectTextChanged: rectTimer.restart()
    Timer { id: rectTimer; interval: 40; onTriggered: rectFile.setText(win.rectText) }
    FileView { id: rectFile; path: win.rectPath; printErrors: false; blockLoading: true; preload: false }
    Component.onDestruction: Quickshell.execDetached(["rm", "-f", win.rectPath])

    ClaudeExperience {
        id: experience
        anchors.fill: parent
        frameInset: 10
        startX: win.startX
        startY: win.startY
        startHoleR: win.startHoleR
        shaderUrl: sfx.shaderUrl
        showCloseButton: true
        updater: win.updater
        onSfxRequested: function(file, vol) { sfx.play(file, vol) }
        onFinished: win.finished()
    }
}
