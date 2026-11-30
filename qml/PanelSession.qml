import QtQuick
import Quickshell

// One Claude session of the panel (one tab): its live data (a ClaudeStore reading its own run folder) and its terminal.
// launch.sh gets that folder through CLAUDE_PANEL_RUN, so its hooks and status line write there and nowhere else.
Item {
    id: session

    required property int index
    required property string key
    required property string cwd            // "" = $CLAUDE_PANEL_CWD, else home
    required property string resumeId       // "" = a new conversation
    property bool isActive: false
    property bool autoStart: false
    property real bottomInset: 10

    readonly property alias store: sessionStore
    readonly property alias terminal: term
    signal shortcut(string name)
    signal activated()
    // Claude finished here and nobody has looked yet (cleared by visiting the tab, a toggle, or a new prompt)
    property bool justDone: false
    readonly property string phase: sessionStore.needsAttention ? "attention"
        : sessionStore.agentRunning ? "working" : (justDone ? "done" : "idle")
    readonly property string folderLabel: {
        const c = sessionStore.cwd.replace(/\/+$/, "");
        return c === "" ? "/" : c === sessionStore.home ? "~" : sessionStore.baseName(c);
    }
    // the conversation's title (from the recent sessions list, once Claude has named it), else the folder
    readonly property string title: {
        const id = sessionStore.sessionId;
        for (const s of sessionStore.recentSessions) if (id !== "" && s.id === id) return s.title;
        return "";
    }
    readonly property string label: title !== "" ? title : folderLabel

    visible: isActive
    onIsActiveChanged: if (isActive) { justDone = false; sessionStore.refreshLists(); }

    ClaudeStore {
        id: sessionStore
        sessionKey: session.key
        cwd: session.cwd !== "" ? session.cwd : (Quickshell.env("CLAUDE_PANEL_CWD") || Quickshell.env("HOME") || "/")
        launchArgs: session.resumeId !== "" ? ["--resume", session.resumeId] : []
    }

    Connections {
        target: sessionStore
        function onAgentRunningChanged() {
            if (sessionStore.agentRunning) session.justDone = false;
            // later: on SessionEnd agentRunning drops before sessionLive does, and that is no "done"
            else Qt.callLater(() => session.justDone = sessionStore.sessionLive && !sessionStore.needsAttention);
        }
    }

    ClaudeTerminal {
        id: term
        anchors.fill: parent
        anchors.leftMargin: 14
        anchors.rightMargin: 8
        anchors.topMargin: 10
        anchors.bottomMargin: session.bottomInset
        program: "env"
        args: ["CLAUDE_PANEL_RUN=" + sessionStore.runDir, "bash", sessionStore.launchScript].concat(sessionStore.launchArgs)
        workDir: sessionStore.cwd
        colorScheme: "ClaudePanel"
        autoStart: session.autoStart
        onShortcut: function(name) { session.shortcut(name) }
        onFocused: session.activated()
    }
}
