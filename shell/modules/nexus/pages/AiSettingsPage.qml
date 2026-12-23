pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import Caelestia.Config
import qs.components
import qs.components.controls
import qs.services
import qs.modules.nexus.common
import qs.modules.companion

// Dedicated Nexus page for the Desktop Companion & Cloud AI Brain.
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
    property bool testingConnection: false
    property string testStatusText: ""
    property bool testStatusOk: false
    property string selectedOcProvider: "favorites"
    property string modelSearchQuery: ""

    readonly property var opencodeProviders: {
        const set = {};
        const out = ["favorites", "all"];
        for (let i = 0; i < CompanionStore.opencodeModels.length; i++) {
            const p = CompanionStore.opencodeModels[i].split("/")[0];
            if (p && !set[p]) {
                set[p] = true;
                out.push(p);
            }
        }
        return out;
    }

    readonly property var filteredOpencodeModels: {
        const q = root.modelSearchQuery.trim().toLowerCase();
        const all = CompanionStore.opencodeModels;
        let base = all;
        if (q.length > 0) {
            base = all.filter(m => m.toLowerCase().indexOf(q) !== -1);
        } else if (root.selectedOcProvider === "favorites") {
            base = CompanionStore.favoriteModels.length > 0 ? CompanionStore.favoriteModels : all.slice(0, 12);
        } else if (root.selectedOcProvider !== "all") {
            base = all.filter(m => m.startsWith(root.selectedOcProvider + "/"));
        }
        return base.slice(0, 24);
    }

    Component.onCompleted: {
        if (CompanionStore.opencodeModels.length === 0)
            CompanionStore.refreshOpencodeModels();
    }

    // Declared as property (PageBase disallows direct non-visual children)
    property Process testProc: Process {
        property string out: ""

        stdout: SplitParser {
            onRead: line => {
                root.testProc.out += line;
            }
        }

        onRunningChanged: {
            if (!running) {
                root.testingConnection = false;
                const raw = (root.testProc.out || "").trim();
                root.testProc.out = "";
                try {
                    const res = JSON.parse(raw);
                    if (res.ok) {
                        root.testStatusOk = true;
                        root.testStatusText = qsTr("Связь отличная! Ответ «%1» за %2 мс").arg(res.reply || "OK").arg(res.ms || 0);
                    } else {
                        root.testStatusOk = false;
                        root.testStatusText = res.error || qsTr("Ошибка подключения");
                    }
                } catch (e) {
                    root.testStatusOk = false;
                    root.testStatusText = raw || qsTr("Не удалось проверить подключение");
                }
            }
        }
    }

    function runConnectionTest(): void {
        if (root.testingConnection)
            return;
        root.testingConnection = true;
        root.testStatusText = qsTr("Проверяю подключение к %1...").arg(CompanionStore.providerInfo(CompanionStore.aiProvider).label);
        root.testStatusOk = false;

        const reqObj = {
            mode: "test",
            provider: CompanionStore.aiProvider || "gemini",
            model: CompanionStore.aiModel || "gemini-2.5-flash",
            apiKey: (CompanionStore.aiApiKey || "").trim(),
            endpoint: (CompanionStore.aiEndpoint || "").trim()
        };
        const reqB64 = Qt.btoa(unescape(encodeURIComponent(JSON.stringify(reqObj))));
        const scriptPath = Quickshell.shellPath("scripts/companion_ai.py");
        root.testProc.out = "";
        root.testProc.command = [
            "bash", "-c",
            `printf '%s' '${reqB64}' | base64 -d | python3 -u '${scriptPath}'`
        ];
        root.testProc.running = true;
    }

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
                        mood: root.testingConnection ? "thinking" : "normal"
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
                        text: CompanionStore.petName + " · " + CompanionStore.modelLabel(CompanionStore.model)
                        font: Tokens.font.title.medium
                        color: Colours.palette.m3onSurface
                    }

                    StyledText {
                        Layout.fillWidth: true
                        wrapMode: Text.WordWrap
                        text: CompanionStore.aiReady
                            ? qsTr("Облачный ИИ активен: %1 (%2)").arg(CompanionStore.providerInfo(CompanionStore.aiProvider).label).arg(CompanionStore.aiModel)
                            : qsTr("Локальный режим (быстрые команды + QR). Укажи API-ключ ниже для стриминга, Vision и агентских действий.")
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
            text: qsTr("Имя и характер")
        }

        ConnectedRect {
            first: true
            last: true
            Layout.fillWidth: true
            implicitHeight: nameRow.implicitHeight + Tokens.padding.medium * 2

            RowLayout {
                id: nameRow

                anchors.fill: parent
                anchors.margins: Tokens.padding.medium
                anchors.leftMargin: Tokens.padding.largeIncreased
                anchors.rightMargin: Tokens.padding.largeIncreased
                spacing: Tokens.spacing.medium

                StyledText {
                    Layout.preferredWidth: 130
                    text: qsTr("Имя компаньона")
                    font: Tokens.font.body.small
                    color: Colours.palette.m3onSurface
                }

                StyledTextField {
                    type: StyledTextField.Boxed
                    Layout.fillWidth: true
                    horizontalAlignment: TextInput.AlignLeft
                    text: CompanionStore.petName
                    placeholderText: text.length === 0 ? qsTr("Антигравити") : ""
                    onEditingFinished: CompanionStore.setPetName(text)
                }
            }
        }

        Repeater {
            model: CompanionStore.personaPresets
            delegate: RowButton {
                required property var modelData
                required property int index

                Layout.fillWidth: true
                first: index === 0
                last: index === CompanionStore.personaPresets.length - 1
                icon: modelData.icon
                text: modelData.label
                subtext: modelData.prompt
                trailingIcon: CompanionStore.personaPreset === modelData.id ? "check" : ""
                onClicked: CompanionStore.setPersonaPreset(modelData.id)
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
            text: qsTr("Автономные микро-реакции")
            subtext: qsTr("Короткие реакции на смену трека, высокий CPU и мягкий сон при простое")
            enabled: CompanionStore.enabled
            checked: CompanionStore.autonomousReactions
            onToggled: {
                CompanionStore.autonomousReactions = checked;
                CompanionStore.save();
            }
        }

        ToggleRow {
            Layout.fillWidth: true
            text: qsTr("Свободная прогулка по рабочему столу")
            subtext: qsTr("Компаньон сам ходит вдоль нижнего края, осматривается, прыгает и парит")
            enabled: CompanionStore.enabled
            checked: CompanionStore.roamingEnabled
            onToggled: {
                CompanionStore.roamingEnabled = checked;
                CompanionStore.save();
            }
        }

        ToggleRow {
            Layout.fillWidth: true
            text: qsTr("Озвучивать ответы голосом (TTS)")
            subtext: qsTr("Живой нейроголос (edge-tts) — компаньон отвечает вслух")
            enabled: CompanionStore.enabled
            checked: CompanionStore.ttsEnabled
            onToggled: {
                CompanionStore.ttsEnabled = checked;
                CompanionStore.save();
            }
        }

        RowButton {
            Layout.fillWidth: true
            visible: CompanionStore.ttsEnabled
            icon: "record_voice_over"
            text: qsTr("Голос озвучки")
            subtext: CompanionStore.ttsVoice === "ru-RU-SvetlanaNeural"
                ? qsTr("Светлана (женский, мягкий) — нажми, чтобы сменить")
                : qsTr("Дмитрий (мужской, спокойный) — нажми, чтобы сменить")
            onClicked: {
                CompanionStore.ttsVoice = CompanionStore.ttsVoice === "ru-RU-SvetlanaNeural"
                    ? "ru-RU-DmitryNeural"
                    : "ru-RU-SvetlanaNeural";
                CompanionStore.save();
            }
        }

        RowButton {
            Layout.fillWidth: true
            visible: CompanionStore.ttsEnabled
            icon: "volume_up"
            text: qsTr("Проверить голос")
            subtext: qsTr("Озвучить тестовую фразу прямо сейчас")
            onClicked: {
                Quickshell.execDetached([
                    "python3",
                    Quickshell.shellPath("scripts/companion_tts.py"),
                    qsTr("Привет! Я %1, мой голос работает отлично.").arg(CompanionStore.petName),
                    CompanionStore.ttsVoice || "ru-RU-DmitryNeural"
                ]);
            }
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
            text: qsTr("Облачный провайдер ИИ")
        }

        Repeater {
            model: CompanionStore.availableProviders
            delegate: RowButton {
                required property var modelData
                required property int index

                Layout.fillWidth: true
                first: index === 0
                last: index === CompanionStore.availableProviders.length - 1
                icon: modelData.id === "opencode" ? "terminal" : "auto_awesome"
                text: modelData.label
                subtext: modelData.id === "opencode"
                    ? qsTr("Использует твои модели и инструменты OpenCode CLI (без отдельного ключа)")
                    : qsTr("Модель по умолчанию: %1").arg(modelData.defaultModel)
                trailingIcon: CompanionStore.aiProvider === modelData.id ? "check" : ""
                onClicked: CompanionStore.setProvider(modelData.id)
            }
        }

        SectionHeader {
            text: qsTr("Подключение и API-ключ")
        }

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
                    Layout.preferredWidth: 130
                    text: qsTr("Модель")
                    font: Tokens.font.body.small
                    color: Colours.palette.m3onSurface
                }

                StyledTextField {
                    type: StyledTextField.Boxed
                    Layout.fillWidth: true
                    horizontalAlignment: TextInput.AlignLeft
                    text: CompanionStore.aiModel
                    placeholderText: text.length === 0 ? CompanionStore.providerInfo(CompanionStore.aiProvider).defaultModel : ""
                    onEditingFinished: {
                        CompanionStore.selectAiModel(text.trim() || CompanionStore.providerInfo(CompanionStore.aiProvider).defaultModel);
                    }
                }
            }
        }

        // Visual searchable OpenCode Model Picker (provider chips + search + favorites)
        ConnectedRect {
            visible: CompanionStore.aiProvider === "opencode"
            Layout.fillWidth: true
            implicitHeight: ocPickerCol.implicitHeight + Tokens.padding.medium * 2

            ColumnLayout {
                id: ocPickerCol

                anchors.fill: parent
                anchors.margins: Tokens.padding.medium
                anchors.leftMargin: Tokens.padding.largeIncreased
                anchors.rightMargin: Tokens.padding.largeIncreased
                spacing: Tokens.spacing.small

                RowLayout {
                    Layout.fillWidth: true
                    spacing: Tokens.spacing.small

                    StyledTextField {
                        type: StyledTextField.Boxed
                        Layout.fillWidth: true
                        horizontalAlignment: TextInput.AlignLeft
                        text: root.modelSearchQuery
                        placeholderText: text.length === 0 ? qsTr("Быстрый поиск среди %1 моделей OpenCode...").arg(CompanionStore.opencodeModels.length) : ""
                        onTextChanged: root.modelSearchQuery = text
                    }

                    Rectangle {
                        Layout.preferredWidth: 34
                        Layout.preferredHeight: 34
                        radius: Tokens.rounding.small
                        color: ocRefreshMa.containsMouse ? Colours.palette.m3surfaceContainerHigh : Colours.palette.m3surfaceContainer

                        MaterialIcon {
                            anchors.centerIn: parent
                            text: CompanionStore.opencodeModelsLoading ? "hourglass_top" : "refresh"
                            color: Colours.palette.m3onSurfaceVariant
                            fontStyle: Tokens.font.icon.small
                        }

                        MouseArea {
                            id: ocRefreshMa
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: CompanionStore.refreshOpencodeModels()
                        }
                    }
                }

                // Provider filter chips
                Flow {
                    Layout.fillWidth: true
                    spacing: 6

                    Repeater {
                        model: root.opencodeProviders
                        delegate: Rectangle {
                            id: provChip

                            required property string modelData
                            readonly property bool active: root.selectedOcProvider === modelData && root.modelSearchQuery.length === 0

                            width: provLabel.implicitWidth + 18
                            height: 26
                            radius: Tokens.rounding.full
                            color: provChip.active
                                ? Colours.palette.m3primary
                                : (provChipMa.containsMouse ? Colours.palette.m3surfaceContainerHighest : Colours.palette.m3surfaceContainerHigh)

                            StyledText {
                                id: provLabel
                                anchors.centerIn: parent
                                text: provChip.modelData === "favorites" ? qsTr("★ Избранные")
                                    : (provChip.modelData === "all" ? qsTr("Все") : provChip.modelData)
                                font: Tokens.font.label.small
                                color: provChip.active ? Colours.palette.m3onPrimary : Colours.palette.m3onSurface
                            }

                            MouseArea {
                                id: provChipMa
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    root.modelSearchQuery = "";
                                    root.selectedOcProvider = provChip.modelData;
                                }
                            }
                        }
                    }
                }

                // Model buttons grid (1-click select + star favorite)
                Flow {
                    Layout.fillWidth: true
                    spacing: 6

                    Repeater {
                        model: root.filteredOpencodeModels
                        delegate: Rectangle {
                            id: ocModChip

                            required property string modelData
                            readonly property bool selected: CompanionStore.aiModel === modelData
                            readonly property bool fav: CompanionStore.isFavoriteModel(modelData)

                            width: ocModRow.implicitWidth + 16
                            height: 30
                            radius: Tokens.rounding.small
                            color: ocModChip.selected
                                ? Colours.palette.m3primaryContainer
                                : (ocModMa.containsMouse ? Colours.palette.m3surfaceContainerHighest : Colours.palette.m3surfaceContainerHigh)
                            border.width: ocModChip.selected ? 1 : 0
                            border.color: Colours.palette.m3primary

                            MouseArea {
                                id: ocModMa
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: CompanionStore.selectAiModel(ocModChip.modelData)
                            }

                            RowLayout {
                                id: ocModRow
                                anchors.centerIn: parent
                                spacing: 5

                                StyledText {
                                    text: ocModChip.modelData
                                    font: Tokens.font.label.small
                                    color: ocModChip.selected ? Colours.palette.m3onPrimaryContainer : Colours.palette.m3onSurface
                                }

                                MaterialIcon {
                                    text: ocModChip.fav ? "star" : "star_outline"
                                    fill: ocModChip.fav ? 1 : 0
                                    color: ocModChip.fav ? "#fbbf24" : Colours.palette.m3onSurfaceVariant
                                    fontStyle: Tokens.font.icon.small
                                    fontScale: 0.8

                                    MouseArea {
                                        anchors.fill: parent
                                        anchors.margins: -4
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: CompanionStore.toggleFavoriteModel(ocModChip.modelData)
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }

        ConnectedRect {
            visible: CompanionStore.aiProvider !== "opencode"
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
                    Layout.preferredWidth: 130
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
                    placeholderText: text.length === 0 ? qsTr("Вставь API-ключ провайдера...") : ""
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

        ConnectedRect {
            visible: CompanionStore.aiProvider !== "opencode"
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
                    Layout.preferredWidth: 130
                    text: qsTr("URL эндпоинта")
                    font: Tokens.font.body.small
                    color: Colours.palette.m3onSurface
                }

                StyledTextField {
                    type: StyledTextField.Boxed
                    Layout.fillWidth: true
                    horizontalAlignment: TextInput.AlignLeft
                    text: CompanionStore.aiEndpoint
                    placeholderText: text.length === 0 ? (CompanionStore.providerInfo(CompanionStore.aiProvider).defaultEndpoint || qsTr("По умолчанию (авто)")) : ""
                    onEditingFinished: {
                        CompanionStore.aiEndpoint = text.trim();
                        CompanionStore.save();
                    }
                }
            }
        }

        ConnectedRect {
            visible: CompanionStore.aiProvider === "opencode"
            Layout.fillWidth: true
            implicitHeight: workdirRow.implicitHeight + Tokens.padding.medium * 2

            RowLayout {
                id: workdirRow

                anchors.fill: parent
                anchors.margins: Tokens.padding.medium
                anchors.leftMargin: Tokens.padding.largeIncreased
                anchors.rightMargin: Tokens.padding.largeIncreased
                spacing: Tokens.spacing.medium

                StyledText {
                    Layout.preferredWidth: 130
                    text: qsTr("Рабочая папка")
                    font: Tokens.font.body.small
                    color: Colours.palette.m3onSurface
                }

                StyledTextField {
                    type: StyledTextField.Boxed
                    Layout.fillWidth: true
                    horizontalAlignment: TextInput.AlignLeft
                    text: CompanionStore.opencodeWorkdir
                    placeholderText: text.length === 0 ? "~" : ""
                    onEditingFinished: {
                        CompanionStore.opencodeWorkdir = text.trim() || "~";
                        CompanionStore.save();
                    }
                }
            }
        }

        ToggleRow {
            visible: CompanionStore.aiProvider === "opencode"
            Layout.fillWidth: true
            text: qsTr("Авто-подтверждение инструментов OpenCode (--auto)")
            subtext: qsTr("Позволяет OpenCode сразу читать/править файлы и выполнять команды без ручного апрува")
            checked: CompanionStore.opencodeAutoApprove
            onToggled: {
                CompanionStore.opencodeAutoApprove = checked;
                CompanionStore.save();
            }
        }

        ConnectedRect {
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
                    text: qsTr("Свой системный промпт (редактируемый)")
                    font: Tokens.font.body.small
                    color: Colours.palette.m3onSurface
                }

                StyledTextField {
                    type: StyledTextField.Boxed
                    Layout.fillWidth: true
                    horizontalAlignment: TextInput.AlignLeft
                    text: CompanionStore.aiSystemPrompt
                    placeholderText: text.length === 0 ? qsTr("Опиши стиль общения компаньона...") : ""
                    onEditingFinished: {
                        CompanionStore.aiSystemPrompt = text.trim();
                        CompanionStore.save();
                    }
                }
            }
        }

        RowButton {
            Layout.fillWidth: true
            last: true
            icon: root.testingConnection ? "hourglass_top" : (root.testStatusOk ? "check_circle" : "wifi_tethering")
            text: root.testingConnection ? qsTr("Проверяю связь...") : qsTr("Проверить связь с ИИ")
            subtext: root.testStatusText || qsTr("Отправит короткий тестовый запрос и покажет задержку в мс")
            onClicked: root.runConnectionTest()
        }

        RowButton {
            Layout.fillWidth: true
            Layout.topMargin: Tokens.spacing.small
            first: true
            last: true
            icon: "delete_sweep"
            text: qsTr("Очистить историю чата компаньона")
            subtext: qsTr("Сохранено на диске: %1 сообщ.").arg(CompanionStore.chatHistory.length)
            onClicked: CompanionStore.clearHistory()
        }
    }
}
