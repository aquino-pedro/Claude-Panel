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
    // the theme this session starts in, kept for its whole life: Claude cannot change theme while running
    property string startTheme: Theme.light ? "light" : "dark"
    Component.onCompleted: startTheme = startTheme      // freeze it (drop the binding)

    // The panel's theme changed: reopen this tab in it, resuming the same conversation (Claude reads its theme only
    // when it starts). An idle tab right away; one that is working or waiting for an answer as soon as it is done.
    // Only a draft typed and not sent is lost; the conversation comes back whole.
    readonly property string wantTheme: Theme.light ? "light" : "dark"
    property bool reopening: false
    property string pendingGroup: ""            // a session group to put this conversation in (see below)
    onWantThemeChanged: Qt.callLater(reopenInTheme)
    function reopenInTheme() {
        if (wantTheme === startTheme || reopening || term.ended) return;
        if (!term.started) { startTheme = wantTheme; return; }      // not started yet: it just starts in the new one
        if (sessionStore.agentRunning || sessionStore.needsAttention) return;     // retried when it is done
        reopening = true;
        const id = sessionStore.sessionId;
        sessionStore.launchArgs = id !== "" ? ["--resume", id] : [];
        sessionStore.stopSession();
        startTheme = wantTheme;
        Qt.callLater(() => { term.restart(); session.reopening = false; });
    }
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
            Qt.callLater(session.reopenInTheme);
        }
        function onNeedsAttentionChanged() { Qt.callLater(session.reopenInTheme); }
        // opened from a session group's menu: the conversation goes into that group as soon as it has an id
        function onSessionIdChanged() {
            if (session.pendingGroup !== "" && sessionStore.sessionId !== "") {
                sessionStore.addToGroup(session.pendingGroup, sessionStore.sessionId);
                session.pendingGroup = "";
            }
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
        args: ["CLAUDE_PANEL_RUN=" + sessionStore.runDir, "CLAUDE_PANEL_THEME=" + session.startTheme, "bash",
               sessionStore.launchScript].concat(sessionStore.launchArgs)
        lightTheme: session.startTheme === "light"
        workDir: sessionStore.cwd
        colorScheme: "ClaudePanel"
        autoStart: session.autoStart
        onShortcut: function(name) { session.shortcut(name) }
        onFocused: session.activated()
    }
}
