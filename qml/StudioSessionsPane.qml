pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts

// Sessions in the user's groups (collapsible, like the VS Code extension's) + Ungrouped, one click to resume.
// Right-click a session: resume / new group from it / add to a group / remove from its group.
// Right-click a group: rename / move up / move down / delete (its sessions go back to Ungrouped).
Flickable {
    id: pane

    required property var store
    property string activeSessionId: ""
    property var openSessionIds: []          // conversations open in a tab (clicking one goes to that tab)
    property var sessionPhases: ({})         // id -> what Claude is doing in that tab (idle / working / attention / done)
    signal sessionResumed(var sessionObj)
    signal newSessionInGroup(string groupId)    // a new tab whose conversation joins that group

    property bool ungroupedCollapsed: false
    property bool openCollapsed: false
    // the OPEN section on top: the conversations open in tabs, in tab order (also listed in their groups)
    readonly property var openSessions: openSessionIds.map(id => store.recentSessions.find(s => s.id === id)).filter(s => s)
    function phaseColor(phase) {
        return phase === "attention" ? Theme.c("#FF7A66") : phase === "working" ? Theme.c("#E2774A")
             : phase === "done" ? Theme.c("#7DD18A") : "";
    }
    readonly property var groupedSet: { const m = {}; for (const id of store.groupedIds) m[id] = true; return m; }
    readonly property var ungrouped: store.recentSessions.filter(s => !groupedSet[s.id])
    function sessionsOf(group) { return store.recentSessions.filter(s => group.sessionIds.indexOf(s.id) >= 0); }

    contentHeight: col.implicitHeight
    clip: true
    boundsBehavior: Flickable.StopAtBounds

    // ---------- context menu and name prompt ----------
    // [{ label, run, enabled?, danger?, indent?, keepOpen?, expander?, open? } | { header }]
    property var menuItems: []
    // the menu opens below the click in the upper half of the list and above it in the lower half;
    // its y is a binding, so a list unfolding inside it grows it away from the click (never past an edge)
    property real menuAnchorY: 0
    property bool menuUp: false
    function openMenu(items, item, mx, my) {
        menuItems = items;
        menuFlick.contentY = 0;
        const p = item.mapToItem(pane, mx, my);
        menuAnchorY = p.y;
        menuUp = p.y > pane.height / 2;
        ctxMenu.x = Math.max(4, Math.min(p.x, pane.width - ctxMenu.width - 4));
        ctxMenu.visible = true;
    }

    property var menuSession: null
    property bool menuGroupsOpen: false      // "Add to group" unfolds the groups under it, folded again on a new menu
    function sessionMenu(s, item, mx, my) {
        menuSession = s;
        menuGroupsOpen = false;
        openMenu(sessionMenuItems(), item, mx, my);
    }
    function sessionMenuItems() {
        const s = menuSession, g = store.groupOf(s.id);
        const inTab = s.id === activeSessionId || openSessionIds.indexOf(s.id) >= 0;
        const items = [
            { label: inTab ? "Go to tab" : "Resume session", run: () => pane.sessionResumed(s) },
            { label: "New group from session…", run: () => pane.askName("New group", "", n => pane.store.createGroup(n, s.id)) }
        ];
        const others = store.sessionGroups.filter(x => !g || x.id !== g.id);
        if (others.length > 0) {
            items.push({ label: "Add to group", expander: true, open: menuGroupsOpen, keepOpen: true, run: () => {
                pane.menuGroupsOpen = !pane.menuGroupsOpen;
                pane.menuItems = pane.sessionMenuItems();
            } });
            if (menuGroupsOpen)
                for (const x of others) items.push({ label: x.name, indent: true, run: () => pane.store.addToGroup(x.id, s.id) });
        }
        if (g) items.push({ label: "Remove from “" + g.name + "”", run: () => pane.store.removeFromGroup(s.id) });
        return items;
    }
    function groupMenu(g, item, mx, my) {
        const i = store.sessionGroups.findIndex(x => x.id === g.id);
        openMenu([
            { label: "New session in this group", run: () => pane.newSessionInGroup(g.id) },
            { label: "Rename…", run: () => pane.askName("Rename group", g.name, n => pane.store.renameGroup(g.id, n)) },
            { label: "Move up", enabled: i > 0, run: () => pane.store.moveGroup(g.id, -1) },
            { label: "Move down", enabled: i < store.sessionGroups.length - 1, run: () => pane.store.moveGroup(g.id, 1) },
            { label: "Delete group", danger: true, run: () => pane.store.deleteGroup(g.id) }
        ], item, mx, my);
    }
    property var nameDone: null
    function askName(title, initial, done) {
        promptTitle.text = title.toUpperCase();
        nameField.text = initial;
        nameDone = done;
        prompt.visible = true;
        nameField.forceActiveFocus();
        nameField.selectAll();
    }
    // menus close on a press anywhere else in the panel (ClaudeStudioView watches the whole window)
    function outside(popup, from, x, y) {
        const p = popup.mapFromItem(from, x, y);
        return p.x < 0 || p.y < 0 || p.x > popup.width || p.y > popup.height;
    }
    readonly property bool menuOpen: ctxMenu.visible || prompt.visible
    // true when the press was outside every open menu here (they are closed then)
    function dismissAt(from, x, y) {
        if ((ctxMenu.visible && !outside(ctxMenu, from, x, y)) || (prompt.visible && !outside(prompt, from, x, y))) return false;
        closeMenus();
        return true;
    }
    function closeMenus() { ctxMenu.visible = false; if (prompt.visible) finishName(false); }
    function finishName(ok) {
        const done = nameDone;
        nameDone = null;
        prompt.visible = false;
        if (ok && done && nameField.text.trim() !== "") done(nameField.text);
    }

    // one session row (in a group or in Ungrouped)
    component SessionRow: Rectangle {
        id: sRow
        required property var modelData
        required property var host
        property real indent: 0
        property bool showGroup: false        // in OPEN: a tag with the group the session belongs to
        readonly property var group: showGroup ? host.store.groupOf(modelData.id) : null
        readonly property string phase: host.sessionPhases[modelData.id] || "idle"
        readonly property bool current: modelData.id === host.activeSessionId
        readonly property bool open: !current && host.openSessionIds.indexOf(modelData.id) >= 0
        Layout.fillWidth: true
        Layout.leftMargin: indent
        Layout.preferredHeight: 52
        radius: 10
        color: current ? Theme.c("#20E2774A") : (sMa.containsMouse ? Theme.c("#16FFFFFF") : Theme.c("#0DFFFFFF"))
        border.width: 1
        border.color: current ? Theme.c("#68E2774A") : open ? Theme.c("#447DD18A") : (sMa.containsMouse ? Theme.c("#28FFFFFF") : "transparent")

        RowLayout {
            anchors.fill: parent
            anchors.leftMargin: 10
            anchors.rightMargin: 8
            spacing: 8

            // open in a tab: what Claude is doing there (working / waiting / done); idle: orange active, green open
            Rectangle {
                visible: sRow.current || sRow.open
                Layout.preferredWidth: 7
                Layout.preferredHeight: 7
                radius: 3.5
                color: sRow.host.phaseColor(sRow.phase) || (sRow.current ? Theme.c("#E2774A") : Theme.c("#7DD18A"))
                SequentialAnimation on opacity {
                    running: sRow.phase === "working" || sRow.phase === "attention"
                    loops: Animation.Infinite
                    onRunningChanged: if (!running) parent.opacity = 1
                    NumberAnimation { to: 0.3; duration: 600; easing.type: Easing.InOutSine }
                    NumberAnimation { to: 1; duration: 600; easing.type: Easing.InOutSine }
                }
            }

            Column {
                Layout.fillWidth: true
                spacing: 3
                Text {
                    width: parent.width
                    text: sRow.modelData.title
                    font.family: "Google Sans"
                    font.pixelSize: 12
                    font.weight: Font.Medium
                    color: sRow.current ? Theme.c("#FFF5EB") : Theme.c("#EAE0D6")
                    elide: Text.ElideRight
                }
                Row {
                    width: parent.width
                    spacing: 6
                    Rectangle {
                        id: groupTag
                        visible: sRow.group !== null
                        width: Math.min(groupLbl.implicitWidth + 10, parent.width * 0.5)
                        height: 15
                        radius: 4
                        anchors.verticalCenter: parent.verticalCenter
                        color: Theme.c("#2CE2774A")
                        Text {
                            id: groupLbl
                            anchors.centerIn: parent
                            width: Math.min(implicitWidth, parent.width - 10)
                            text: sRow.group ? sRow.group.name : ""
                            font.family: "Google Sans"
                            font.pixelSize: 10
                            font.weight: Font.Medium
                            color: Theme.c("#FFAA7A")
                            elide: Text.ElideRight
                        }
                    }
                    Text {
                        width: parent.width - (groupTag.visible ? groupTag.width + parent.spacing : 0)
                        anchors.verticalCenter: parent.verticalCenter
                        // every folder's sessions are listed (like /resume's "all"): say where each one ran
                        text: [sRow.modelData.time, sRow.modelData.dir, sRow.modelData.model].filter(t => t).join("  ·  ")
                        font.family: "JetBrainsMono Nerd Font"
                        font.pixelSize: 10
                        color: Theme.c("#8E8379")
                        elide: Text.ElideRight
                    }
                }
            }

            Rectangle {
                Layout.preferredWidth: resLbl.implicitWidth + 14
                Layout.preferredHeight: 24
                radius: 8
                color: sRow.current ? Theme.c("#34E2774A")
                    : sRow.open ? (sMa.containsMouse ? Theme.c("#7DD18A") : Theme.c("#2A7DD18A"))
                    : (sMa.containsMouse ? Theme.c("#E2774A") : Theme.c("#1CFFFFFF"))
                Text {
                    id: resLbl
                    anchors.centerIn: parent
                    text: sRow.current ? "Active" : sRow.open ? "Open" : "Resume"
                    font.family: "Google Sans"
                    font.pixelSize: 10
                    font.weight: Font.DemiBold
                    color: sRow.current ? Theme.c("#FFAA7A")
                        : sRow.open ? (sMa.containsMouse ? Theme.c("#0E1A10") : Theme.c("#A8F0B4"))
                        : (sMa.containsMouse ? Theme.c("#150D09") : Theme.c("#E6DCD2"))
                }
            }
        }

        MouseArea {
            id: sMa
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            acceptedButtons: Qt.LeftButton | Qt.RightButton
            onClicked: function(mouse) {
                if (mouse.button === Qt.RightButton) sRow.host.sessionMenu(sRow.modelData, sRow, mouse.x, mouse.y);
                else sRow.host.sessionResumed(sRow.modelData);
            }
        }
    }

    // a collapsible section header (a group, or Ungrouped)
    component SectionHeader: Rectangle {
        id: hdr
        property string name: ""
        property int count: 0
        property bool collapsed: false
        signal toggled()
        signal menuRequested(real mx, real my)
        Layout.fillWidth: true
        Layout.preferredHeight: 28
        Layout.topMargin: 2
        radius: 8
        color: hdrMa.containsMouse ? Theme.c("#12FFFFFF") : "transparent"
        RowLayout {
            anchors.fill: parent
            anchors.leftMargin: 4
            anchors.rightMargin: 6
            spacing: 6
            Text {
                text: hdr.collapsed ? "▸" : "▾"
                font.pixelSize: 11
                color: Theme.c("#8E8379")
            }
            Text {
                Layout.fillWidth: true
                text: hdr.name
                font.family: "Google Sans"
                font.pixelSize: 12
                font.weight: Font.DemiBold
                color: Theme.c("#E6DCD2")
                elide: Text.ElideRight
            }
            Rectangle {
                Layout.preferredWidth: Math.max(18, cnt.implicitWidth + 10)
                Layout.preferredHeight: 16
                radius: 8
                color: hdr.count > 0 ? Theme.c("#30E2774A") : Theme.c("#14FFFFFF")
                Text {
                    id: cnt
                    anchors.centerIn: parent
                    text: hdr.count
                    font.family: "JetBrainsMono Nerd Font"
                    font.pixelSize: 9
                    font.weight: Font.Bold
                    color: hdr.count > 0 ? Theme.c("#FFAA7A") : Theme.c("#8E8379")
                }
            }
        }
        MouseArea {
            id: hdrMa
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            acceptedButtons: Qt.LeftButton | Qt.RightButton
            onClicked: function(mouse) {
                if (mouse.button === Qt.RightButton) hdr.menuRequested(mouse.x, mouse.y);
                else hdr.toggled();
            }
        }
    }

    ColumnLayout {
        id: col
        width: pane.width
        spacing: 6

        RowLayout {
            Layout.fillWidth: true
            Text {
                Layout.fillWidth: true
                text: "SESSIONS · ALL FOLDERS"
                font.family: "JetBrainsMono Nerd Font"
                font.pixelSize: 10
                font.weight: Font.Medium
                font.letterSpacing: 0.6
                color: Theme.c("#9E9388")
            }
            Text {
                text: "+ New group"
                font.family: "Google Sans"
                font.pixelSize: 11
                color: newGroupMa.containsMouse ? Theme.c("#FFAA7A") : Theme.c("#9E9388")
                MouseArea {
                    id: newGroupMa
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: pane.askName("New group", "", n => pane.store.createGroup(n, ""))
                }
            }
        }

        // OPEN: the sessions open in tabs, on top, each with its group's tag
        SectionHeader {
            visible: pane.openSessions.length > 0
            name: "Open"
            count: pane.openSessions.length
            collapsed: pane.openCollapsed
            onToggled: pane.openCollapsed = !pane.openCollapsed
        }
        Repeater {
            model: pane.openCollapsed ? [] : pane.openSessions
            delegate: SessionRow { host: pane; indent: 12; showGroup: true }
        }
        Rectangle {
            visible: pane.openSessions.length > 0
            Layout.fillWidth: true
            Layout.preferredHeight: 1
            Layout.topMargin: 4
            Layout.bottomMargin: 2
            color: Theme.c("#1BFFFFFF")
        }

        Repeater {
            model: pane.store.sessionGroups
            delegate: ColumnLayout {
                id: grp
                required property var modelData
                readonly property var shown: pane.sessionsOf(modelData)
                Layout.fillWidth: true
                spacing: 6

                SectionHeader {
                    id: grpHeader
                    name: grp.modelData.name
                    count: grp.shown.length
                    collapsed: grp.modelData.collapsed
                    onToggled: pane.store.toggleGroupCollapsed(grp.modelData.id)
                    onMenuRequested: function(mx, my) { pane.groupMenu(grp.modelData, grpHeader, mx, my) }
                }
                Text {
                    visible: !grp.modelData.collapsed && grp.shown.length === 0
                    Layout.leftMargin: 22
                    text: "Right-click a session to add it here"
                    font.family: "Google Sans"
                    font.pixelSize: 11
                    color: Theme.c("#6A6058")
                }
                Repeater {
                    model: grp.modelData.collapsed ? [] : grp.shown
                    delegate: SessionRow { host: pane; indent: 12 }
                }
            }
        }

        SectionHeader {
            visible: pane.store.sessionGroups.length > 0
            name: "Ungrouped"
            count: pane.ungrouped.length
            collapsed: pane.ungroupedCollapsed
            onToggled: pane.ungroupedCollapsed = !pane.ungroupedCollapsed
        }
        Repeater {
            model: pane.ungroupedCollapsed && pane.store.sessionGroups.length > 0 ? [] : pane.ungrouped
            delegate: SessionRow { host: pane; indent: pane.store.sessionGroups.length > 0 ? 12 : 0 }
        }
    }

    // a click anywhere else closes the menu (or cancels the prompt)
    MouseArea {
        parent: pane
        anchors.fill: parent
        z: 20
        visible: ctxMenu.visible || prompt.visible
        acceptedButtons: Qt.LeftButton | Qt.RightButton
        onClicked: { ctxMenu.visible = false; if (prompt.visible) pane.finishName(false); }
    }

    Rectangle {
        id: ctxMenu
        y: pane.menuUp ? Math.max(4, pane.menuAnchorY - height)
                       : Math.max(4, Math.min(pane.menuAnchorY, pane.height - height - 4))
        parent: pane
        z: 21
        visible: false
        width: Math.min(230, pane.width - 8)
        // never taller than the list: with many groups the menu scrolls (mouse wheel or drag)
        height: Math.min(menuCol.implicitHeight + 10, pane.height - 8)
        radius: 10
        color: Theme.c("#161210")
        border.width: 1
        border.color: Theme.c("#4CE2774A")
        Flickable {
            id: menuFlick
            anchors.fill: parent
            anchors.margins: 5
            contentHeight: menuCol.implicitHeight
            clip: true
            boundsBehavior: Flickable.StopAtBounds
        Column {
            id: menuCol
            width: menuFlick.width
            Repeater {
                model: pane.menuItems
                delegate: Rectangle {
                    id: mItem
                    required property var modelData
                    readonly property bool isHeader: modelData.header !== undefined
                    readonly property bool usable: !isHeader && modelData.enabled !== false
                    width: menuCol.width
                    height: isHeader ? 22 : 28
                    radius: 6
                    color: usable && (mMa.containsMouse || mItem.modelData.open === true) ? Theme.c("#22E2774A") : "transparent"
                    Text {
                        anchors.left: parent.left
                        anchors.right: parent.right
                        anchors.verticalCenter: parent.verticalCenter
                        leftPadding: mItem.modelData.indent ? 18 : 8
                        rightPadding: mItem.modelData.expander ? 24 : 8
                        text: mItem.isHeader ? mItem.modelData.header.toUpperCase() : mItem.modelData.label
                        font.family: mItem.isHeader ? "JetBrainsMono Nerd Font" : "Google Sans"
                        font.pixelSize: mItem.isHeader ? 9 : 12
                        font.letterSpacing: mItem.isHeader ? 0.6 : 0
                        color: mItem.isHeader ? Theme.c("#8E8379") : !mItem.usable ? Theme.c("#5E554D")
                            : mItem.modelData.danger ? Theme.c("#FF7A66") : (mMa.containsMouse ? Theme.c("#FAF4EC") : Theme.c("#E6DCD2"))
                        elide: Text.ElideRight
                    }
                    Text {
                        visible: mItem.modelData.expander === true
                        anchors.right: parent.right
                        anchors.rightMargin: 9
                        anchors.verticalCenter: parent.verticalCenter
                        text: mItem.modelData.open ? "▾" : "▸"
                        font.pixelSize: 11
                        color: mMa.containsMouse || mItem.modelData.open ? Theme.c("#FFAA7A") : Theme.c("#8E8379")
                    }
                    MouseArea {
                        id: mMa
                        anchors.fill: parent
                        enabled: mItem.usable
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: { if (!mItem.modelData.keepOpen) ctxMenu.visible = false; mItem.modelData.run(); }
                    }
                }
            }
        }
        }
        // more below: a fade at the bottom edge says so
        Rectangle {
            visible: menuFlick.contentHeight > menuFlick.height && !menuFlick.atYEnd
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.bottom: parent.bottom
            anchors.margins: 1
            height: 26
            radius: 10
            gradient: Gradient {
                GradientStop { position: 0.0; color: Theme.c("#00161210") }
                GradientStop { position: 1.0; color: Theme.c("#FF161210") }
            }
        }
    }

    Rectangle {
        id: prompt
        parent: pane
        z: 21
        visible: false
        x: 8
        y: 36
        width: pane.width - 16
        height: promptCol.implicitHeight + 20
        radius: 10
        color: Theme.c("#161210")
        border.width: 1
        border.color: Theme.c("#4CE2774A")
        Column {
            id: promptCol
            x: 10
            y: 10
            width: parent.width - 20
            spacing: 8
            Text {
                id: promptTitle
                font.family: "JetBrainsMono Nerd Font"
                font.pixelSize: 9
                font.letterSpacing: 0.6
                color: Theme.c("#8E8379")
            }
            Rectangle {
                width: parent.width
                height: 30
                radius: 8
                color: Theme.c("#0DFFFFFF")
                border.width: 1
                border.color: nameField.activeFocus ? Theme.c("#68E2774A") : Theme.c("#22FFFFFF")
                TextInput {
                    id: nameField
                    anchors.fill: parent
                    anchors.leftMargin: 10
                    anchors.rightMargin: 10
                    verticalAlignment: TextInput.AlignVCenter
                    font.family: "Google Sans"
                    font.pixelSize: 12
                    color: Theme.c("#EFE6DC")
                    selectionColor: Theme.c("#80E2774A")
                    clip: true
                    onAccepted: pane.finishName(true)
                    Keys.onEscapePressed: pane.finishName(false)
                }
            }
            Text {
                text: "Enter to save · Esc to cancel"
                font.family: "Google Sans"
                font.pixelSize: 10
                color: Theme.c("#6A6058")
            }
        }
    }
}
