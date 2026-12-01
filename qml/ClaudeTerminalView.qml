import QtQuick
import QMLTermWidget 2.0

// The real terminal (qmltermwidget) running the panel's Claude Code session through launch.sh.
// Loaded by ClaudeTerminal.qml so a machine without qmltermwidget still opens the panel.
Item {
    id: root

    property string program: "bash"
    property var args: []
    property string workDir: ""
    property string colorScheme: ""
    property string fontFamily: "JetBrainsMono Nerd Font"
    property real fontPointSize: 10
    property bool started: false

    signal finished()
    // panel keys taken before Claude sees them: Ctrl+B "sidebar" (left sidebar), Ctrl+\ "split" (split view),
    // Ctrl+PgUp / Ctrl+PgDown "prevTab" / "nextTab" (the active group's tabs), Ctrl+W "closeTab", Ctrl+T "newTab"
    signal shortcut(string name)
    signal focused()                    // clicked into: in a split view this terminal becomes the active one

    function start() {
        if (started) return;
        started = true;
        session.startShellProgram();
    }
    function sendText(text) { if (started) session.sendText(text); }
    function focusTerminal() { term.forceActiveFocus(); }
    function copySelection() { term.copyClipboard(); }
    function paste() { term.pasteClipboard(); }
    function historyText() { return session.history; }
    // a real key press (arrows, Escape, Tab…), which typed text cannot carry
    function pressKey(key, modifiers) {
        term.simulateKeyPress(key, modifiers || 0, true, 0, "");
        term.simulateKeyPress(key, modifiers || 0, false, 0, "");
    }
    readonly property int shellPid: started ? session.getShellPID() : 0

    // background and text follow the theme the session started in (Claude draws its screen for that theme)
    property bool lightTheme: false
    onLightThemeChanged: tint()
    function tint() {
        const t = Theme.terminal(lightTheme);
        term.setBackgroundColor(t.bg);
        term.setForegroundColor(t.fg);
    }
    Component.onCompleted: Qt.callLater(tint)
    Connections {
        target: Theme
        function onVersionChanged() { root.tint(); }
    }

    QMLTermWidget {
        id: term
        anchors.fill: parent
        anchors.rightMargin: 10
        font.family: root.fontFamily
        font.pointSize: root.fontPointSize
        // a scheme from $COLORSCHEMES_DIR when given (ClaudePanel), else a bundled dark one tinted to the panel below
        colorScheme: root.colorScheme !== "" && availableColorSchemes.indexOf(root.colorScheme) >= 0
            ? root.colorScheme : "DarkPastels"
        onColorSchemeChanged: Qt.callLater(root.tint)
        enableBold: true
        blinkingCursor: true
        session: QMLTermSession {
            id: session
            initialWorkingDirectory: root.workDir
            shellProgram: root.program
            shellProgramArgs: root.args
            onFinished: { root.started = false; root.finished(); }
        }

        onActiveFocusChanged: if (activeFocus) root.focused()

        // Ctrl+Shift+C / Ctrl+Shift+V copy and paste, as in other Linux terminals
        Keys.onPressed: function(event) {
            const panelKeys = { [Qt.Key_B]: "sidebar", [Qt.Key_Backslash]: "split",
                                [Qt.Key_PageUp]: "prevTab", [Qt.Key_PageDown]: "nextTab",
                                [Qt.Key_W]: "closeTab", [Qt.Key_T]: "newTab" };
            // Shift+Enter: a new line in the prompt instead of sending it. The terminal would send a plain Enter,
            // so send the line-feed byte Claude reads as a line break (what Ctrl+J sends)
            if (event.modifiers === Qt.ShiftModifier && (event.key === Qt.Key_Return || event.key === Qt.Key_Enter)) {
                root.sendText("\n");
                event.accepted = true;
                return;
            }
            // Ctrl+Backspace: delete the previous word. The terminal would send a plain backspace, so send the
            // ^W byte Claude (like a shell) reads as "delete word" (the Ctrl+W key itself closes the tab here)
            if (event.modifiers === Qt.ControlModifier && event.key === Qt.Key_Backspace) {
                root.sendText("\x17");
                event.accepted = true;
                return;
            }
            if (event.modifiers === Qt.ControlModifier && panelKeys[event.key] !== undefined) {
                root.shortcut(panelKeys[event.key]);
                event.accepted = true;
                return;
            }
            if ((event.modifiers & Qt.ControlModifier) && (event.modifiers & Qt.ShiftModifier)) {
                if (event.key === Qt.Key_C) { term.copyClipboard(); event.accepted = true; }
                else if (event.key === Qt.Key_V) { term.pasteClipboard(); event.accepted = true; }
            }
        }
    }

    QMLTermScrollbar {
        terminal: term
        anchors.right: parent.right
        width: 8
        Rectangle {
            anchors.fill: parent
            anchors.margins: 1
            radius: width / 2
            color: Theme.c("#E2774A")
            opacity: 0.45
        }
    }
}
