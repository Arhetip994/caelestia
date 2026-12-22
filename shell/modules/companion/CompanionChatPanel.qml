pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Quickshell
import Caelestia.Config
import Caelestia.Services
import qs.components
import qs.components.controls
import qs.services
import qs.modules.nexus

// Full interactive Sidebar tab for the Desktop Companion & AI Brain.
// Shares live conversation history and settings with the floating CompanionPet.
Item {
    id: root

    readonly property bool busy: brain.busy

    ServiceRef {
        service: root.visible ? Cpu : null
    }

    ServiceRef {
        service: root.visible ? Memory : null
    }

    CompanionBrain {
        id: brain

        onReplied: {
            headerAvatar.triggerJoy();
            Qt.callLater(() => chatList.positionViewAtEnd());
        }
    }

    ColumnLayout {
        anchors.fill: parent
        anchors.margins: Tokens.padding.medium
        spacing: Tokens.spacing.medium

        // Header card with live animated companion avatar + quick controls
        StyledRect {
            Layout.fillWidth: true
            implicitHeight: headerRow.implicitHeight + Tokens.padding.medium * 2
            radius: Tokens.rounding.large
            color: Colours.tPalette.m3surfaceContainer

            RowLayout {
                id: headerRow

                anchors.fill: parent
                anchors.margins: Tokens.padding.medium
                spacing: Tokens.spacing.medium

                Rectangle {
                    Layout.preferredWidth: 54
                    Layout.preferredHeight: 54
                    radius: Tokens.rounding.medium
                    color: Qt.rgba(0.04, 0.05, 0.075, 0.85)
                    border.width: 1
                    border.color: Qt.alpha(Colours.palette.m3primary, 0.32)

                    CompanionAvatar {
                        id: headerAvatar

                        anchors.centerIn: parent
                        modelId: CompanionStore.model
                        playing: root.visible
                        audioLevel: 0.18
                        cpuLevel: Math.max(0, Math.min(1, Cpu.percentage ?? 0))
                        thinking: brain.busy
                        uiScale: 0.72
                    }

                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            CompanionStore.cycleModel();
                            headerAvatar.triggerJoy();
                        }
                    }
                }

                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 2

                    StyledText {
                        Layout.fillWidth: true
                        elide: Text.ElideRight
                        text: CompanionStore.modelLabel(CompanionStore.model)
                        font: Tokens.font.title.small
                        color: Colours.palette.m3onSurface
                    }

                    StyledText {
                        Layout.fillWidth: true
                        elide: Text.ElideRight
                        text: CompanionStore.aiReady
                            ? qsTr("%1 · %2").arg(CompanionStore.providerInfo(CompanionStore.aiProvider).label).arg(CompanionStore.aiModel)
                            : qsTr("Локальный режим · Настрой ИИ в Nexus")
                        font: Tokens.font.label.small
                        color: CompanionStore.aiReady ? Colours.palette.m3primary : Colours.palette.m3onSurfaceVariant
                    }
                }

                // Settings button -> opens Nexus directly on Companion & AI page
                Rectangle {
                    Layout.preferredWidth: 32
                    Layout.preferredHeight: 32
                    radius: Tokens.rounding.full
                    color: settingsMa.containsMouse ? Colours.tPalette.m3surfaceContainerHighest : Colours.tPalette.m3surfaceContainerHigh

                    MaterialIcon {
                        anchors.centerIn: parent
                        text: "tune"
                        color: Colours.palette.m3onSurfaceVariant
                        fontStyle: Tokens.font.icon.small
                    }

                    MouseArea {
                        id: settingsMa
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: WindowFactory.create(null, { initialPageIdx: "utilities", initialSubPage: "ai" })
                    }
                }

                // Clear history button
                Rectangle {
                    visible: CompanionStore.chatHistory.length > 0
                    Layout.preferredWidth: 32
                    Layout.preferredHeight: 32
                    radius: Tokens.rounding.full
                    color: clearMa.containsMouse ? Colours.tPalette.m3surfaceContainerHighest : Colours.tPalette.m3surfaceContainerHigh

                    MaterialIcon {
                        anchors.centerIn: parent
                        text: "delete_sweep"
                        color: Colours.palette.m3onSurfaceVariant
                        fontStyle: Tokens.font.icon.small
                    }

                    MouseArea {
                        id: clearMa
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: CompanionStore.clearHistory()
                    }
                }
            }
        }

        // Quick action chips row
        Flow {
            Layout.fillWidth: true
            spacing: Tokens.spacing.small

            Repeater {
                model: [
                    { id: "qr", icon: "qr_code_scanner", label: qsTr("Скан QR") },
                    { id: "screenshot", icon: "screenshot_region", label: qsTr("Скриншот") },
                    { id: "wall", icon: "wallpaper", label: qsTr("Обои") },
                    { id: "stats", icon: "monitoring", label: qsTr("Статус") },
                    { id: "play", icon: "music_note", label: qsTr("Плей/Пауза") },
                    { id: "model", icon: "autorenew", label: qsTr("Облик") }
                ]

                delegate: Rectangle {
                    id: qChip

                    required property var modelData

                    width: chipRow.implicitWidth + 18
                    height: 30
                    radius: Tokens.rounding.full
                    color: qChipMa.containsMouse ? Colours.tPalette.m3primaryContainer : Colours.tPalette.m3surfaceContainer

                    RowLayout {
                        id: chipRow
                        anchors.centerIn: parent
                        spacing: 5

                        MaterialIcon {
                            text: qChip.modelData.icon
                            color: qChipMa.containsMouse ? Colours.palette.m3onPrimaryContainer : Colours.palette.m3primary
                            fontStyle: Tokens.font.icon.small
                            fontScale: 0.85
                        }

                        StyledText {
                            text: qChip.modelData.label
                            font: Tokens.font.label.small
                            color: qChipMa.containsMouse ? Colours.palette.m3onPrimaryContainer : Colours.palette.m3onSurface
                        }
                    }

                    MouseArea {
                        id: qChipMa
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            const res = brain.executeAction(qChip.modelData.id);
                            if (res) {
                                CompanionStore.pushMessage("assistant", res);
                                headerAvatar.triggerJoy();
                                Qt.callLater(() => chatList.positionViewAtEnd());
                            }
                        }
                    }
                }
            }
        }

        // Chat transcript area
        Item {
            Layout.fillWidth: true
            Layout.fillHeight: true

            ListView {
                id: chatList

                anchors.fill: parent
                clip: true
                spacing: Tokens.spacing.small
                model: CompanionStore.chatHistory

                onCountChanged: Qt.callLater(() => positionViewAtEnd())

                delegate: Item {
                    id: msgWrap

                    required property var modelData
                    readonly property bool isUser: modelData.role === "user"

                    width: chatList.width
                    height: bubble.implicitHeight

                    StyledRect {
                        id: bubble

                        anchors.right: msgWrap.isUser ? parent.right : undefined
                        anchors.left: msgWrap.isUser ? undefined : parent.left
                        width: Math.min(parent.width * 0.86, Math.max(88, msgCol.implicitWidth + Tokens.padding.medium * 2))
                        implicitHeight: msgCol.implicitHeight + Tokens.padding.small * 2 + 4
                        radius: Tokens.rounding.medium
                        color: msgWrap.isUser ? Colours.tPalette.m3primaryContainer : Colours.tPalette.m3surfaceContainer

                        ColumnLayout {
                            id: msgCol

                            anchors.fill: parent
                            anchors.margins: Tokens.padding.small + 2
                            spacing: 3

                            StyledText {
                                Layout.fillWidth: true
                                wrapMode: Text.WordWrap
                                text: msgWrap.modelData.text
                                font: Tokens.font.body.small
                                color: msgWrap.isUser ? Colours.palette.m3onPrimaryContainer : Colours.palette.m3onSurface
                            }

                            StyledText {
                                Layout.alignment: msgWrap.isUser ? Qt.AlignRight : Qt.AlignLeft
                                text: msgWrap.modelData.time || ""
                                font: Tokens.font.label.small
                                color: msgWrap.isUser ? Qt.alpha(Colours.palette.m3onPrimaryContainer, 0.65) : Colours.palette.m3onSurfaceVariant
                            }
                        }
                    }
                }
            }

            // Friendly empty state when no messages yet
            ColumnLayout {
                anchors.centerIn: parent
                width: parent.width - 32
                spacing: Tokens.spacing.small
                visible: CompanionStore.chatHistory.length === 0

                StyledText {
                    Layout.fillWidth: true
                    horizontalAlignment: Text.AlignHCenter
                    wrapMode: Text.WordWrap
                    text: brain.contextualGreeting()
                    font: Tokens.font.title.small
                    color: Colours.palette.m3onSurface
                }

                StyledText {
                    Layout.fillWidth: true
                    horizontalAlignment: Text.AlignHCenter
                    wrapMode: Text.WordWrap
                    text: CompanionStore.aiReady
                        ? qsTr("Напиши любой вопрос или попроси выполнить действие — например, сменить обои или отсканировать QR.")
                        : qsTr("Нажми любую быструю кнопку выше или добавь API-ключ в настройках (кнопка шестерёнки справа), чтобы подключить живой ИИ.")
                    font: Tokens.font.body.small
                    color: Colours.palette.m3onSurfaceVariant
                }
            }
        }

        // Thinking indicator
        StyledText {
            visible: brain.busy
            Layout.fillWidth: true
            text: qsTr("Компаньон думает...")
            font: Tokens.font.label.small
            color: Colours.palette.m3primary
        }

        // Input bar
        StyledRect {
            Layout.fillWidth: true
            implicitHeight: 44
            radius: Tokens.rounding.large
            color: Colours.tPalette.m3surfaceContainer
            border.width: 1
            border.color: chatInput.activeFocus ? Colours.palette.m3primary : Colours.tPalette.m3outlineVariant

            RowLayout {
                anchors.fill: parent
                anchors.leftMargin: Tokens.padding.medium
                anchors.rightMargin: 6
                spacing: Tokens.spacing.small

                TextInput {
                    id: chatInput

                    Layout.fillWidth: true
                    color: Colours.palette.m3onSurface
                    selectionColor: Colours.palette.m3primary
                    font: Tokens.font.body.small
                    clip: true

                    Text {
                        anchors.fill: parent
                        verticalAlignment: Text.AlignVCenter
                        visible: !chatInput.text && !chatInput.activeFocus
                        text: CompanionStore.aiReady
                            ? qsTr("Напиши компаньону...")
                            : qsTr("Введи команду (/qr, /wall, /stats)...")
                        color: Colours.palette.m3onSurfaceVariant
                        font: Tokens.font.body.small
                        elide: Text.ElideRight
                    }

                    Keys.onReturnPressed: {
                        const q = chatInput.text;
                        chatInput.text = "";
                        brain.submitPrompt(q);
                    }
                }

                Rectangle {
                    Layout.preferredWidth: 32
                    Layout.preferredHeight: 32
                    radius: Tokens.rounding.full
                    color: sendBtnMa.containsMouse ? Colours.palette.m3primary : Colours.tPalette.m3primaryContainer

                    MaterialIcon {
                        anchors.centerIn: parent
                        text: "arrow_upward"
                        color: sendBtnMa.containsMouse ? Colours.palette.m3onPrimary : Colours.palette.m3onPrimaryContainer
                        fontStyle: Tokens.font.icon.small
                    }

                    MouseArea {
                        id: sendBtnMa
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            const q = chatInput.text;
                            chatInput.text = "";
                            brain.submitPrompt(q);
                        }
                    }
                }
            }
        }
    }
}
