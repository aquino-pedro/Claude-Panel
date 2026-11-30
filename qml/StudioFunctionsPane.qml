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

        Text {
            text: "PANEL SETTINGS"
            font.family: "JetBrainsMono Nerd Font"
            font.pixelSize: 10
            font.weight: Font.Medium
            font.letterSpacing: 0.6
            color: "#9E9388"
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
                color: tMa.containsMouse ? "#16FFFFFF" : "#0DFFFFFF"
                border.width: 1
                border.color: tRow.modelData.checked ? "#38E2774A" : "transparent"

                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: 10
                    anchors.rightMargin: 10
                    spacing: 8

                    Rectangle {
                        Layout.preferredWidth: 16
                        Layout.preferredHeight: 16
                        radius: 4
                        color: tRow.modelData.checked ? "#E2774A" : "#18FFFFFF"
                        border.width: 1
                        border.color: tRow.modelData.checked ? "#FFAA7A" : "#34FFFFFF"
                        Text {
                            visible: tRow.modelData.checked
                            anchors.centerIn: parent
                            text: "✓"
                            font.pixelSize: 10
                            font.weight: Font.Bold
                            color: "#150D09"
                        }
                    }

                    Text {
                        Layout.fillWidth: true
                        text: tRow.modelData.label
                        font.family: "Google Sans"
                        font.pixelSize: 12
                        color: tRow.modelData.checked ? "#F4EDE5" : "#9E9388"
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
            color: "#1BFFFFFF"
        }

        Text {
            text: "FAVORITE FOLDERS"
            font.family: "JetBrainsMono Nerd Font"
            font.pixelSize: 10
            font.weight: Font.Medium
            font.letterSpacing: 0.6
            color: "#9E9388"
        }

        Repeater {
            model: pane.store.favoriteFolders
            delegate: Rectangle {
                id: favRow
                required property string modelData
                Layout.fillWidth: true
                Layout.preferredHeight: 30
                radius: 8
                color: "#0DFFFFFF"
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
                        color: "#F2C79B"
                        elide: Text.ElideMiddle
                    }
                    Rectangle {
                        Layout.preferredWidth: 18
                        Layout.preferredHeight: 18
                        radius: 9
                        color: favDelMa.containsMouse ? "#32FFFFFF" : "transparent"
                        Text {
                            anchors.centerIn: parent
                            text: "✕"
                            font.pixelSize: 9
                            color: favDelMa.containsMouse ? "#FAF4EC" : "#8E8379"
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
                color: "#0DFFFFFF"
                border.width: 1
                border.color: favInput.activeFocus ? "#68E2774A" : "#22FFFFFF"
                TextInput {
                    id: favInput
                    anchors.fill: parent
                    anchors.leftMargin: 10
                    anchors.rightMargin: 10
                    verticalAlignment: TextInput.AlignVCenter
                    font.family: "JetBrainsMono Nerd Font"
                    font.pixelSize: 11
                    color: "#EFE6DC"
                    selectionColor: "#80E2774A"
                    clip: true
                    onAccepted: { pane.store.addFavorite(text); text = ""; }
                    Text {
                        visible: favInput.text === "" && !favInput.activeFocus
                        anchors.verticalCenter: parent.verticalCenter
                        text: "e.g. ~/projects/client"
                        font: favInput.font
                        color: "#5E554D"
                    }
                }
            }
            Rectangle {
                Layout.preferredWidth: addLbl.implicitWidth + 18
                Layout.preferredHeight: 30
                radius: 8
                color: addMa.containsMouse ? "#E2774A" : "#1CFFFFFF"
                Text {
                    id: addLbl
                    anchors.centerIn: parent
                    text: "Add"
                    font.family: "Google Sans"
                    font.pixelSize: 11
                    font.weight: Font.DemiBold
                    color: addMa.containsMouse ? "#150D09" : "#E6DCD2"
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
            color: "#FF7A66"
        }

        // ---------- SESSION GROUPS (also right-click in the Sessions list) ----------
        Rectangle {
            Layout.fillWidth: true
            Layout.preferredHeight: 1
            Layout.topMargin: 8
            Layout.bottomMargin: 4
            color: "#1BFFFFFF"
        }

        Text {
            text: "SESSION GROUPS"
            font.family: "JetBrainsMono Nerd Font"
            font.pixelSize: 10
            font.weight: Font.Medium
            font.letterSpacing: 0.6
            color: "#9E9388"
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
                color: "#0DFFFFFF"
                border.width: 1
                border.color: gName.activeFocus ? "#68E2774A" : "transparent"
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
                        color: "#EFE6DC"
                        selectionColor: "#80E2774A"
                        clip: true
                        onEditingFinished: if (text.trim() !== "" && text !== gRow.modelData.name) pane.store.renameGroup(gRow.modelData.id, text)
                        Keys.onEscapePressed: { text = gRow.modelData.name; focus = false; }
                    }
                    Text {
                        text: gRow.modelData.sessionIds.length
                        font.family: "JetBrainsMono Nerd Font"
                        font.pixelSize: 10
                        color: "#8E8379"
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
                            color: gBtnMa.containsMouse && gBtn.modelData.on ? "#32FFFFFF" : "transparent"
                            Text {
                                anchors.centerIn: parent
                                text: gBtn.modelData.glyph
                                font.pixelSize: gBtn.modelData.act === "del" ? 9 : 12
                                color: !gBtn.modelData.on ? "#3E3731" : (gBtnMa.containsMouse ? "#FAF4EC" : "#8E8379")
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
                color: "#0DFFFFFF"
                border.width: 1
                border.color: groupInput.activeFocus ? "#68E2774A" : "#22FFFFFF"
                TextInput {
                    id: groupInput
                    anchors.fill: parent
                    anchors.leftMargin: 10
                    anchors.rightMargin: 10
                    verticalAlignment: TextInput.AlignVCenter
                    font.family: "Google Sans"
                    font.pixelSize: 12
                    color: "#EFE6DC"
                    selectionColor: "#80E2774A"
                    clip: true
                    onAccepted: { pane.store.createGroup(text, ""); text = ""; }
                    Text {
                        visible: groupInput.text === "" && !groupInput.activeFocus
                        anchors.verticalCenter: parent.verticalCenter
                        text: "New group name"
                        font: groupInput.font
                        color: "#5E554D"
                    }
                }
            }
            Rectangle {
                Layout.preferredWidth: addGroupLbl.implicitWidth + 18
                Layout.preferredHeight: 30
                radius: 8
                color: addGroupMa.containsMouse ? "#E2774A" : "#1CFFFFFF"
                Text {
                    id: addGroupLbl
                    anchors.centerIn: parent
                    text: "Add"
                    font.family: "Google Sans"
                    font.pixelSize: 11
                    font.weight: Font.DemiBold
                    color: addGroupMa.containsMouse ? "#150D09" : "#E6DCD2"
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
                color: importMa.containsMouse ? "#28E2774A" : "#14FFFFFF"
                border.width: 1
                border.color: importMa.containsMouse ? "#68E2774A" : "#22FFFFFF"
                Text {
                    id: importLbl
                    anchors.centerIn: parent
                    text: "Import from VS Code"
                    font.family: "Google Sans"
                    font.pixelSize: 11
                    font.weight: Font.Medium
                    color: "#EFE6DC"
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
                color: "#9E9388"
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
            color: "#1BFFFFFF"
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
                color: "#9E9388"
            }

            Item { Layout.fillWidth: true }

            Text {
                text: pane.updater && pane.updater.localVersion ? ("v" + pane.updater.localVersion) : ""
                font.family: "JetBrainsMono Nerd Font"
                font.pixelSize: 10
                color: pane.updater && pane.updater.updateAvailable ? "#FFAA7A" : "#8E8379"
            }
        }

        Rectangle {
            id: updateCard
            visible: pane.updater !== null
            Layout.fillWidth: true
            Layout.preferredHeight: updateCol.implicitHeight + 20
            radius: 10
            color: "#0DFFFFFF"
            border.width: 1
            border.color: {
                if (!pane.updater) return "transparent";
                if (pane.updater.restartNeeded) return "#557DD18A";
                if (pane.updater.updateAvailable) return "#58E2774A";
                return "#18FFFFFF";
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
                            if (!pane.updater) return "#F4EDE5";
                            if (pane.updater.lastError !== "") return "#F28B82";
                            if (pane.updater.restartNeeded) return "#7DD18A";
                            if (pane.updater.updateAvailable) return "#FFD7BE";
                            return "#F4EDE5";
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
                        color: "#8E8379"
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
                        color: checkMa.containsMouse && !updateCard.busy ? "#20FFFFFF" : "#12FFFFFF"
                        border.width: 1
                        border.color: checkMa.containsMouse && !updateCard.busy ? "#32FFFFFF" : "#1EFFFFFF"
                        Behavior on color { ColorAnimation { duration: 140 } }

                        Text {
                            anchors.centerIn: parent
                            text: pane.updater && pane.updater.checking ? "…" : "Check"
                            font.family: "Google Sans"
                            font.pixelSize: 12
                            font.weight: Font.Medium
                            color: "#D8CEC4"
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
                                return updMa.containsMouse ? "#387DD18A" : "#227DD18A";
                            if (updateCard.hasUpdate)
                                return updMa.containsMouse ? "#F08558" : "#E2774A";
                            return updMa.containsMouse && !updateCard.busy ? "#2CE2774A" : "#1AE2774A";
                        }
                        border.width: 1
                        border.color: {
                            if (updateCard.needsRestart) return "#707DD18A";
                            if (updateCard.hasUpdate) return "#FFAA7A";
                            return "#44E2774A";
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
                            color: updateCard.hasUpdate ? "#150D09" : (updateCard.needsRestart ? "#B9F0C0" : "#FFD7BE")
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
