pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts

// Center Workspace, in VS Code's editor-group style:
// - one column per group, side by side, each with its own tab bar: [ ● session ] [ ● session ] [+] (| file tabs)
// - under each bar, that group's active session (PanelSession: a real terminal), with a "Claude is waiting" banner,
//   or, in the active column, the line-numbered File/Diff Preview of what Claude wrote.
// Every terminal stays alive all the time: the groups only decide where, and whether, each one is shown.
Rectangle {
    id: center

    property bool agentRunning: false
    property bool cursorActive: true
    property string cliVersion: ""
    property string currentDir: "~"
    property string statusToast: ""
    property bool terminalAutoStart: false
    property bool needsAttention: false
    property string attentionText: ""
    property var openTabs: []          // array of file objects from StudioMockData
    property string activeTabId: "terminal" // "terminal" | <file.id>

    // ---------- sessions: a ListModel, so adding or closing a tab never rebuilds the other terminals ----------
    property var sessionModel: null
    property var sessionItems: []      // the PanelSession of each model row, in model order
    // groups, left to right: [{ tabs: [PanelSession…], active: PanelSession }]; the active group has the keyboard
    property var groups: []
    property int activeGroup: 0
    readonly property var activeSession: groups[activeGroup] ? groups[activeGroup].active : null
    readonly property var terminal: activeSession ? activeSession.terminal : null
    property var folderOptions: []     // [{ cwd, label, fav }] offered by the + button

    signal selectTab(string tabId)
    signal closeTab(string tabId)
    signal foldRequested()
    signal manageFavoritesRequested()
    signal shortcutRequested(string name)    // a panel key pressed in a terminal (Ctrl+B, Ctrl+\)
    signal newSessionRequested(string cwd, int group)
    signal sessionActivated(var item)        // a tab clicked, or a terminal clicked into
    signal closeSessionRequested(var item)
    signal closeOtherSessions(var item)
    signal closeAllSessions()
    signal splitRequested(var item)
    signal joinGroupsRequested()
    signal moveTabRequested(var item, int group, int slot)

    // ---------- geometry: equal columns ----------
    readonly property int barH: 36
    readonly property int gap: 6
    readonly property int colCount: Math.max(1, groups.length)
    readonly property real colW: (width - gap * (colCount - 1)) / colCount
    function colX(g) { return Math.round(g * (colW + gap)); }
    function groupOf(item) {
        for (let g = 0; g < groups.length; g++) if (groups[g].tabs.indexOf(item) >= 0) return g;
        return -1;
    }
    // with no group yet, one empty bar still offers + and Fold
    readonly property var barModel: groups.length > 0 ? groups : [{ tabs: [], active: null }]

    // the + menu opens under the button that asked, for that button's group
    property int menuGroup: 0
    function openFolderMenu(anchorItem, group) {
        menuGroup = group;
        const p = anchorItem.mapToItem(center, 0, anchorItem.height + 4);
        folderMenu.x = Math.max(8, Math.min(p.x, center.width - folderMenu.width - 8));
        folderMenu.y = p.y;
        folderMenu.visible = true;
    }
    property var tabMenuItem: null

    // tab drag: which group and gap (0..count) the dragged tab would land in
    property int dropGroup: -1
    property int dropSlot: -1
    property real dropX: 0
    function updateDrop(cx) {
        const g = Math.max(0, Math.min(barModel.length - 1, Math.floor(cx / (colW + gap))));
        const bar = barRep.itemAt(g);
        if (!bar) return;
        const r = bar.slotAt(cx - colX(g));
        dropGroup = g;
        dropSlot = r.slot;
        dropX = colX(g) + r.x;
    }

    function phaseColor(phase) {
        return phase === "attention" ? "#FF7A66" : phase === "working" ? "#E2774A" : phase === "done" ? "#7DD18A" : "transparent";
    }

    readonly property var activeFile: {
        if (activeTabId === "terminal") return null;
        for (let i = 0; i < openTabs.length; i++) {
            if (openTabs[i].id === activeTabId) return openTabs[i];
        }
        return null;
    }

    radius: 16
    color: "#161412"     // a dark gray, a step above the panel's black (the terminal scheme matches)
    border.color: "#44E2774A"
    border.width: 1
    clip: true

    // Subtle warm top glow
    Rectangle {
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.top: parent.top
        height: 96
        gradient: Gradient {
            GradientStop { position: 0.0; color: "#1CE2774A" }
            GradientStop { position: 1.0; color: "#00E2774A" }
        }
    }

    // ---------- one tab bar per group ----------
    Repeater {
        id: barRep
        model: center.barModel
        delegate: Rectangle {
            id: bar
            required property var modelData
            required property int index
            readonly property bool focusedGroup: index === center.activeGroup
            x: center.colX(index)
            y: 0
            width: center.colW
            height: center.barH
            color: "#110E0C"

            // the gap a point (bar coordinates) falls in, and where to draw the drop line for it
            function slotAt(px) {
                const n = tabsRep.count;
                for (let i = 0; i < n; i++) {
                    const t = tabsRep.itemAt(i);
                    if (t && px < row.x + t.x + t.width / 2) return { slot: i, x: row.x + t.x - 3 };
                }
                if (n === 0) return { slot: 0, x: row.x };
                const last = tabsRep.itemAt(n - 1);
                return { slot: n, x: row.x + last.x + last.width + 1 };
            }

            Rectangle {
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.top: parent.top
                height: 1
                color: "#1AFFFFFF"
            }
            Rectangle {
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.bottom: parent.bottom
                height: 1
                color: "#22FFFFFF"
            }

            RowLayout {
                id: row
                anchors.fill: parent
                anchors.leftMargin: 10
                anchors.rightMargin: 10
                spacing: 4

                // Session Tabs: conversation title (else folder) + a dot for what Claude is doing there
                Repeater {
                    id: tabsRep
                    model: bar.modelData.tabs
                    delegate: Rectangle {
                        id: sTab
                        required property var modelData
                        required property int index
                        readonly property bool groupActive: bar.modelData.active === modelData
                        readonly property bool selected: groupActive && bar.focusedGroup && center.activeTabId === "terminal"
                        // tabs share their bar: each gets at most 220 px and shrinks as more are open
                        readonly property real maxW: Math.max(90, Math.min(220, (center.colW - 150) / Math.max(1, bar.modelData.tabs.length)))
                        Layout.preferredWidth: Math.min(maxW, sTabRow.implicitWidth + 22)
                        Layout.fillHeight: true
                        color: selected ? "#161412" : (sTabMa.containsMouse ? "#15FFFFFF" : "transparent")
                        opacity: sTabMa.dragging ? 0.55 : 1

                        // top line: orange on the focused tab, faint on the shown tab of the other groups
                        Rectangle {
                            visible: sTab.groupActive
                            anchors.top: parent.top
                            anchors.left: parent.left
                            anchors.right: parent.right
                            height: 2
                            color: sTab.selected ? "#E2774A" : "#70E2774A"
                        }

                        MouseArea {
                            id: sTabMa
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: dragging ? Qt.ClosedHandCursor : Qt.PointingHandCursor
                            acceptedButtons: Qt.LeftButton | Qt.MiddleButton | Qt.RightButton
                            // hold and drag with the left button: to another place in this bar, or to another group's bar
                            property real pressX: 0
                            property bool dragging: false
                            onPressed: function(mouse) { pressX = mouse.x; dragging = false; }
                            onPositionChanged: function(mouse) {
                                if (!(pressedButtons & Qt.LeftButton)) return;
                                if (!dragging && Math.abs(mouse.x - pressX) > 8) dragging = true;
                                if (dragging) center.updateDrop(sTab.mapToItem(center, mouse.x, 0).x);
                            }
                            onReleased: {
                                if (!dragging) return;
                                const g = center.dropGroup, slot = center.dropSlot, item = sTab.modelData;
                                center.dropGroup = -1;
                                Qt.callLater(() => { sTabMa.dragging = false; if (g >= 0) center.moveTabRequested(item, g, slot); });
                            }
                            // middle click closes the tab, as in a browser; right click: split / join / close menu
                            onClicked: function(mouse) {
                                if (dragging) return;
                                if (mouse.button === Qt.MiddleButton) center.closeSessionRequested(sTab.modelData);
                                else if (mouse.button === Qt.RightButton) {
                                    center.tabMenuItem = sTab.modelData;
                                    const p = sTab.mapToItem(center, mouse.x, mouse.y);
                                    tabMenu.x = Math.max(8, Math.min(p.x, center.width - tabMenu.width - 8));
                                    tabMenu.y = p.y;
                                    tabMenu.visible = true;
                                }
                                else center.sessionActivated(sTab.modelData);
                            }
                        }

                        Row {
                            id: sTabRow
                            anchors.centerIn: parent
                            spacing: 7
                            Rectangle {
                                width: 7
                                height: 7
                                radius: 3.5
                                anchors.verticalCenter: parent.verticalCenter
                                color: sTab.modelData.phase === "idle" ? (sTab.selected ? "#E2774A" : "#5A5048") : center.phaseColor(sTab.modelData.phase)
                                SequentialAnimation on opacity {
                                    running: sTab.modelData.phase === "working" || sTab.modelData.phase === "attention"
                                    loops: Animation.Infinite
                                    onRunningChanged: if (!running) parent.opacity = 1
                                    NumberAnimation { to: 0.3; duration: 600; easing.type: Easing.InOutSine }
                                    NumberAnimation { to: 1; duration: 600; easing.type: Easing.InOutSine }
                                }
                            }
                            Text {
                                width: Math.min(implicitWidth, sTab.maxW - 52)
                                text: sTab.modelData.label
                                font.family: "Google Sans"
                                font.pixelSize: 12
                                font.weight: sTab.selected ? Font.DemiBold : Font.Medium
                                color: sTab.selected ? "#FAF4EC" : "#B5ABA0"
                                elide: Text.ElideRight
                                anchors.verticalCenter: parent.verticalCenter
                            }
                            Rectangle {
                                width: 16
                                height: 16
                                radius: 8
                                color: sCloseMa.containsMouse ? "#32FFFFFF" : "transparent"
                                anchors.verticalCenter: parent.verticalCenter
                                Text {
                                    anchors.centerIn: parent
                                    text: "✕"
                                    font.pixelSize: 9
                                    color: sCloseMa.containsMouse ? "#FAF4EC" : "#8E8379"
                                }
                                MouseArea {
                                    id: sCloseMa
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: center.closeSessionRequested(sTab.modelData)
                                }
                            }
                        }
                    }
                }

                // + : a new session in this group, in a folder picked from the list
                Rectangle {
                    id: plusBtn
                    Layout.preferredWidth: 26
                    Layout.preferredHeight: 26
                    Layout.alignment: Qt.AlignVCenter
                    radius: 8
                    readonly property bool lit: plusMa.containsMouse || (folderMenu.visible && center.menuGroup === bar.index)
                    color: lit ? "#28E2774A" : "transparent"
                    Text {
                        anchors.centerIn: parent
                        text: "+"
                        font.family: "JetBrainsMono Nerd Font"
                        font.pixelSize: 15
                        font.weight: Font.Bold
                        color: plusBtn.lit ? "#FFAA7A" : "#8E8379"
                    }
                    MouseArea {
                        id: plusMa
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: center.openFolderMenu(plusBtn, bar.index)
                    }
                }

                // File Preview Tabs: in the focused group's bar (the preview opens in that column)
                Rectangle {
                    visible: bar.focusedGroup && center.openTabs.length > 0
                    Layout.preferredWidth: 1
                    Layout.preferredHeight: 18
                    Layout.alignment: Qt.AlignVCenter
                    color: "#2AFFFFFF"
                }
                Repeater {
                    model: bar.focusedGroup ? center.openTabs : []
                    delegate: Rectangle {
                        id: fTab
                        required property var modelData
                        readonly property bool selected: center.activeTabId === fTab.modelData.id
                        Layout.preferredWidth: Math.min(200, fTabRow.implicitWidth + 20)
                        Layout.fillHeight: true
                        color: selected ? "#161412" : (fTabMa.containsMouse ? "#15FFFFFF" : "transparent")

                        Rectangle {
                            visible: fTab.selected
                            anchors.top: parent.top
                            anchors.left: parent.left
                            anchors.right: parent.right
                            height: 2
                            color: "#E2774A"
                        }

                        MouseArea {
                            id: fTabMa
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            acceptedButtons: Qt.LeftButton | Qt.MiddleButton
                            onClicked: function(mouse) {
                                if (mouse.button === Qt.MiddleButton) center.closeTab(fTab.modelData.id);
                                else center.selectTab(fTab.modelData.id);
                            }
                        }

                        Row {
                            id: fTabRow
                            anchors.centerIn: parent
                            spacing: 6
                            Text {
                                text: fTab.modelData.badge
                                font.family: "JetBrainsMono Nerd Font"
                                font.pixelSize: 10
                                font.weight: Font.Bold
                                color: fTab.modelData.badge === "A" ? "#7DD18A" : (fTab.modelData.badge === "M" ? "#F0A472" : "#8E8379")
                                anchors.verticalCenter: parent.verticalCenter
                            }
                            Text {
                                text: fTab.modelData.name
                                font.family: "Google Sans"
                                font.pixelSize: 12
                                font.weight: fTab.selected ? Font.DemiBold : Font.Medium
                                color: fTab.selected ? "#FAF4EC" : "#BEB4AA"
                                anchors.verticalCenter: parent.verticalCenter
                            }
                            Rectangle {
                                width: 16
                                height: 16
                                radius: 8
                                color: fCloseMa.containsMouse ? "#32FFFFFF" : "transparent"
                                anchors.verticalCenter: parent.verticalCenter
                                Text {
                                    anchors.centerIn: parent
                                    text: "✕"
                                    font.pixelSize: 9
                                    color: fCloseMa.containsMouse ? "#FAF4EC" : "#8E8379"
                                }
                                MouseArea {
                                    id: fCloseMa
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: center.closeTab(fTab.modelData.id)
                                }
                            }
                        }
                    }
                }

                Item { Layout.fillWidth: true }

                // fold the panel away (the sessions keep running; the Waybar icon brings it back) — last bar only
                Rectangle {
                    id: foldBtn
                    visible: bar.index === center.barModel.length - 1
                    Layout.preferredWidth: foldRow.implicitWidth + 20
                    Layout.preferredHeight: 26
                    Layout.alignment: Qt.AlignVCenter
                    radius: 8
                    color: foldMa.containsMouse ? "#28E2774A" : "#14FFFFFF"
                    border.width: 1
                    border.color: foldMa.containsMouse ? "#68E2774A" : "#22FFFFFF"
                    Behavior on color { ColorAnimation { duration: 140 } }
                    Row {
                        id: foldRow
                        anchors.centerIn: parent
                        spacing: 6
                        Text {
                            text: "↙"
                            font.family: "JetBrainsMono Nerd Font"
                            font.pixelSize: 12
                            font.weight: Font.Bold
                            color: foldMa.containsMouse ? "#FFAA7A" : "#E2774A"
                            anchors.verticalCenter: parent.verticalCenter
                        }
                        Text {
                            text: "Fold"
                            font.family: "Google Sans"
                            font.pixelSize: 11
                            font.weight: Font.Medium
                            color: foldMa.containsMouse ? "#FAF4EC" : "#C9BEB3"
                            anchors.verticalCenter: parent.verticalCenter
                        }
                    }
                    MouseArea {
                        id: foldMa
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: center.foldRequested()
                    }
                }
            }
        }
    }

    // where a dragged tab will land
    Rectangle {
        visible: center.dropGroup >= 0
        z: 6
        x: center.dropX
        y: 6
        width: 2
        height: center.barH - 12
        radius: 1
        color: "#E2774A"
    }

    // a line between the columns
    Repeater {
        model: Math.max(0, center.groups.length - 1)
        delegate: Rectangle {
            required property int index
            x: center.colX(index + 1) - Math.round(center.gap / 2) - 1
            y: 0
            width: 1
            height: center.height
            color: "#2AFFFFFF"
        }
    }

    // ---------- the columns' content ----------
    Item {
        id: body
        x: 0
        y: center.barH
        width: center.width
        height: center.height - center.barH

        // the real terminals, one per session: each shows in its group's column when it is that group's active tab
        Repeater {
            model: center.sessionModel
            delegate: PanelSession {
                id: pSession
                readonly property int col: center.groupOf(pSession)
                x: center.colX(Math.max(0, col))
                y: 0
                width: center.colW
                height: body.height
                visible: col >= 0 && center.groups[col].active === pSession
                    && !(col === center.activeGroup && center.activeFile !== null)
                isActive: pSession === center.activeSession
                autoStart: center.terminalAutoStart
                bottomInset: isActive && center.needsAttention ? 58 : 10
                onShortcut: function(name) { center.shortcutRequested(name) }
                onActivated: if (pSession !== center.activeSession) center.sessionActivated(pSession)
            }
            onItemAdded: function(i, item) { const a = center.sessionItems.slice(); a.splice(i, 0, item); center.sessionItems = a; }
            onItemRemoved: function(i, item) { center.sessionItems = center.sessionItems.filter(s => s !== item); }
        }

        // with two or more columns, an orange frame shows which one has the keyboard
        Rectangle {
            visible: center.groups.length > 1
            x: center.colX(center.activeGroup) + 2
            y: 2
            width: center.colW - 4
            height: body.height - 4
            radius: 10
            color: "transparent"
            border.width: 1
            border.color: "#70E2774A"
        }

        // no tab open (also how the panel starts): no claude runs until one is asked for
        Column {
            visible: center.sessionItems.length === 0
            anchors.centerIn: parent
            spacing: 14
            ClaudeLogo {
                anchors.horizontalCenter: parent.horizontalCenter
                size: 56
                color: "#E2774A"
                glowOpacity: 0.45
            }
            Text {
                anchors.horizontalCenter: parent.horizontalCenter
                text: "No session open"
                font.family: "Google Sans"
                font.pixelSize: 16
                font.weight: Font.DemiBold
                color: "#FAF4EC"
            }
            Text {
                anchors.horizontalCenter: parent.horizontalCenter
                text: "Start a new one, or resume a conversation from the Sessions list"
                font.family: "Google Sans"
                font.pixelSize: 12
                color: "#9E9388"
            }
            Rectangle {
                id: emptyNewBtn
                anchors.horizontalCenter: parent.horizontalCenter
                width: emptyNewLbl.implicitWidth + 32
                height: 34
                radius: 9
                color: emptyNewMa.containsMouse ? "#3AE2774A" : "#22E2774A"
                border.width: 1
                border.color: "#80E2774A"
                Text {
                    id: emptyNewLbl
                    anchors.centerIn: parent
                    text: "+  New session"
                    font.family: "Google Sans"
                    font.pixelSize: 13
                    font.weight: Font.Medium
                    color: "#FFD7BE"
                }
                MouseArea {
                    id: emptyNewMa
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: center.openFolderMenu(emptyNewBtn, 0)
                }
            }
        }

        // Claude is waiting for an answer (a permission prompt, a question): point at the active terminal
        Rectangle {
            visible: center.needsAttention && center.activeFile === null && center.activeSession !== null
            x: center.colX(center.activeGroup) + 12
            y: body.height - height - 12
            width: center.colW - 24
            height: 38
            radius: 10
            color: "#161210"
            border.width: 1
            border.color: "#8CE2774A"

            RowLayout {
                anchors.fill: parent
                anchors.leftMargin: 12
                anchors.rightMargin: 12
                spacing: 8
                Text {
                    text: "●"
                    font.family: "JetBrainsMono Nerd Font"
                    font.pixelSize: 11
                    color: "#FFAA7A"
                }
                Text {
                    Layout.fillWidth: true
                    text: center.attentionText !== "" ? center.attentionText : "Claude is waiting for you in the terminal"
                    font.family: "Google Sans"
                    font.pixelSize: 12
                    color: "#EFE6DC"
                    elide: Text.ElideRight
                }
            }
            MouseArea {
                anchors.fill: parent
                cursorShape: Qt.PointingHandCursor
                onClicked: if (center.terminal) center.terminal.focusTerminal()
            }
        }

        // VS Code File / Diff Preview, in the active column (shows exact path & what Claude edited)
        ColumnLayout {
            x: center.colX(center.activeGroup) + 18
            y: 18
            width: center.colW - 36
            height: body.height - 36
            spacing: 12
            visible: center.activeFile !== null

            // File Breadcrumb & Summary Bar
            Rectangle {
                Layout.fillWidth: true
                Layout.preferredHeight: 46
                radius: 10
                color: "#13100E"
                border.width: 1
                border.color: "#22FFFFFF"

                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: 12
                    anchors.rightMargin: 12
                    spacing: 10

                    Column {
                        Layout.fillWidth: true
                        spacing: 2
                        Text {
                            width: parent.width
                            text: center.activeFile ? center.activeFile.path : ""
                            font.family: "JetBrainsMono Nerd Font"
                            font.pixelSize: 11
                            color: "#F2A87C"
                            elide: Text.ElideMiddle
                        }
                        Text {
                            width: parent.width
                            text: center.activeFile ? center.activeFile.summary : ""
                            font.family: "Google Sans"
                            font.pixelSize: 11
                            color: "#9C9084"
                            elide: Text.ElideRight
                        }
                    }

                    Rectangle {
                        Layout.preferredWidth: backTermLbl.implicitWidth + 18
                        Layout.preferredHeight: 26
                        radius: 8
                        color: backTermMa.containsMouse ? "#28E2774A" : "#14FFFFFF"
                        border.width: 1
                        border.color: backTermMa.containsMouse ? "#68E2774A" : "#22FFFFFF"
                        Text {
                            id: backTermLbl
                            anchors.centerIn: parent
                            text: "Back to Terminal"
                            font.family: "Google Sans"
                            font.pixelSize: 11
                            font.weight: Font.Medium
                            color: "#EFE6DC"
                        }
                        MouseArea {
                            id: backTermMa
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: center.selectTab("terminal")
                        }
                    }
                }
            }

            // Line-numbered Diff / Code Viewer
            Rectangle {
                Layout.fillWidth: true
                Layout.fillHeight: true
                radius: 12
                color: "#090706"
                border.width: 1
                border.color: "#1BFFFFFF"
                clip: true

                Flickable {
                    anchors.fill: parent
                    anchors.margins: 10
                    contentHeight: codeCol.implicitHeight
                    clip: true

                    Column {
                        id: codeCol
                        width: parent.width
                        spacing: 3

                        Repeater {
                            model: center.activeFile ? center.activeFile.lines : []
                            delegate: Rectangle {
                                id: lineRow
                                required property var modelData
                                width: codeCol.width
                                height: 24
                                radius: 4
                                color: {
                                    if (modelData.kind === "add") return "#227DD18A";
                                    if (modelData.kind === "del") return "#24E06C62";
                                    return "transparent";
                                }

                                RowLayout {
                                    anchors.fill: parent
                                    anchors.leftMargin: 8
                                    anchors.rightMargin: 8
                                    spacing: 12

                                    Text {
                                        Layout.preferredWidth: 32
                                        text: lineRow.modelData.num
                                        font.family: "JetBrainsMono Nerd Font"
                                        font.pixelSize: 11
                                        color: "#6A6058"
                                        horizontalAlignment: Text.AlignRight
                                    }

                                    Text {
                                        Layout.fillWidth: true
                                        text: lineRow.modelData.code
                                        font.family: "JetBrainsMono Nerd Font"
                                        font.pixelSize: 12
                                        color: {
                                            if (lineRow.modelData.kind === "add") return "#A8F0B4";
                                            if (lineRow.modelData.kind === "del") return "#F4A49B";
                                            return "#D8CEC4";
                                        }
                                        elide: Text.ElideRight
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }
    }

    // the + menu and the tab menu: a click anywhere else closes them
    MouseArea {
        anchors.fill: parent
        z: 9
        visible: folderMenu.visible || tabMenu.visible
        acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
        onClicked: { folderMenu.visible = false; tabMenu.visible = false; }
    }
    Rectangle {
        id: tabMenu
        visible: false
        z: 10
        width: 200
        height: tabMenuCol.implicitHeight + 10
        radius: 10
        color: "#161210"
        border.width: 1
        border.color: "#4CE2774A"
        Column {
            id: tabMenuCol
            x: 5
            y: 5
            width: parent.width - 10
            Repeater {
                model: [
                    { label: "Split right", hint: "Ctrl+\\", act: "split", on: true },
                    { label: "Join groups", hint: "", act: "join", on: center.groups.length > 1 },
                    { label: "Close tab", hint: "", act: "one", on: true },
                    { label: "Close other tabs", hint: "", act: "others", on: center.sessionItems.length > 1 },
                    { label: "Close all tabs", hint: "", act: "all", on: true }
                ]
                delegate: Rectangle {
                    id: tmItem
                    required property var modelData
                    width: tabMenuCol.width
                    height: 28
                    radius: 6
                    color: tmItem.modelData.on && tmMa.containsMouse ? "#22E2774A" : "transparent"
                    Text {
                        anchors.left: parent.left
                        anchors.leftMargin: 8
                        anchors.verticalCenter: parent.verticalCenter
                        text: tmItem.modelData.label
                        font.family: "Google Sans"
                        font.pixelSize: 12
                        color: !tmItem.modelData.on ? "#5E554D" : (tmMa.containsMouse ? "#FAF4EC" : "#E6DCD2")
                    }
                    Text {
                        anchors.right: parent.right
                        anchors.rightMargin: 8
                        anchors.verticalCenter: parent.verticalCenter
                        text: tmItem.modelData.hint
                        font.family: "JetBrainsMono Nerd Font"
                        font.pixelSize: 10
                        color: "#8E8379"
                    }
                    MouseArea {
                        id: tmMa
                        anchors.fill: parent
                        enabled: tmItem.modelData.on
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            tabMenu.visible = false;
                            const a = tmItem.modelData.act, item = center.tabMenuItem;
                            if (a === "split") center.splitRequested(item);
                            else if (a === "join") center.joinGroupsRequested();
                            else if (a === "one") center.closeSessionRequested(item);
                            else if (a === "others") center.closeOtherSessions(item);
                            else center.closeAllSessions();
                        }
                    }
                }
            }
        }
    }
    Rectangle {
        id: folderMenu
        visible: false
        z: 10
        width: 280
        height: Math.min(folderCol.implicitHeight + 16, center.height - y - 12)
        radius: 12
        color: "#161210"
        border.width: 1
        border.color: "#4CE2774A"
        clip: true

        Flickable {
            anchors.fill: parent
            anchors.margins: 8
            contentHeight: folderCol.implicitHeight
            clip: true
            Column {
                id: folderCol
                width: parent.width
                spacing: 2
                Text {
                    text: "NEW SESSION IN"
                    leftPadding: 8
                    bottomPadding: 4
                    font.family: "JetBrainsMono Nerd Font"
                    font.pixelSize: 9
                    font.letterSpacing: 0.6
                    color: "#8E8379"
                }
                Repeater {
                    model: center.folderOptions
                    delegate: Rectangle {
                        id: fOpt
                        required property var modelData
                        width: folderCol.width
                        height: 30
                        radius: 7
                        color: fOptMa.containsMouse ? "#22E2774A" : "transparent"
                        Text {
                            anchors.left: parent.left
                            anchors.right: parent.right
                            anchors.verticalCenter: parent.verticalCenter
                            anchors.leftMargin: 8
                            anchors.rightMargin: 8
                            text: (fOpt.modelData.fav ? "★  " : "") + fOpt.modelData.label
                            font.family: "JetBrainsMono Nerd Font"
                            font.pixelSize: 11
                            color: fOptMa.containsMouse ? "#FAF4EC" : (fOpt.modelData.fav ? "#F2C79B" : "#D8CEC4")
                            elide: Text.ElideMiddle
                        }
                        MouseArea {
                            id: fOptMa
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: { folderMenu.visible = false; center.newSessionRequested(fOpt.modelData.cwd, center.menuGroup); }
                        }
                    }
                }
                Rectangle { width: folderCol.width; height: 1; color: "#1BFFFFFF" }
                Rectangle {
                    width: folderCol.width
                    height: 28
                    radius: 7
                    color: manageMa.containsMouse ? "#16FFFFFF" : "transparent"
                    Text {
                        anchors.left: parent.left
                        anchors.verticalCenter: parent.verticalCenter
                        anchors.leftMargin: 8
                        text: "Manage favorites…"
                        font.family: "Google Sans"
                        font.pixelSize: 11
                        color: manageMa.containsMouse ? "#FFAA7A" : "#9E9388"
                    }
                    MouseArea {
                        id: manageMa
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: { folderMenu.visible = false; center.manageFavoritesRequested(); }
                    }
                }
            }
        }
    }
}
