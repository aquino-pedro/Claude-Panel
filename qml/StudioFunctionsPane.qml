pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts

// Settings pane allowing the user to enable/disable Claude Studio sections, UI options, and check/apply panel updates.
Flickable {
    id: pane

    required property var store
    property var updater: null

    contentHeight: col.implicitHeight + 8
    clip: true
    boundsBehavior: Flickable.StopAtBounds

    ColumnLayout {
        id: col
        width: pane.width
        spacing: 6

        // ---------- APPEARANCE: dark / light, and the wallpaper's colors (matugen) in either ----------
        Text {
            text: "APPEARANCE"
            font.family: "JetBrainsMono Nerd Font"
            font.pixelSize: 10
            font.weight: Font.Medium
            font.letterSpacing: 0.6
            color: Theme.c("#9E9388")
        }

        Rectangle {
            Layout.fillWidth: true
            Layout.preferredHeight: 34
            radius: 9
            color: Theme.c("#0DFFFFFF")
            Row {
                anchors.fill: parent
                anchors.margins: 3
                spacing: 3
                Repeater {
                    model: [{ id: "dark", label: "☾  Dark" }, { id: "light", label: "☀  Light" }]
                    delegate: Rectangle {
                        id: modeBtn
                        required property var modelData
                        readonly property bool on: Theme.mode === modelData.id
                        width: (parent.width - 3) / 2
                        height: parent.height
                        radius: 7
                        color: on ? Theme.c("#E2774A") : (modeMa.containsMouse ? Theme.c("#16FFFFFF") : "transparent")
                        Text {
                            anchors.centerIn: parent
                            text: modeBtn.modelData.label
                            font.family: "Google Sans"
                            font.pixelSize: 12
                            font.weight: modeBtn.on ? Font.DemiBold : Font.Medium
                            color: modeBtn.on ? Theme.c("#150D09") : Theme.c("#E6DCD2")
                        }
                        MouseArea {
                            id: modeMa
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: Theme.setMode(modeBtn.modelData.id)
                        }
                    }
                }
            }
        }

        Rectangle {
            id: matugenRow
            Layout.fillWidth: true
            Layout.preferredHeight: matugenCol.implicitHeight + 16
            radius: 9
            color: matugenMa.containsMouse ? Theme.c("#16FFFFFF") : Theme.c("#0DFFFFFF")
            border.width: 1
            border.color: Theme.followMatugen ? Theme.c("#38E2774A") : "transparent"
            RowLayout {
                anchors.fill: parent
                anchors.leftMargin: 10
                anchors.rightMargin: 10
                spacing: 8
                Rectangle {
                    Layout.preferredWidth: 16
                    Layout.preferredHeight: 16
                    radius: 4
                    color: Theme.followMatugen ? Theme.c("#E2774A") : Theme.c("#18FFFFFF")
                    border.width: 1
                    border.color: Theme.followMatugen ? Theme.c("#FFAA7A") : Theme.c("#34FFFFFF")
                    Text {
                        visible: Theme.followMatugen
                        anchors.centerIn: parent
                        text: "✓"
                        font.pixelSize: 10
                        font.weight: Font.Bold
                        color: Theme.c("#150D09")
                    }
                }
                Column {
                    id: matugenCol
                    Layout.fillWidth: true
                    spacing: 2
                    Text {
                        width: parent.width
                        text: "Follow wallpaper colors (matugen)"
                        font.family: "Google Sans"
                        font.pixelSize: 12
                        color: Theme.followMatugen ? Theme.c("#F4EDE5") : Theme.c("#9E9388")
                        elide: Text.ElideRight
                    }
                    Text {
                        width: parent.width
                        text: Theme.matugenReady ? "Uses the " + (Theme.light ? "light" : "dark") + " palette of the current wallpaper"
                                                 : "No matugen palette yet: change the wallpaper once"
                        font.family: "Google Sans"
                        font.pixelSize: 10
                        color: Theme.c("#8E8379")
                        wrapMode: Text.WordWrap
                    }
                }
            }
            MouseArea {
                id: matugenMa
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: Theme.setFollowMatugen(!Theme.followMatugen)
            }
        }

        Rectangle {
            Layout.fillWidth: true
            Layout.preferredHeight: 1
            Layout.topMargin: 8
            Layout.bottomMargin: 4
            color: Theme.c("#1BFFFFFF")
        }

        Text {
            text: "PANEL SETTINGS"
            font.family: "JetBrainsMono Nerd Font"
            font.pixelSize: 10
            font.weight: Font.Medium
            font.letterSpacing: 0.6
            color: Theme.c("#9E9388")
        }

        Repeater {
            model: [
                { key: "edited", label: "Edited by Claude files", checked: pane.store.showEditedFiles },
                { key: "ws", label: "Workspace project files", checked: pane.store.showWorkspaceFiles },
                { key: "search", label: "Command search filter", checked: pane.store.showCommandSearch },
                { key: "desc", label: "Command descriptions", checked: pane.store.showCommandDesc },
                { key: "sess", label: "Sessions tab in Activity Bar", checked: pane.store.showSessions }
            ]
            delegate: Rectangle {
                id: tRow
                required property var modelData
                Layout.fillWidth: true
                Layout.preferredHeight: 34
                radius: 9
                color: tMa.containsMouse ? Theme.c("#16FFFFFF") : Theme.c("#0DFFFFFF")
                border.width: 1
                border.color: tRow.modelData.checked ? Theme.c("#38E2774A") : "transparent"

                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: 10
                    anchors.rightMargin: 10
                    spacing: 8

                    Rectangle {
                        Layout.preferredWidth: 16
                        Layout.preferredHeight: 16
                        radius: 4
                        color: tRow.modelData.checked ? Theme.c("#E2774A") : Theme.c("#18FFFFFF")
                        border.width: 1
                        border.color: tRow.modelData.checked ? Theme.c("#FFAA7A") : Theme.c("#34FFFFFF")
                        Text {
                            visible: tRow.modelData.checked
                            anchors.centerIn: parent
                            text: "✓"
                            font.pixelSize: 10
                            font.weight: Font.Bold
                            color: Theme.c("#150D09")
                        }
                    }

                    Text {
                        Layout.fillWidth: true
                        text: tRow.modelData.label
                        font.family: "Google Sans"
                        font.pixelSize: 12
                        color: tRow.modelData.checked ? Theme.c("#F4EDE5") : Theme.c("#9E9388")
                        elide: Text.ElideRight
                    }
                }

                MouseArea {
                    id: tMa
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: {
                        const k = tRow.modelData.key;
                        if (k === "edited") pane.store.showEditedFiles = !pane.store.showEditedFiles;
                        else if (k === "ws") pane.store.showWorkspaceFiles = !pane.store.showWorkspaceFiles;
                        else if (k === "search") pane.store.showCommandSearch = !pane.store.showCommandSearch;
                        else if (k === "desc") pane.store.showCommandDesc = !pane.store.showCommandDesc;
                        else if (k === "sess") pane.store.showSessions = !pane.store.showSessions;
                    }
                }
            }
        }

        // ---------- FAVORITE FOLDERS (first in the + new session menu) ----------
        Rectangle {
            Layout.fillWidth: true
            Layout.preferredHeight: 1
            Layout.topMargin: 8
            Layout.bottomMargin: 4
            color: Theme.c("#1BFFFFFF")
        }

        Text {
            text: "FAVORITE FOLDERS"
            font.family: "JetBrainsMono Nerd Font"
            font.pixelSize: 10
            font.weight: Font.Medium
            font.letterSpacing: 0.6
            color: Theme.c("#9E9388")
        }

        Repeater {
            model: pane.store.favoriteFolders
            delegate: Rectangle {
                id: favRow
                required property string modelData
                Layout.fillWidth: true
                Layout.preferredHeight: 30
                radius: 8
                color: Theme.c("#0DFFFFFF")
                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: 10
                    anchors.rightMargin: 6
                    spacing: 6
                    Text {
                        Layout.fillWidth: true
                        text: "★  " + pane.store.shortPath(favRow.modelData)
                        font.family: "JetBrainsMono Nerd Font"
                        font.pixelSize: 11
                        color: Theme.c("#F2C79B")
                        elide: Text.ElideMiddle
                    }
                    Rectangle {
                        Layout.preferredWidth: 18
                        Layout.preferredHeight: 18
                        radius: 9
                        color: favDelMa.containsMouse ? Theme.c("#32FFFFFF") : "transparent"
                        Text {
                            anchors.centerIn: parent
                            text: "✕"
                            font.pixelSize: 9
                            color: favDelMa.containsMouse ? Theme.c("#FAF4EC") : Theme.c("#8E8379")
                        }
                        MouseArea {
                            id: favDelMa
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: pane.store.removeFavorite(favRow.modelData)
                        }
                    }
                }
            }
        }

        // type or paste a folder (~ works) and press Enter or Add
        RowLayout {
            Layout.fillWidth: true
            spacing: 6
            Rectangle {
                Layout.fillWidth: true
                Layout.preferredHeight: 30
                radius: 8
                color: Theme.c("#0DFFFFFF")
                border.width: 1
                border.color: favInput.activeFocus ? Theme.c("#68E2774A") : Theme.c("#22FFFFFF")
                TextInput {
                    id: favInput
                    anchors.fill: parent
                    anchors.leftMargin: 10
                    anchors.rightMargin: 10
                    verticalAlignment: TextInput.AlignVCenter
                    font.family: "JetBrainsMono Nerd Font"
                    font.pixelSize: 11
                    color: Theme.c("#EFE6DC")
                    selectionColor: Theme.c("#80E2774A")
                    clip: true
                    onAccepted: { pane.store.addFavorite(text); text = ""; }
                    Text {
                        visible: favInput.text === "" && !favInput.activeFocus
                        anchors.verticalCenter: parent.verticalCenter
                        text: "e.g. ~/projects/client"
                        font: favInput.font
                        color: Theme.c("#5E554D")
                    }
                }
            }
            Rectangle {
                Layout.preferredWidth: addLbl.implicitWidth + 18
                Layout.preferredHeight: 30
                radius: 8
                color: addMa.containsMouse ? Theme.c("#E2774A") : Theme.c("#1CFFFFFF")
                Text {
                    id: addLbl
                    anchors.centerIn: parent
                    text: "Add"
                    font.family: "Google Sans"
                    font.pixelSize: 11
                    font.weight: Font.DemiBold
                    color: addMa.containsMouse ? Theme.c("#150D09") : Theme.c("#E6DCD2")
                }
                MouseArea {
                    id: addMa
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: { pane.store.addFavorite(favInput.text); favInput.text = ""; }
                }
            }
        }
        Text {
            visible: pane.store.folderError !== ""
            text: pane.store.folderError
            font.family: "Google Sans"
            font.pixelSize: 11
            color: Theme.c("#FF7A66")
        }

        // ---------- SESSION GROUPS (also right-click in the Sessions list) ----------
        Rectangle {
            Layout.fillWidth: true
            Layout.preferredHeight: 1
            Layout.topMargin: 8
            Layout.bottomMargin: 4
            color: Theme.c("#1BFFFFFF")
        }

        Text {
            text: "SESSION GROUPS"
            font.family: "JetBrainsMono Nerd Font"
            font.pixelSize: 10
            font.weight: Font.Medium
            font.letterSpacing: 0.6
            color: Theme.c("#9E9388")
        }

        Repeater {
            model: pane.store.sessionGroups
            delegate: Rectangle {
                id: gRow
                required property var modelData
                required property int index
                Layout.fillWidth: true
                Layout.preferredHeight: 30
                radius: 8
                color: Theme.c("#0DFFFFFF")
                border.width: 1
                border.color: gName.activeFocus ? Theme.c("#68E2774A") : "transparent"
                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: 10
                    anchors.rightMargin: 4
                    spacing: 2
                    // click the name to rename it, Enter saves
                    TextInput {
                        id: gName
                        Layout.fillWidth: true
                        text: gRow.modelData.name
                        font.family: "Google Sans"
                        font.pixelSize: 12
                        color: Theme.c("#EFE6DC")
                        selectionColor: Theme.c("#80E2774A")
                        clip: true
                        onEditingFinished: if (text.trim() !== "" && text !== gRow.modelData.name) pane.store.renameGroup(gRow.modelData.id, text)
                        Keys.onEscapePressed: { text = gRow.modelData.name; focus = false; }
                    }
                    Text {
                        text: gRow.modelData.sessionIds.length
                        font.family: "JetBrainsMono Nerd Font"
                        font.pixelSize: 10
                        color: Theme.c("#8E8379")
                        rightPadding: 4
                    }
                    Repeater {
                        model: [
                            { glyph: "↑", act: "up", on: gRow.index > 0 },
                            { glyph: "↓", act: "down", on: gRow.index < pane.store.sessionGroups.length - 1 },
                            { glyph: "✕", act: "del", on: true }
                        ]
                        delegate: Rectangle {
                            id: gBtn
                            required property var modelData
                            Layout.preferredWidth: 20
                            Layout.preferredHeight: 20
                            radius: 10
                            color: gBtnMa.containsMouse && gBtn.modelData.on ? Theme.c("#32FFFFFF") : "transparent"
                            Text {
                                anchors.centerIn: parent
                                text: gBtn.modelData.glyph
                                font.pixelSize: gBtn.modelData.act === "del" ? 9 : 12
                                color: !gBtn.modelData.on ? Theme.c("#3E3731") : (gBtnMa.containsMouse ? Theme.c("#FAF4EC") : Theme.c("#8E8379"))
                            }
                            MouseArea {
                                id: gBtnMa
                                anchors.fill: parent
                                enabled: gBtn.modelData.on
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    const a = gBtn.modelData.act, id = gRow.modelData.id;
                                    if (a === "up") pane.store.moveGroup(id, -1);
                                    else if (a === "down") pane.store.moveGroup(id, 1);
                                    else pane.store.deleteGroup(id);
                                }
                            }
                        }
                    }
                }
            }
        }

        RowLayout {
            Layout.fillWidth: true
            spacing: 6
            Rectangle {
                Layout.fillWidth: true
                Layout.preferredHeight: 30
                radius: 8
                color: Theme.c("#0DFFFFFF")
                border.width: 1
                border.color: groupInput.activeFocus ? Theme.c("#68E2774A") : Theme.c("#22FFFFFF")
                TextInput {
                    id: groupInput
                    anchors.fill: parent
                    anchors.leftMargin: 10
                    anchors.rightMargin: 10
                    verticalAlignment: TextInput.AlignVCenter
                    font.family: "Google Sans"
                    font.pixelSize: 12
                    color: Theme.c("#EFE6DC")
                    selectionColor: Theme.c("#80E2774A")
                    clip: true
                    onAccepted: { pane.store.createGroup(text, ""); text = ""; }
                    Text {
                        visible: groupInput.text === "" && !groupInput.activeFocus
                        anchors.verticalCenter: parent.verticalCenter
                        text: "New group name"
                        font: groupInput.font
                        color: Theme.c("#5E554D")
                    }
                }
            }
            Rectangle {
                Layout.preferredWidth: addGroupLbl.implicitWidth + 18
                Layout.preferredHeight: 30
                radius: 8
                color: addGroupMa.containsMouse ? Theme.c("#E2774A") : Theme.c("#1CFFFFFF")
                Text {
                    id: addGroupLbl
                    anchors.centerIn: parent
                    text: "Add"
                    font.family: "Google Sans"
                    font.pixelSize: 11
                    font.weight: Font.DemiBold
                    color: addGroupMa.containsMouse ? Theme.c("#150D09") : Theme.c("#E6DCD2")
                }
                MouseArea {
                    id: addGroupMa
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: { pane.store.createGroup(groupInput.text, ""); groupInput.text = ""; }
                }
            }
        }

        // copy the groups from the Claude Code VS Code extension (read-only there; same names merge)
        RowLayout {
            Layout.fillWidth: true
            spacing: 8
            Rectangle {
                Layout.preferredWidth: importLbl.implicitWidth + 20
                Layout.preferredHeight: 28
                radius: 8
                color: importMa.containsMouse ? Theme.c("#28E2774A") : Theme.c("#14FFFFFF")
                border.width: 1
                border.color: importMa.containsMouse ? Theme.c("#68E2774A") : Theme.c("#22FFFFFF")
                Text {
                    id: importLbl
                    anchors.centerIn: parent
                    text: "Import from VS Code"
                    font.family: "Google Sans"
                    font.pixelSize: 11
                    font.weight: Font.Medium
                    color: Theme.c("#EFE6DC")
                }
                MouseArea {
                    id: importMa
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: pane.store.importVsCodeGroups()
                }
            }
            Text {
                Layout.fillWidth: true
                text: pane.store.importStatus
                font.family: "Google Sans"
                font.pixelSize: 11
                color: Theme.c("#9E9388")
                elide: Text.ElideRight
            }
        }

        // ---------- PANEL UPDATES ----------
        Rectangle {
            visible: pane.updater !== null
            Layout.fillWidth: true
            Layout.preferredHeight: 1
            Layout.topMargin: 8
            Layout.bottomMargin: 4
            color: Theme.c("#1BFFFFFF")
        }

        RowLayout {
            visible: pane.updater !== null
            Layout.fillWidth: true
            spacing: 6

            Text {
                text: "UPDATES"
                font.family: "JetBrainsMono Nerd Font"
                font.pixelSize: 10
                font.weight: Font.Medium
                font.letterSpacing: 0.6
                color: Theme.c("#9E9388")
            }

            Item { Layout.fillWidth: true }

            Text {
                text: pane.updater && pane.updater.localVersion ? ("v" + pane.updater.localVersion) : ""
                font.family: "JetBrainsMono Nerd Font"
                font.pixelSize: 10
                color: pane.updater && pane.updater.updateAvailable ? Theme.c("#FFAA7A") : Theme.c("#8E8379")
            }
        }

        Rectangle {
            id: updateCard
            visible: pane.updater !== null
            Layout.fillWidth: true
            Layout.preferredHeight: updateCol.implicitHeight + 20
            radius: 10
            color: Theme.c("#0DFFFFFF")
            border.width: 1
            border.color: {
                if (!pane.updater) return "transparent";
                if (pane.updater.restartNeeded) return Theme.c("#557DD18A");
                if (pane.updater.updateAvailable) return Theme.c("#58E2774A");
                return Theme.c("#18FFFFFF");
            }

            readonly property bool busy: pane.updater !== null && (pane.updater.checking || pane.updater.updating)
            readonly property bool hasUpdate: pane.updater !== null && pane.updater.updateAvailable
            readonly property bool needsRestart: pane.updater !== null && pane.updater.restartNeeded

            ColumnLayout {
                id: updateCol
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.top: parent.top
                anchors.margins: 10
                spacing: 8

                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 2

                    Text {
                        Layout.fillWidth: true
                        font.family: "Google Sans"
                        font.pixelSize: 12
                        font.weight: (updateCard.hasUpdate || updateCard.needsRestart) ? Font.DemiBold : Font.Medium
                        wrapMode: Text.WordWrap
                        color: {
                            if (!pane.updater) return Theme.c("#F4EDE5");
                            if (pane.updater.lastError !== "") return Theme.c("#F28B82");
                            if (pane.updater.restartNeeded) return Theme.c("#7DD18A");
                            if (pane.updater.updateAvailable) return Theme.c("#FFD7BE");
                            return Theme.c("#F4EDE5");
                        }
                        text: {
                            if (!pane.updater) return "";
                            if (pane.updater.updating) return "Updating panel…";
                            if (pane.updater.checking) return "Checking for updates…";
                            if (pane.updater.lastError !== "") return pane.updater.lastError;
                            if (pane.updater.restartNeeded) {
                                const ver = pane.updater.updatedToVersion || pane.updater.localVersion;
                                return ver ? ("Updated to v" + ver) : "Updated";
                            }
                            if (pane.updater.updateAvailable) return "Update available · v" + pane.updater.remoteVersion;
                            return "Up to date";
                        }
                    }

                    Text {
                        Layout.fillWidth: true
                        font.family: "JetBrainsMono Nerd Font"
                        font.pixelSize: 10
                        color: Theme.c("#8E8379")
                        elide: Text.ElideRight
                        text: {
                            if (!pane.updater) return "";
                            if (pane.updater.restartNeeded) return "Restart panel to apply";
                            return pane.updater.lastCheckText !== ""
                                ? ("Every 6h · " + pane.updater.lastCheckText)
                                : "Auto-checks every 6h";
                        }
                    }
                }

                RowLayout {
                    Layout.fillWidth: true
                    spacing: 6

                    // Check button
                    Rectangle {
                        Layout.preferredWidth: 74
                        Layout.preferredHeight: 30
                        radius: 8
                        opacity: updateCard.busy ? 0.5 : 1.0
                        color: checkMa.containsMouse && !updateCard.busy ? Theme.c("#20FFFFFF") : Theme.c("#12FFFFFF")
                        border.width: 1
                        border.color: checkMa.containsMouse && !updateCard.busy ? Theme.c("#32FFFFFF") : Theme.c("#1EFFFFFF")
                        Behavior on color { ColorAnimation { duration: 140 } }

                        Text {
                            anchors.centerIn: parent
                            text: pane.updater && pane.updater.checking ? "…" : "Check"
                            font.family: "Google Sans"
                            font.pixelSize: 12
                            font.weight: Font.Medium
                            color: Theme.c("#D8CEC4")
                        }

                        MouseArea {
                            id: checkMa
                            anchors.fill: parent
                            enabled: !updateCard.busy && pane.updater !== null
                            hoverEnabled: true
                            cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
                            onClicked: pane.updater.check(true)
                        }
                    }

                    // Update / Restart button
                    Rectangle {
                        Layout.fillWidth: true
                        Layout.preferredHeight: 30
                        radius: 8
                        opacity: updateCard.busy ? 0.55 : 1.0
                        color: {
                            if (updateCard.needsRestart)
                                return updMa.containsMouse ? Theme.c("#387DD18A") : Theme.c("#227DD18A");
                            if (updateCard.hasUpdate)
                                return updMa.containsMouse ? Theme.c("#F08558") : Theme.c("#E2774A");
                            return updMa.containsMouse && !updateCard.busy ? Theme.c("#2CE2774A") : Theme.c("#1AE2774A");
                        }
                        border.width: 1
                        border.color: {
                            if (updateCard.needsRestart) return Theme.c("#707DD18A");
                            if (updateCard.hasUpdate) return Theme.c("#FFAA7A");
                            return Theme.c("#44E2774A");
                        }
                        Behavior on color { ColorAnimation { duration: 140 } }

                        Text {
                            anchors.centerIn: parent
                            text: {
                                if (!pane.updater) return "Update";
                                if (pane.updater.updating) return "Updating…";
                                if (pane.updater.restartNeeded) return "Restart panel";
                                if (pane.updater.updateAvailable) return "Update to v" + pane.updater.remoteVersion;
                                return "Update";
                            }
                            font.family: "Google Sans"
                            font.pixelSize: 12
                            font.weight: (updateCard.hasUpdate || updateCard.needsRestart) ? Font.DemiBold : Font.Medium
                            color: updateCard.hasUpdate ? Theme.c("#150D09") : (updateCard.needsRestart ? Theme.c("#B9F0C0") : Theme.c("#FFD7BE"))
                        }

                        MouseArea {
                            id: updMa
                            anchors.fill: parent
                            enabled: !updateCard.busy && pane.updater !== null
                            hoverEnabled: true
                            cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
                            onClicked: {
                                if (pane.updater.restartNeeded) pane.updater.restartPanel();
                                else pane.updater.applyUpdate();
                            }
                        }
                    }
                }
            }
        }
    }
}
