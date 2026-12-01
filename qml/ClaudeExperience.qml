import QtQuick
import Quickshell

// Shared Claude Welcome + Login (Auth Gate) + Studio Type C experience:
// - Open: orange-gold energy streak from bottom-left -> layered bottom-left -> top-right liquid wave ->
//   After Effects-inspired Welcome Hero -> Login Auth Gate (`!loggedIn`) or Studio Type C (`loggedIn`).
// - Fold (signed-in Studio only): reverse liquid wave peels the card back and hides it; Claude keeps working.
//   The state (idle / working / attention, open / hidden) goes to a Waybar module instead of a corner dome.
Item {
    id: stage

    property real frameInset: 10
    property real startX: frameInset + 29
    property real startY: height - frameInset - 109
    property real startHoleR: 25
    property string shaderUrl: ""
    property bool showCloseButton: true
    property bool autoStart: true
    // for photographs of a window that is not on screen (it gets no frames, so nothing animates): open still
    property bool still: false
    // the live sessions (one per tab) live in the Studio; sign-in and what the Studio shows come from the active one.
    // baseStore stands in until the first tab exists and gives the panel's base run folder (waybar.json, panel-rect).
    ClaudeStore { id: baseStore }     // with no tab open it still lists sessions, checks sign-in and shows usage
    readonly property var claudeStore: studioView.store
    readonly property var store: claudeStore
    readonly property string runDir: baseStore.runDir
    readonly property var sessions: studioView.sessionItems
    property var updater: null
    property bool loggedIn: baseStore.loggedIn
    property bool agentRunning: claudeStore.agentRunning
    property string greetingMode: "auto"
    // the terminal takes the keyboard only while the open Studio is on screen
    readonly property bool wantsKeyboard: boxP > 0.99 && inStudio && !folded && exitP < 0.5

    function stopAllSessions() { studioView.stopAll(); }
    function markSeen() { studioView.markSeen(); }
    // the power button: like `claude-panel stop` (every session ends, the bar shows "off", the daemon exits)
    function quitPanel() {
        stopAllSessions();
        clearBar();
        Qt.quit();
    }
    readonly property var terminal: studioView.terminal
    onWantsKeyboardChanged: if (wantsKeyboard && studioView.terminal) Qt.callLater(() => studioView.terminal.focusTerminal())

    signal finished()
    signal loginLinkOpened(string url)
    signal sfxRequested(string file, real volume)

    // the same share of the screen it takes on the 1366x768 laptop, so a bigger monitor gets a bigger panel
    readonly property real cardW: Math.round(width * 0.955)
    readonly property real cardH: Math.round(height * 0.93)
    readonly property real cardX: Math.round((width - cardW) * 0.5)
    readonly property real cardY: Math.round((height - cardH) * 0.5)
    readonly property real cardCenterX: cardX + cardW * 0.5
    readonly property real cardCenterY: cardY + cardH * 0.5

    // Exposed for PanelWindow pointer mask (folded: nothing on screen, every click goes to the desktop)
    readonly property bool capturePointer: boxP > 0.01
    readonly property real maskX: shellBox.x
    readonly property real maskY: shellBox.y
    readonly property real maskW: shellBox.width
    readonly property real maskH: shellBox.height

    property real bulletP: 0
    property real burstP: 0
    property real boxP: 0
    property real ambient: 0
    property bool inStudio: false
    property real studioP: inStudio ? 1 : 0
    Behavior on studioP { enabled: !stage.still; NumberAnimation { duration: 560; easing.type: Easing.InOutCubic } }

    // Fold choreography state
    property bool folded: false
    property real studioFoldOut: 0
    property real foldBulletP: 0
    property real foldBurstP: 0
    property real exitP: 0

    // ---------- Waybar module (scripts/waybar.sh prints this file; signal RTMIN+12 makes Waybar read it now) ----------
    // the bar sums up every tab: attention > working > done > idle; the tooltip has a line per tab
    // (a tab's "done" lasts until it is visited, the panel is toggled while it is active, or it gets a new prompt)
    onFoldedChanged: { markSeen(); studioView.closeMenus(); }
    function phaseOf(list, phase) { return list.some(s => s.phase === phase); }
    readonly property string barState: !loggedIn ? "idle"
        : phaseOf(sessions, "attention") ? "attention" : phaseOf(sessions, "working") ? "working"
        : phaseOf(sessions, "done") ? "done" : "idle"
    readonly property var phaseText: ({ attention: "precisa de você", working: "trabalhando…", done: "terminou ✓", idle: "parado" })
    function pango(s) { return String(s).replace(/&/g, "&amp;").replace(/</g, "&lt;").replace(/>/g, "&gt;"); }
    readonly property string barJson: {
        const lines = !loggedIn ? ["Entre na sua conta pelo painel"] : sessions.length === 0 ? ["Nenhuma sessão aberta"]
            : sessions.map(s => pango(s.label) + ": " + phaseText[s.phase]
                + (s.phase === "attention" && s.store.attentionText ? " (" + pango(s.store.attentionText) + ")" : ""));
        lines.push(folded ? "Clique para abrir" : "Clique para esconder");
        return JSON.stringify({ text: barState, alt: barState, class: [barState, folded ? "hidden" : "open"],
                                tooltip: lines.join("\n") });
    }
    readonly property string barFile: runDir + "/waybar.json"
    onBarJsonChanged: barTimer.restart()
    Timer {     // a burst of hook events becomes one write
        id: barTimer; interval: 150
        onTriggered: Quickshell.execDetached(["sh", "-c",
            'printf "%s\\n" "$2" > "$1.tmp" && mv -f "$1.tmp" "$1"; pkill -RTMIN+12 -x waybar', "_", stage.barFile, stage.barJson])
    }
    // no file = "off" in waybar.sh (panel closed, the daemon may still run)
    function clearBar() {
        barTimer.stop();
        Quickshell.execDetached(["sh", "-c", 'rm -f "$1"; pkill -RTMIN+12 -x waybar', "_", barFile]);
    }

    // closing like any window (SUPER + X over the panel): the exit fade, then the session ends
    function close() {
        if (exitFlow.running) return;
        foldFlow.stop(); unfoldFlow.stop(); introFlow.stop();
        if (folded) boxP = 0;
        exitFlow.start();
    }

    function enterStudio() {
        if (!inStudio) inStudio = true;
    }

    onLoggedInChanged: {
        if (!loggedIn && folded) {
            foldFlow.stop();
            unfoldFlow.stop();
            folded = false;
            studioFoldOut = 0;
            boxP = 1;
            ambient = 1;
        }
    }

    function startFold() {
        if (!loggedIn || folded || foldFlow.running || unfoldFlow.running) return;
        folded = true;
        bulletP = 0;
        burstP = 0;
        foldBulletP = 0;
        foldBurstP = 0;
        foldFlow.restart();
    }

    function startUnfold() {
        if (!folded || foldFlow.running || unfoldFlow.running) return;
        unfoldFlow.restart();
    }

    function replayFull() {
        exitFlow.stop();
        foldFlow.stop();
        unfoldFlow.stop();
        introFlow.stop();
        hero.reset();
        folded = false;
        inStudio = false;
        studioFoldOut = 0;
        exitP = 0;
        bulletP = 0;
        burstP = 0;
        boxP = 0;
        ambient = 0;
        introFlow.restart();
    }

    function replayHero() {
        exitFlow.stop();
        foldFlow.stop();
        unfoldFlow.stop();
        introFlow.stop();
        hero.reset();
        folded = false;
        inStudio = false;
        studioFoldOut = 0;
        exitP = 0;
        bulletP = 1;
        burstP = 1;
        boxP = 1;
        ambient = 1;
        hero.play();
    }

    function toggleStudio() {
        if (folded) {
            startUnfold();
            return;
        }
        inStudio = !inStudio;
    }

    function toggleFold() {
        if (!loggedIn || foldFlow.running || unfoldFlow.running) return;
        if (folded) {
            startUnfold();
            return;
        }
        if (!inStudio) inStudio = true;
        startFold();
    }

    Component.onCompleted: {
        if (still) { bulletP = 1; burstP = 1; boxP = 1; ambient = 1; inStudio = true; }
        else if (autoStart) introFlow.start();
        barTimer.start();
    }

    // Launch flow: streak from the Waybar icon -> top-left to bottom-right liquid wave -> Welcome Hero
    SequentialAnimation {
        id: introFlow
        ScriptAction { script: stage.sfxRequested("claude/shot.wav", 0.65) }
        NumberAnimation { target: stage; property: "bulletP"; from: 0; to: 1; duration: 165; easing.type: Easing.OutQuad }
        ParallelAnimation {
            NumberAnimation { target: stage; property: "boxP"; from: 0; to: 1; duration: 580; easing.type: Easing.Linear }
            NumberAnimation { target: stage; property: "burstP"; from: 0; to: 1; duration: 420; easing.type: Easing.OutCubic }
            NumberAnimation { target: stage; property: "ambient"; from: 0; to: 1; duration: 600; easing.type: Easing.OutCubic }
            SequentialAnimation {
                PauseAnimation { duration: 190 }
                ScriptAction { script: stage.sfxRequested("claude/wave.wav", 0.42) }
            }
            SequentialAnimation {
                PauseAnimation { duration: 420 }
                ScriptAction { script: hero.play() }
            }
        }
    }

    // Fold flow: reverse liquid wipe (bottom-right -> top-left) + streak back up to the Waybar icon
    SequentialAnimation {
        id: foldFlow
        ParallelAnimation {
            NumberAnimation { target: stage; property: "studioFoldOut"; from: 0; to: 1; duration: 170; easing.type: Easing.OutCubic }
            NumberAnimation { target: stage; property: "boxP"; from: 1; to: 0; duration: 420; easing.type: Easing.Linear }
            SequentialAnimation {
                PauseAnimation { duration: 110 }
                ScriptAction { script: stage.sfxRequested("claude/wave.wav", 0.34) }
            }
            SequentialAnimation {
                PauseAnimation { duration: 250 }
                ScriptAction { script: stage.sfxRequested("claude/shot.wav", 0.62) }
                NumberAnimation { target: stage; property: "foldBulletP"; from: 0; to: 1; duration: 170; easing.type: Easing.InQuad }
            }
        }
        NumberAnimation { target: stage; property: "foldBurstP"; from: 0; to: 1; duration: 340; easing.type: Easing.OutCubic }
    }

    // Unfold flow: streak from the Waybar icon -> the liquid wave opens the card straight into the Studio
    SequentialAnimation {
        id: unfoldFlow
        ScriptAction {
            script: {
                stage.studioFoldOut = 0;
                stage.bulletP = 0;
                stage.burstP = 0;
                stage.foldBulletP = 0;
                stage.foldBurstP = 0;
                stage.inStudio = true;
                stage.folded = false;
                stage.sfxRequested("claude/shot.wav", 0.56);
            }
        }
        NumberAnimation { target: stage; property: "bulletP"; from: 0; to: 1; duration: 145; easing.type: Easing.OutQuad }
        ParallelAnimation {
            NumberAnimation { target: stage; property: "burstP"; from: 0; to: 1; duration: 360; easing.type: Easing.OutCubic }
            NumberAnimation { target: stage; property: "boxP"; from: 0; to: 1; duration: 450; easing.type: Easing.Linear }
            NumberAnimation { target: stage; property: "ambient"; from: 0; to: 1; duration: 460; easing.type: Easing.OutCubic }
            SequentialAnimation {
                PauseAnimation { duration: 130 }
                ScriptAction { script: stage.sfxRequested("claude/wave.wav", 0.36) }
            }
        }
    }

    SequentialAnimation {
        id: exitFlow
        NumberAnimation { target: stage; property: "exitP"; from: 0; to: 1; duration: 300; easing.type: Easing.InOutSine }
        ScriptAction { script: { stage.stopAllSessions(); stage.clearBar(); stage.finished(); } }
    }

    // Open / unfold energy streak (Waybar icon -> card center)
    LaunchBullet {
        anchors.fill: parent
        holeR: stage.startHoleR
        fromX: stage.startX
        fromY: stage.startY
        toX: stage.cardCenterX
        toY: stage.cardCenterY
        progress: stage.bulletP
        burst: stage.burstP
    }

    // Fold energy streak (card center -> Waybar icon)
    LaunchBullet {
        anchors.fill: parent
        holeR: stage.startHoleR
        fromX: stage.cardCenterX
        fromY: stage.cardCenterY
        toX: stage.startX
        toY: stage.startY
        progress: stage.foldBulletP
        burst: stage.foldBurstP
    }

    // Main Card Container: 1380x770 Welcome -> 1380x770 Studio Type C
    Item {
        id: shellBox
        visible: stage.boxP > 0.001
        opacity: 1 - stage.exitP
        x: stage.cardX
        y: stage.cardY
        width: stage.cardW
        height: stage.cardH
        clip: true

        Rectangle {
            id: cardSurface
            anchors.fill: parent
            color: "transparent"
            clip: true

            Item {
                id: cardContent
                anchors.fill: parent

                Rectangle {
                    id: cardFill
                    anchors.fill: parent
                    radius: 22
                    color: Theme.c("#0A0807")
                    border.width: 1
                    border.color: Theme.c("#4CE2774A")
                }

                WelcomeBackdrop {
                    ambient: stage.ambient * (1 - stage.studioFoldOut * 0.5)
                    flare: hero.backdropFlare * (1 - stage.studioP)
                    horizonGlow: stage.studioP > 0 && stage.studioP < 1 ? Math.sin(stage.studioP * Math.PI) : 0
                    cardRadius: 22
                    animate: stage.ambient > 0.02 && !stage.folded && stage.exitP < 0.5
                }

                // STAGE 1: WELCOME HERO
                Item {
                    width: stage.cardW
                    height: stage.cardH
                    visible: stage.boxP > 0.001 && stage.studioP < 0.72 && !stage.folded
                    opacity: 1 - stage.studioFoldOut

                    WelcomeHero {
                        id: hero
                        anchors.fill: parent
                        autoPlay: false
                        cardWidth: stage.cardW
                        cardHeight: stage.cardH
                        studioShiftP: stage.studioP
                        greetingMode: stage.greetingMode
                        userName: baseStore.userName
                        onWaveFinished: stage.enterStudio()
                        onSfxRequested: function(file, vol) { stage.sfxRequested(file, vol) }
                    }

                    MouseArea {
                        anchors.fill: parent
                        enabled: stage.boxP > 0.9 && !stage.inStudio
                        cursorShape: Qt.PointingHandCursor
                        onClicked: stage.enterStudio()
                    }
                }

                // STAGE 2: LOGIN GATE (!loggedIn) OR STUDIO TYPE C (loggedIn)
                Item {
                    width: stage.cardW
                    height: stage.cardH
                    visible: stage.studioP > 0.14
                    opacity: Math.min(1, Math.max(0, (stage.studioP - 0.16) / 0.72)) * (1 - stage.studioFoldOut * 0.75)
                    transformOrigin: Item.BottomLeft
                    scale: (0.968 + 0.032 * stage.studioP) * (1 - stage.studioFoldOut * 0.04)
                    transform: Translate { y: (1 - stage.studioP) * 52 }

                    ClaudeStudioView {
                        id: studioView
                        anchors.fill: parent
                        visible: stage.loggedIn
                        fallbackStore: baseStore
                        updater: stage.updater
                        // the session boots during the welcome, once sign-in is known
                        terminalAutoStart: baseStore.authChecked && stage.loggedIn
                        stageWidth: stage.cardW
                        stageHeight: stage.cardH
                        showCloseButton: stage.showCloseButton
                        agentRunning: stage.agentRunning
                        cursorActive: stage.loggedIn && stage.inStudio && !stage.folded && stage.exitP < 0.5
                        onFoldRequested: stage.startFold()
                        onCloseRequested: exitFlow.start()
                        onStopPanelRequested: stage.quitPanel()
                    }

                    ClaudeLoginView {
                        anchors.fill: parent
                        visible: !stage.loggedIn
                        active: !stage.loggedIn && stage.inStudio && !stage.folded && stage.exitP < 0.5
                        loginUrl: baseStore.loginUrl
                        waiting: baseStore.loginRunning
                        onActiveChanged: if (active) baseStore.startLogin()
                        showCloseButton: stage.showCloseButton
                        onCloseRequested: exitFlow.start()
                        onOpenLoginRequested: function(url) { baseStore.openUrl(url); stage.loginLinkOpened(url) }
                        onSfxRequested: function(file, vol) { stage.sfxRequested(file, vol) }
                    }
                }
            }

            ShaderEffectSource {
                id: cardTexture
                sourceItem: cardContent
                hideSource: stage.boxP > 0.001 && stage.boxP < 0.999
                live: stage.boxP > 0.001 && stage.boxP < 0.999
                visible: false
            }

            // Layered water-wave reveal / reverse collapse
            ShaderEffect {
                anchors.fill: parent
                z: 50
                visible: stage.boxP > 0.001 && stage.boxP < 0.999
                property var source: cardTexture
                property vector2d itemSize: Qt.vector2d(width, height)
                property real reveal: stage.boxP
                property real amp: 24
                property real radius: 22
                property color crest: Theme.c("#E47849")
                fragmentShader: stage.shaderUrl
            }
        }
    }
}
