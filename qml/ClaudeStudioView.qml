pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import Quickshell

// Studio Minimal (VS Code Activity Bar Edition — Design 1/3):
// - Left Rail (25%): 44px VS Code Activity Bar (Files [3] | Commands | Sessions | Settings) + full-height pane
//     * Files: EDITED BY CLAUDE w/ paths + WORKSPACE FILES
//     * Commands: Filter + Starred top group (230ms hold-drag reorder) + Unstarred below (no duplicate pinned bar)
//     * Sessions: Recent conversations w/ Resume button (hides from Activity Bar if turned off in Settings)
//     * Settings: Selectable panel visibility toggles
// - Center (50%): ClawdMascot + v2.1.326 + ~ + VS Code Tabbed Terminal / File Diff Viewer
// - Right Rail (25%): Model & Effort slide-down accordion + Token & single-bar Context + spacious Task Checklist
Item {
    id: studio

    property real stageWidth: 1380
    property real stageHeight: 770
    property bool showCloseButton: false
    property bool cursorActive: true
    property bool agentRunning: false
    property string activeSection: "sessions" // "sessions" | "files" | "commands" | "settings"
    // collapsed sidebars give their room to the terminal (left keeps its icon column, like VS Code's Ctrl+B)
    property bool leftCollapsed: false
    property bool rightCollapsed: false

    component SideToggle: Rectangle {
        id: st
        property string glyph: ""
        signal clicked()
        implicitWidth: 28
        implicitHeight: 26
        radius: 8
        color: stMa.containsMouse ? "#28E2774A" : "#14FFFFFF"
        border.width: 1
        border.color: stMa.containsMouse ? "#68E2774A" : "#22FFFFFF"
        Text {
            anchors.centerIn: parent
            text: st.glyph
            font.pixelSize: 14
            font.weight: Font.Bold
            color: stMa.containsMouse ? "#FFAA7A" : "#C9BEB3"
        }
        MouseArea {
            id: stMa
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: st.clicked()
        }
    }
    // sessions hidden in Settings while showing: fall back to files
    Connections {
        target: studio.store
        function onShowSessionsChanged() { if (!studio.store.showSessions && studio.activeSection === "sessions") studio.activeSection = "files"; }
    }

    // the panes show the active session's ClaudeStore; fallbackStore only stands in before the first tab exists
    property var fallbackStore: null
    readonly property var store: centerEditor.activeSession ? centerEditor.activeSession.store : fallbackStore
    readonly property var sessionItems: centerEditor.sessionItems
    property var updater: null               // ClaudeUpdater (optional — standalone panel self-updater)
    property bool terminalAutoStart: false
    property string statusToast: ""
    property var openTabIds: []
    // tabs follow the store, so a file Claude edits again shows its newest diff
    readonly property var openTabs: store ? openTabIds.map(id => store.fileById(id)).filter(f => f !== null) : []
    property string activeTabId: "terminal"
    readonly property var terminal: centerEditor.terminal

    // ---------- sessions (tabs) ----------
    // a tab's key names its run folder: never reused, or a new tab would read an old session's events
    // (and drop its --resume, believing it already had a conversation)
    ListModel { id: sessionModel }
    property int sessionSeq: 0
    function newKey() { sessionSeq += 1; return "s" + Date.now().toString(36) + sessionSeq; }
    // the panel opens with no tab (the empty screen): a session starts only when asked for, from + or the list
    Component.onCompleted: {
        // tidy the run folders of earlier panel runs whose claude is gone
        if (fallbackStore) Quickshell.execDetached(["sh", "-c",
            'for d in "$1"/s*/; do [ -d "$d" ] || continue; '
            + 'p=$(cat "$d/claude.pid" 2>/dev/null); [ -n "$p" ] && kill -0 "$p" 2>/dev/null && continue; rm -rf -- "$d"; done',
            "_", fallbackStore.runDir]);
    }
    // the + menu: favorite folders, then home, then the folders of recent sessions (newest first)
    readonly property var folderOptions: {
        if (!store) return [];
        const out = [], seen = {};
        const add = (cwd, fav) => { if (cwd && !seen[cwd]) { seen[cwd] = true; out.push({ cwd: cwd, label: store.shortPath(cwd), fav: fav }); } };
        for (const f of store.favoriteFolders) add(f, true);
        add(store.home, false);
        for (const s of store.recentSessions) add(s.cwd, false);
        return out.slice(0, 20);
    }
    // the open tabs' conversations, so the Sessions pane can mark them
    readonly property var openSessionIds: sessionItems.map(s => s.store.sessionId).filter(id => id !== "")
    // ---------- editor groups (VS Code style): columns side by side, each with its own tabs ----------
    // groups: [{ tabs: [PanelSession…], active: PanelSession }], left to right; activeGroup has the keyboard.
    // Every change makes new arrays, so the bindings follow; terminals never move between model rows.
    property var groups: []
    property int activeGroup: 0
    function cloneGroups() { return groups.map(g => ({ tabs: g.tabs.slice(), active: g.active })); }
    function commit(gs, ag) {
        groups = gs;
        activeGroup = gs.length > 0 ? Math.max(0, Math.min(ag, gs.length - 1)) : 0;
        openTabIds = [];            // file tabs belong to the session that edited them
        activeTabId = "terminal";
        Qt.callLater(() => { if (studio.terminal) studio.terminal.focusTerminal(); });
    }
    // take a tab out of its group (a group left empty goes away): { g, gone }
    function takeOut(gs, item) {
        for (let g = 0; g < gs.length; g++) {
            const i = gs[g].tabs.indexOf(item);
            if (i < 0) continue;
            gs[g].tabs.splice(i, 1);
            if (gs[g].active === item) gs[g].active = gs[g].tabs[Math.min(i, gs[g].tabs.length - 1)] || null;
            if (gs[g].tabs.length === 0) { gs.splice(g, 1); return { g: g, gone: true }; }
            return { g: g, gone: false };
        }
        return { g: -1, gone: false };
    }
    function activate(item) {
        const g = centerEditor.groupOf(item);
        if (g < 0) return;
        const gs = cloneGroups();
        gs[g].active = item;
        commit(gs, g);
    }
    // a new session: into group g (default: the active one), or into a new group inserted at newGroupAt
    function newSession(cwd, resumeId, g, newGroupAt) {
        const key = newKey();
        sessionModel.append({ key: key, cwd: cwd || "", resumeId: resumeId || "" });
        place(key, g === undefined ? -1 : g, newGroupAt === undefined ? -1 : newGroupAt);
    }
    function place(key, g, newGroupAt) {
        const item = sessionItems.find(s => s.key === key);
        if (!item) { Qt.callLater(() => studio.place(key, g, newGroupAt)); return; }   // its delegate is not made yet
        const gs = cloneGroups();
        let t;
        if (newGroupAt >= 0) {
            t = Math.min(newGroupAt, gs.length);
            gs.splice(t, 0, { tabs: [item], active: item });
        } else {
            if (gs.length === 0) gs.push({ tabs: [], active: null });
            t = Math.min(g >= 0 ? g : activeGroup, gs.length - 1);
            gs[t].tabs.push(item);
            gs[t].active = item;
        }
        commit(gs, t);
    }
    // closing a tab ends its claude; the last one can go too (the empty screen takes its place)
    function closeSession(item) {
        if (!item) return;
        item.store.stopSession();
        const gs = cloneGroups(), r = takeOut(gs, item);
        commit(gs, r.gone && r.g < activeGroup ? activeGroup - 1 : activeGroup);
        sessionModel.remove(item.index);
    }
    function closeOtherSessions(keep) {
        for (const s of sessionItems.slice()) if (s !== keep) closeSession(s);
        activate(keep);
    }
    function closeAllSessions() { stopAll(); groups = []; activeGroup = 0; sessionModel.clear(); openTabIds = []; activeTabId = "terminal"; }
    function stopAll() { for (const s of sessionItems) s.store.stopSession(); }
    // Split right: the tab moves to a new group on the right of its own; the only tab of a group
    // (nothing would be left behind) opens a new session in its folder there instead
    function splitRight(item) {
        const g = centerEditor.groupOf(item);
        if (g < 0) return;
        if (groups[g].tabs.length > 1) {
            const gs = cloneGroups();
            takeOut(gs, item);
            gs.splice(g + 1, 0, { tabs: [item], active: item });
            commit(gs, g + 1);
        } else newSession(item.store.cwd, "", -1, g + 1);
    }
    // every tab back in one group, in column order
    function joinGroups() {
        if (groups.length < 2) return;
        const all = [];
        for (const g of groups) for (const t of g.tabs) all.push(t);
        commit([{ tabs: all, active: centerEditor.activeSession || all[0] }], 0);
    }
    // a dragged tab dropped in group tg, gap slot (0..count of that group's tabs)
    function moveTab(item, tg, slot) {
        const from = centerEditor.groupOf(item);
        if (from < 0) return;
        const gs = cloneGroups();
        if (from === tg) {
            const i = gs[tg].tabs.indexOf(item), to = slot > i ? slot - 1 : slot;
            gs[tg].tabs.splice(i, 1);
            gs[tg].tabs.splice(to, 0, item);
            gs[tg].active = item;
            commit(gs, tg);
            return;
        }
        const r = takeOut(gs, item);
        let t = r.gone && r.g < tg ? tg - 1 : tg;
        if (gs.length === 0) gs.push({ tabs: [], active: null });
        t = Math.min(t, gs.length - 1);
        gs[t].tabs.splice(Math.min(slot, gs[t].tabs.length), 0, item);
        gs[t].active = item;
        commit(gs, t);
    }
    // the user looked at the panel: the active tab's "done" is seen
    function markSeen() { if (centerEditor.activeSession) centerEditor.activeSession.justDone = false; }

    signal foldRequested()
    signal closeRequested()
    signal toggleRunningRequested()

    function openFileTab(fileObj) {
        if (!fileObj) return;
        if (openTabIds.indexOf(fileObj.id) < 0) openTabIds = openTabIds.concat([fileObj.id]);
        activeTabId = fileObj.id;
    }

    function closeFileTab(tabId) {
        const list = openTabIds.filter(id => id !== tabId);
        openTabIds = list;
        if (activeTabId === tabId) activeTabId = list.length > 0 ? list[list.length - 1] : "terminal";
    }

    // Everything the panel does goes through the terminal, typed just as the user would type it.
    // Commands that need an argument are only typed; the rest run at once.
    readonly property var argCommands: ["/rename", "/export", "/memory", "/add-dir"]
    function typeIntoTerminal(text, run) {
        activeTabId = "terminal";
        if (!terminal) return;
        terminal.sendText(text + (run ? "\r" : ""));
        terminal.focusTerminal();
    }
    function runCommand(cmdName) {
        const builtin = store.builtinCommands.some(c => c.cmd === cmdName);
        typeIntoTerminal(builtin && argCommands.indexOf(cmdName) < 0 ? cmdName : cmdName + " ", builtin && argCommands.indexOf(cmdName) < 0);
    }
    // Claude Code resumes a session only in the folder it ran in: a new tab there with --resume
    // (a conversation already open in a tab just brings that tab forward)
    function resumeSession(sessionObj) {
        if (!sessionObj) return;
        const open = sessionItems.find(s => s.store.sessionId === sessionObj.id);
        if (open) activate(open);
        else newSession(sessionObj.cwd, sessionObj.id);
    }

    RowLayout {
        anchors.fill: parent
        anchors.margins: 16
        spacing: 14

        // LEFT RAIL (25%, or just its 44px icon column when collapsed): toggle on top, then the rail
        ColumnLayout {
            Layout.preferredWidth: studio.leftCollapsed ? 44 : Math.round(studio.stageWidth * 0.25)
            Layout.maximumWidth: Layout.preferredWidth
            Layout.fillHeight: true
            spacing: 6

        SideToggle {
            glyph: studio.leftCollapsed ? "»" : "«"
            onClicked: studio.leftCollapsed = !studio.leftCollapsed
        }

        Rectangle {
            Layout.fillWidth: true
            Layout.fillHeight: true
            radius: 16
            color: "#151210"
            border.color: "#24FFFFFF"
            border.width: 1
            clip: true

            RowLayout {
                anchors.fill: parent
                spacing: 0

                // Far-left 44px VS Code Activity Bar
                Rectangle {
                    Layout.preferredWidth: 44
                    Layout.fillHeight: true
                    color: "#100D0B"

                    Rectangle {
                        anchors.top: parent.top
                        anchors.bottom: parent.bottom
                        anchors.right: parent.right
                        width: 1
                        color: "#1DFFFFFF"
                    }

                    ColumnLayout {
                        anchors.fill: parent
                        anchors.topMargin: 12
                        anchors.bottomMargin: 12
                        spacing: 6

                        Repeater {
                            model: [
                                { id: "sessions", glyph: "↺", show: studio.store.showSessions },
                                { id: "files", glyph: "󰉋", show: studio.store.showEditedFiles || studio.store.showWorkspaceFiles },
                                { id: "commands", glyph: "❯_", show: true },
                                { id: "settings", glyph: "⚙", show: true }
                            ]
                            delegate: Item {
                                id: actBtn
                                required property var modelData
                                readonly property bool active: studio.activeSection === modelData.id
                                visible: modelData.show
                                Layout.fillWidth: true
                                Layout.preferredHeight: 44

                                Rectangle {
                                    visible: actBtn.active
                                    anchors.left: parent.left
                                    anchors.verticalCenter: parent.verticalCenter
                                    width: 3
                                    height: 24
                                    radius: 1.5
                                    color: "#E2774A"
                                }

                                Rectangle {
                                    anchors.centerIn: parent
                                    width: 32
                                    height: 32
                                    radius: 9
                                    color: actBtn.active ? "#26E2774A" : (actMa.containsMouse ? "#15FFFFFF" : "transparent")
                                    Text {
                                        anchors.centerIn: parent
                                        text: actBtn.modelData.glyph
                                        font.family: "JetBrainsMono Nerd Font"
                                        font.pixelSize: 15
                                        color: actBtn.active ? "#FFA778" : (actMa.containsMouse ? "#EFE6DC" : "#8D8278")
                                    }
                                }

                                // Orange badge showing count of files edited by Claude
                                Rectangle {
                                    visible: actBtn.modelData.id === "files" && studio.store.showEditedFiles
                                    anchors.right: parent.right
                                    anchors.bottom: parent.bottom
                                    anchors.rightMargin: 4
                                    anchors.bottomMargin: 4
                                    width: 14
                                    height: 14
                                    radius: 7
                                    color: "#E2774A"
                                    Text {
                                        anchors.centerIn: parent
                                        text: studio.store.editedFiles.length
                                        font.family: "JetBrainsMono Nerd Font"
                                        font.pixelSize: 9
                                        font.weight: Font.Bold
                                        color: "#150D09"
                                    }
                                }

                                // Orange dot on Settings when a panel update is available or waiting for restart
                                Rectangle {
                                    visible: actBtn.modelData.id === "settings"
                                        && studio.updater !== null
                                        && (studio.updater.updateAvailable || studio.updater.restartNeeded)
                                    anchors.right: parent.right
                                    anchors.top: parent.top
                                    anchors.rightMargin: 6
                                    anchors.topMargin: 6
                                    width: 7
                                    height: 7
                                    radius: 3.5
                                    color: studio.updater && studio.updater.restartNeeded ? "#7DD18A" : "#E2774A"
                                    border.width: 1
                                    border.color: "#100D0B"
                                }

                                MouseArea {
                                    id: actMa
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    // as in VS Code: the open section's icon folds the sidebar, any icon unfolds it
                                    onClicked: {
                                        if (!studio.leftCollapsed && studio.activeSection === actBtn.modelData.id) studio.leftCollapsed = true;
                                        else { studio.activeSection = actBtn.modelData.id; studio.leftCollapsed = false; }
                                    }
                                }
                            }
                        }

                        Item { Layout.fillHeight: true }
                    }
                }

                // Active Sidebar Body (full height next to Activity Bar)
                ColumnLayout {
                    visible: !studio.leftCollapsed
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    Layout.margins: 12
                    spacing: 10

                    RowLayout {
                        Layout.fillWidth: true
                        Row {
                            spacing: 8
                            ClaudeLogo {
                                size: 16
                                color: "#E2774A"
                                glowOpacity: 0.35
                                anchors.verticalCenter: parent.verticalCenter
                            }
                            Text {
                                text: "Claude Code"
                                font.family: "Google Sans"
                                font.pixelSize: 14
                                font.weight: Font.Bold
                                color: "#F8F2EA"
                                anchors.verticalCenter: parent.verticalCenter
                            }
                        }
                        Item { Layout.fillWidth: true }
                        Text {
                            text: studio.activeSection.toUpperCase()
                            font.family: "JetBrainsMono Nerd Font"
                            font.pixelSize: 9
                            font.letterSpacing: 0.6
                            color: "#8E8379"
                        }
                    }

                    Rectangle {
                        Layout.fillWidth: true
                        Layout.preferredHeight: 1
                        color: "#1BFFFFFF"
                    }

                    Item {
                        Layout.fillWidth: true
                        Layout.fillHeight: true

                        StudioFilesPane {
                            anchors.fill: parent
                            visible: studio.activeSection === "files"
                            store: studio.store
                            activeFileId: studio.activeTabId
                            onFileActivated: function(f) { studio.openFileTab(f) }
                        }

                        StudioCommandsPane {
                            anchors.fill: parent
                            visible: studio.activeSection === "commands"
                            store: studio.store
                            onCommandTriggered: function(c) { studio.runCommand(c) }
                        }

                        StudioSessionsPane {
                            anchors.fill: parent
                            visible: studio.activeSection === "sessions"
                            store: studio.store
                            activeSessionId: studio.store.sessionId
                            openSessionIds: studio.openSessionIds
                            onSessionResumed: function(s) { studio.resumeSession(s) }
                        }

                        StudioFunctionsPane {
                            anchors.fill: parent
                            visible: studio.activeSection === "settings"
                            store: studio.store
                            updater: studio.updater
                        }
                    }
                }
            }
        }

        }

        // CENTER (50%): Clean Clawd + v2.1.326 + ~ + VS Code Tabbed Terminal / File Diff Viewer
        StudioCenterEditor {
            id: centerEditor
            Layout.fillWidth: true
            Layout.fillHeight: true
            agentRunning: studio.agentRunning
            cursorActive: studio.cursorActive
            statusToast: studio.statusToast
            cliVersion: studio.store.cliVersion
            currentDir: studio.store.shortPath(studio.store.cwd)
            sessionModel: sessionModel
            folderOptions: studio.folderOptions
            groups: studio.groups
            activeGroup: studio.activeGroup
            onSessionActivated: function(item) { studio.activate(item) }
            onCloseSessionRequested: function(item) { studio.closeSession(item) }
            onCloseOtherSessions: function(item) { studio.closeOtherSessions(item) }
            onCloseAllSessions: studio.closeAllSessions()
            onNewSessionRequested: function(cwd, g) { studio.newSession(cwd, "", g) }
            onManageFavoritesRequested: { studio.activeSection = "settings"; studio.leftCollapsed = false; }
            onShortcutRequested: function(name) {
                if (name === "sidebar") studio.leftCollapsed = !studio.leftCollapsed;
                else if (name === "split" && centerEditor.activeSession) studio.splitRight(centerEditor.activeSession);
            }
            onSplitRequested: function(item) { studio.splitRight(item) }
            onJoinGroupsRequested: studio.joinGroups()
            onMoveTabRequested: function(item, g, slot) { studio.moveTab(item, g, slot) }
            terminalAutoStart: studio.terminalAutoStart
            needsAttention: studio.store.needsAttention
            attentionText: studio.store.attentionText
            openTabs: studio.openTabs
            activeTabId: studio.activeTabId
            onSelectTab: function(id) { studio.activeTabId = id }
            onCloseTab: function(id) { studio.closeFileTab(id) }
            onFoldRequested: studio.foldRequested()
        }

        // RIGHT RAIL (25%, or a thin strip when collapsed): toggle on top, then
        // Model/Effort slide-down + Usage & single-bar Context + spacious Task Checklist
        ColumnLayout {
            Layout.preferredWidth: studio.rightCollapsed ? 28 : Math.round(studio.stageWidth * 0.25)
            Layout.maximumWidth: Layout.preferredWidth
            Layout.fillHeight: true
            spacing: 6

        SideToggle {
            Layout.alignment: Qt.AlignRight
            glyph: studio.rightCollapsed ? "«" : "»"
            onClicked: studio.rightCollapsed = !studio.rightCollapsed
        }

        Item { visible: studio.rightCollapsed; Layout.fillHeight: true }

        StudioRightRail {
            visible: !studio.rightCollapsed
            Layout.fillWidth: true
            Layout.fillHeight: true
            agentRunning: studio.agentRunning
            modelOptions: studio.store.modelOptions
            effortOptions: studio.store.effortOptions
            modelIndex: studio.store.modelIndex
            effortIndex: studio.store.effortIndex
            modelLabel: studio.store.modelName
            effortLabel: studio.store.effortLevel
            sessionLimitKnown: studio.store.limitSession !== null
            weekLimitKnown: studio.store.limitWeek !== null
            sessionUsedPct: studio.store.limitSession ? studio.store.limitSession.pct : 0
            sessionResetText: studio.store.limitSession ? studio.store.limitSession.resetText : ""
            weekUsedPct: studio.store.limitWeek ? studio.store.limitWeek.pct : 0
            weekResetText: studio.store.limitWeek ? studio.store.limitWeek.resetText : ""
            contextUsedPct: studio.store.contextUsedPct
            contextBufferPct: 0
            contextSummaryText: studio.store.contextSummaryText
            contextFreeText: studio.store.contextFreeText
            checklist: studio.store.checklist
            onModelPicked: function(idx) { studio.typeIntoTerminal("/model " + studio.store.modelOptions[idx].slug, true) }
            onEffortPicked: function(idx) { studio.typeIntoTerminal("/effort " + studio.store.effortOptions[idx].slug, true) }
        }
        }
    }
}
