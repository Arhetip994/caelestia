pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Quickshell
import Caelestia.Config
import qs.components
import qs.components.controls
import qs.services
import qs.modules.nexus.common
import qs.modules.companion

// Dedicated Nexus page for the Desktop Companion & AI Brain
// (replaces the legacy multi-provider AI settings page).
PageBase {
    id: root

    title: qsTr("Компаньон и ИИ")

    readonly property var displays: {
        const list = [];
        for (const s of Quickshell.screens) {
            if (s && s.name && list.indexOf(s.name) === -1)
                list.push(s.name);
        }
        return list;
    }

    property bool showApiKey: false

    ColumnLayout {
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.top: parent.top
        width: root.cappedWidth
        spacing: Tokens.spacing.extraSmall / 2

        // Live animated preview card
        ConnectedRect {
            first: true
            last: true
            Layout.fillWidth: true
            implicitHeight: previewRow.implicitHeight + Tokens.padding.large * 2

            RowLayout {
                id: previewRow

                anchors.fill: parent
                anchors.margins: Tokens.padding.large
                spacing: Tokens.spacing.large

                Rectangle {
                    Layout.preferredWidth: 92
                    Layout.preferredHeight: 92
                    radius: Tokens.rounding.large
                    color: Qt.rgba(0.04, 0.05, 0.075, 0.85)
                    border.width: 1
                    border.color: Qt.alpha(Colours.palette.m3primary, 0.35)

                    CompanionAvatar {
                        id: previewAvatar

                        anchors.centerIn: parent
                        modelId: CompanionStore.model
                        playing: true
                        audioLevel: 0.25
                        cpuLevel: 0.2
                        uiScale: 1.05
                    }

                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            CompanionStore.cycleModel();
                            previewAvatar.triggerJoy();
                        }
                    }
                }

                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 4

                    StyledText {
                        Layout.fillWidth: true
                        text: CompanionStore.modelLabel(CompanionStore.model)
                        font: Tokens.font.title.medium
                        color: Colours.palette.m3onSurface
                    }

                    StyledText {
                        Layout.fillWidth: true
                        wrapMode: Text.WordWrap
                        text: CompanionStore.aiReady
                            ? qsTr("ИИ-мозг подключён: %1 (%2)").arg(CompanionStore.providerInfo(CompanionStore.aiProvider).label).arg(CompanionStore.aiModel)
                            : qsTr("Локальный режим (быстрые команды + QR). Укажи API-ключ ниже для живого ИИ-общения.")
                        font: NexusStyle.secondaryFont
                        color: CompanionStore.aiReady ? Colours.palette.m3primary : Colours.palette.m3onSurfaceVariant
                    }

                    StyledText {
                        Layout.fillWidth: true
                        wrapMode: Text.WordWrap
                        text: qsTr("Клик по превью или ПКМ по питомцу на рабочем столе переключает облик.")
                        font: NexusStyle.secondaryFont
                        color: Colours.palette.m3onSurfaceVariant
                    }
                }
            }
        }

        SectionHeader {
            text: qsTr("Облик компаньона")
        }

        Repeater {
            model: CompanionStore.availableModels
            delegate: RowButton {
                required property var modelData
                required property int index

                Layout.fillWidth: true
                first: index === 0
                last: index === CompanionStore.availableModels.length - 1
                icon: modelData.icon
                text: modelData.label
                subtext: modelData.sub
                trailingIcon: CompanionStore.model === modelData.id ? "check" : ""
                onClicked: {
                    CompanionStore.setModel(modelData.id);
                    previewAvatar.triggerJoy();
                }
            }
        }

        SectionHeader {
            text: qsTr("Поведение на рабочем столе")
        }

        ToggleRow {
            Layout.fillWidth: true
            first: true
            text: qsTr("Показывать компаньона на рабочем столе")
            subtext: qsTr("Плавающий анимированный питомец поверх окон с перетаскиванием и быстрыми действиями")
            checked: CompanionStore.enabled
            onToggled: CompanionStore.setEnabled(checked)
        }

        ToggleRow {
            Layout.fillWidth: true
            text: qsTr("Реакция на музыку")
            subtext: qsTr("Пульсирует и качает в такт басу из активного плеера")
            enabled: CompanionStore.enabled
            checked: CompanionStore.reactToAudio
            onToggled: {
                CompanionStore.reactToAudio = checked;
                CompanionStore.save();
            }
        }

        ToggleRow {
            Layout.fillWidth: true
            text: qsTr("Реакция на нагрузку CPU")
            subtext: qsTr("Ускоряет анимацию при высокой загрузке процессора")
            enabled: CompanionStore.enabled
            checked: CompanionStore.reactToCpu
            onToggled: {
                CompanionStore.reactToCpu = checked;
                CompanionStore.save();
            }
        }

        StepperRow {
            Layout.fillWidth: true
            label: qsTr("Размер компаньона")
            subtext: qsTr("Масштаб модельки и всплывающего облачка")
            enabled: CompanionStore.enabled
            value: CompanionStore.scale
            from: 0.75
            to: 1.5
            stepSize: 0.05
            onMoved: v => CompanionStore.setScale(v)
        }

        ToggleRow {
            Layout.fillWidth: true
            text: qsTr("Скрывать в полноэкранном режиме")
            subtext: qsTr("Прятать компаньона поверх полноэкранных окон и видео")
            enabled: CompanionStore.enabled
            checked: CompanionStore.hideInFullscreen
            onToggled: {
                CompanionStore.hideInFullscreen = checked;
                CompanionStore.save();
            }
        }

        ToggleRow {
            Layout.fillWidth: true
            last: true
            text: qsTr("Скрывать в Игровом режиме")
            subtext: qsTr("Прятать компаньона, пока включён Game Mode")
            enabled: CompanionStore.enabled
            checked: CompanionStore.hideInGameMode
            onToggled: {
                CompanionStore.hideInGameMode = checked;
                CompanionStore.save();
            }
        }

        SectionHeader {
            text: qsTr("Монитор компаньона")
        }

        RowButton {
            Layout.fillWidth: true
            first: true
            last: root.displays.length === 0
            enabled: CompanionStore.enabled
            icon: "monitor"
            text: qsTr("Следовать за активным монитором")
            trailingIcon: (!CompanionStore.screen || CompanionStore.screen === "active") ? "check" : ""
            onClicked: CompanionStore.setScreen("active")
        }

        Repeater {
            model: root.displays
            delegate: RowButton {
                required property string modelData
                required property int index

                Layout.fillWidth: true
                last: index === root.displays.length - 1
                enabled: CompanionStore.enabled
                icon: "monitor"
                text: modelData
                trailingIcon: CompanionStore.screen === modelData ? "check" : ""
                onClicked: CompanionStore.setScreen(modelData)
            }
        }

        SectionHeader {
            text: qsTr("Провайдер ИИ")
        }

        Repeater {
            model: CompanionStore.availableProviders
            delegate: RowButton {
                required property var modelData
                required property int index

                Layout.fillWidth: true
                first: index === 0
                last: index === CompanionStore.availableProviders.length - 1
                icon: modelData.id === "ollama" ? "dns" : "auto_awesome"
                text: modelData.label
                subtext: qsTr("Модель по умолчанию: %1").arg(modelData.defaultModel)
                trailingIcon: CompanionStore.aiProvider === modelData.id ? "check" : ""
                onClicked: CompanionStore.setProvider(modelData.id)
            }
        }

        SectionHeader {
            text: qsTr("Параметры подключения ИИ")
        }

        // Model name input
        ConnectedRect {
            first: true
            Layout.fillWidth: true
            implicitHeight: modelRow.implicitHeight + Tokens.padding.medium * 2

            RowLayout {
                id: modelRow

                anchors.fill: parent
                anchors.margins: Tokens.padding.medium
                anchors.leftMargin: Tokens.padding.largeIncreased
                anchors.rightMargin: Tokens.padding.largeIncreased
                spacing: Tokens.spacing.medium

                StyledText {
                    Layout.preferredWidth: 120
                    text: qsTr("Модель")
                    font: Tokens.font.body.small
                    color: Colours.palette.m3onSurface
                }

                StyledTextField {
                    type: StyledTextField.Boxed
                    Layout.fillWidth: true
                    horizontalAlignment: TextInput.AlignLeft
                    text: CompanionStore.aiModel
                    placeholderText: CompanionStore.providerInfo(CompanionStore.aiProvider).defaultModel
                    onEditingFinished: {
                        CompanionStore.aiModel = text.trim() || CompanionStore.providerInfo(CompanionStore.aiProvider).defaultModel;
                        CompanionStore.save();
                    }
                }
            }
        }

        // API key input (hidden for Ollama)
        ConnectedRect {
            visible: CompanionStore.aiProvider !== "ollama"
            Layout.fillWidth: true
            implicitHeight: keyRow.implicitHeight + Tokens.padding.medium * 2

            RowLayout {
                id: keyRow

                anchors.fill: parent
                anchors.margins: Tokens.padding.medium
                anchors.leftMargin: Tokens.padding.largeIncreased
                anchors.rightMargin: Tokens.padding.largeIncreased
                spacing: Tokens.spacing.medium

                StyledText {
                    Layout.preferredWidth: 120
                    text: qsTr("API-ключ")
                    font: Tokens.font.body.small
                    color: Colours.palette.m3onSurface
                }

                StyledTextField {
                    type: StyledTextField.Boxed
                    Layout.fillWidth: true
                    horizontalAlignment: TextInput.AlignLeft
                    echoMode: root.showApiKey ? TextInput.Normal : TextInput.Password
                    text: CompanionStore.aiApiKey
                    placeholderText: qsTr("Вставь API-ключ провайдера...")
                    onEditingFinished: {
                        CompanionStore.aiApiKey = text.trim();
                        CompanionStore.save();
                    }
                }

                Rectangle {
                    Layout.preferredWidth: 34
                    Layout.preferredHeight: 34
                    radius: Tokens.rounding.small
                    color: eyeMa.containsMouse ? Colours.palette.m3surfaceContainerHigh : Colours.palette.m3surfaceContainer

                    MaterialIcon {
                        anchors.centerIn: parent
                        text: root.showApiKey ? "visibility_off" : "visibility"
                        color: Colours.palette.m3onSurfaceVariant
                        fontStyle: Tokens.font.icon.small
                    }

                    MouseArea {
                        id: eyeMa
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: root.showApiKey = !root.showApiKey
                    }
                }
            }
        }

        // Custom endpoint URL (optional)
        ConnectedRect {
            Layout.fillWidth: true
            implicitHeight: endpointRow.implicitHeight + Tokens.padding.medium * 2

            RowLayout {
                id: endpointRow

                anchors.fill: parent
                anchors.margins: Tokens.padding.medium
                anchors.leftMargin: Tokens.padding.largeIncreased
                anchors.rightMargin: Tokens.padding.largeIncreased
                spacing: Tokens.spacing.medium

                StyledText {
                    Layout.preferredWidth: 120
                    text: qsTr("URL эндпоинта")
                    font: Tokens.font.body.small
                    color: Colours.palette.m3onSurface
                }

                StyledTextField {
                    type: StyledTextField.Boxed
                    Layout.fillWidth: true
                    horizontalAlignment: TextInput.AlignLeft
                    text: CompanionStore.aiEndpoint
                    placeholderText: CompanionStore.providerInfo(CompanionStore.aiProvider).defaultEndpoint || qsTr("По умолчанию (авто)")
                    onEditingFinished: {
                        CompanionStore.aiEndpoint = text.trim();
                        CompanionStore.save();
                    }
                }
            }
        }

        // Persona / system prompt
        ConnectedRect {
            last: true
            Layout.fillWidth: true
            implicitHeight: promptCol.implicitHeight + Tokens.padding.medium * 2

            ColumnLayout {
                id: promptCol

                anchors.fill: parent
                anchors.margins: Tokens.padding.medium
                anchors.leftMargin: Tokens.padding.largeIncreased
                anchors.rightMargin: Tokens.padding.largeIncreased
                spacing: Tokens.spacing.small

                StyledText {
                    text: qsTr("Характер компаньона (системный промпт)")
                    font: Tokens.font.body.small
                    color: Colours.palette.m3onSurface
                }

                StyledTextField {
                    type: StyledTextField.Boxed
                    Layout.fillWidth: true
                    horizontalAlignment: TextInput.AlignLeft
                    text: CompanionStore.aiSystemPrompt
                    placeholderText: qsTr("Опиши стиль общения компаньона...")
                    onEditingFinished: {
                        CompanionStore.aiSystemPrompt = text.trim();
                        CompanionStore.save();
                    }
                }
            }
        }

        RowButton {
            Layout.fillWidth: true
            Layout.topMargin: Tokens.spacing.small
            first: true
            last: true
            icon: "delete_sweep"
            text: qsTr("Очистить историю чата компаньона")
            subtext: qsTr("Сообщений в текущей сессии: %1").arg(CompanionStore.chatHistory.length)
            onClicked: CompanionStore.clearHistory()
        }
    }
}
