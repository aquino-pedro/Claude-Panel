import QtQuick
import Quickshell
import Quickshell.Io

// Standalone Claude Panel entry point (Wayland wlr-layer-shell).
// Run via `bin/claude-panel` or directly with `quickshell -p qml/shell.qml`.
ShellRoot {
    id: root
    // a live reload restarts the Claude session in the panel: code changes apply on `claude-panel restart` only
    settings.watchFiles: false

    property bool shown: false
    property var targetScreen: null
    property var overlay: null

    function screenByName(name) {
        if (!name) return null;
        for (let i = 0; i < Quickshell.screens.length; i++) {
            if (Quickshell.screens[i].name === name) return Quickshell.screens[i];
        }
        return null;
    }

    function pickScreen(screenName) {
        return screenByName(screenName)
            || screenByName(Quickshell.env("CLAUDE_PANEL_SCREEN") || "")
            || Quickshell.screens[0]
            || null;
    }

    // the panel follows the active monitor (the CLI passes its name; an unknown or empty name keeps it where it is)
    function isOtherScreen(screenName) {
        const s = screenByName(screenName);
        return s !== null && s !== targetScreen;
    }
    function moveTo(screenName) {
        if (isOtherScreen(screenName)) targetScreen = screenByName(screenName);
    }

    function openPanel(screenName) {
        if (shown) {
            if (!overlay) return;
            overlay.experience.justDone = false;
            moveTo(screenName);
            if (overlay.experience.folded) overlay.experience.startUnfold();
            return;
        }
        targetScreen = pickScreen(screenName);
        shown = true;
    }

    function togglePanel(screenName) {
        if (!shown) {
            openPanel(screenName);
            return;
        }
        if (!overlay) return;
        const exp = overlay.experience;
        exp.justDone = false;
        if (exp.folded) { moveTo(screenName); exp.startUnfold(); }
        else if (isOtherScreen(screenName)) moveTo(screenName);     // open on another monitor: bring it here
        else if (exp.loggedIn) exp.toggleFold();
    }

    function closePanel() {
        if (shown && overlay) overlay.experience.close();
    }

    function closed() {
        shown = false;
        overlay = null;
    }

    Connections {
        target: Quickshell
        function onReloadCompleted() { Quickshell.inhibitReloadPopup(); }
        function onReloadFailed(errorString) { Quickshell.inhibitReloadPopup(); }
    }

    ClaudeUpdater { id: updater }

    IpcHandler {
        target: "claude"
        function toggle(screenName: string): void { root.togglePanel(screenName); }
        function open(screenName: string): void { root.openPanel(screenName); }
        function close(): void { root.closePanel(); }
        function checkUpdate(): void { updater.check(true); }
        function quit(): void {
            if (root.shown && root.overlay) {
                root.overlay.experience.store.stopSession();
                root.overlay.experience.clearBar();
            }
            Qt.quit();
        }
    }

    Loader {
        active: root.shown
        sourceComponent: ClaudeWelcomeOverlay {
            controller: root
            updater: updater
            targetScreen: root.targetScreen
            onFinished: root.closed()
        }
    }

    Component.onCompleted: {
        Qt.application.organization = "claude-panel";
        Qt.application.name = "claude-panel";
        if (Quickshell.env("CLAUDE_PANEL_AUTO_OPEN") !== "0") {
            Qt.callLater(() => root.openPanel(""));
        }
    }
}
