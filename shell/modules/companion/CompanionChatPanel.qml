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

// Full interactive Sidebar tab for the Desktop Companion & AI Agent.
// Supports live token streaming, Vision screen capture, quick actions,
// and interactive Safe Command Confirmation cards ([CMD:...]).
Item {
    id: root

    readonly property bool busy: brain.busy
    property bool modelPickerOpen: false
    property string modelSearch: ""

    readonly property var quickModelList: {
        const q = root.modelSearch.trim().toLowerCase();
        const all = CompanionStore.opencodeModels.length > 0
            ? CompanionStore.opencodeModels
            : CompanionStore.favoriteModels;
        if (q.length > 0) {
            return all.filter(m => m.toLowerCase().indexOf(q) !== -1).slice(0, 18);
        }
        // No search query: show favorites first, then recents, then first few available
        const seen = {};
        const out = [];
        function addList(arr) {
            for (let i = 0; i < arr.length; i++) {
                const m = arr[i];
                if (m && !seen[m]) {
                    seen[m] = true;
                    out.push(m);
                }
            }
        }
        addList(CompanionStore.favoriteModels);
        addList(CompanionStore.recentModels);
        if (out.length < 10)
            addList(all.slice(0, 14));
        return out.slice(0, 16);
    }

    ServiceRef {
        service: root.visible ? Cpu : null
    }

    ServiceRef {
        service: root.visible ? Memory : null
    }

    CompanionBrain {
        id: brain

        onStreamUpdated: Qt.callLater(() => chatList.positionViewAtEnd())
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
                        mood: brain.busy ? "thinking" : "normal"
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
                        text: CompanionStore.petName
                        font: Tokens.font.title.small
                        color: Colours.palette.m3onSurface
                    }

                    // Clickable model switcher pill
                    Rectangle {
                        Layout.fillWidth: true
                        implicitHeight: modelPillRow.implicitHeight + 6
                        radius: Tokens.rounding.small
                        color: modelPillMa.containsMouse ? Colours.tPalette.m3surfaceContainerHighest : "transparent"

                        RowLayout {
                            id: modelPillRow

                            anchors.fill: parent
                            anchors.leftMargin: 4
                            anchors.rightMargin: 4
                            spacing: 4

                            StyledText {
                                Layout.fillWidth: true
                                elide: Text.ElideRight
                                text: CompanionStore.aiReady
                                    ? CompanionStore.aiModel
                                    : qsTr("Локальный режим · Настрой в Nexus")
                                font: Tokens.font.label.small
                                color: CompanionStore.aiReady ? Colours.palette.m3primary : Colours.palette.m3onSurfaceVariant
                            }

                            MaterialIcon {
                                visible: CompanionStore.aiProvider === "opencode"
                                text: root.modelPickerOpen ? "expand_less" : "expand_more"
                                color: Colours.palette.m3primary
                                fontStyle: Tokens.font.icon.small
                                fontScale: 0.85
                            }
                        }

                        MouseArea {
                            id: modelPillMa
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                if (CompanionStore.aiProvider === "opencode") {
                                    root.modelPickerOpen = !root.modelPickerOpen;
                                    if (root.modelPickerOpen && CompanionStore.opencodeModels.length === 0)
                                        CompanionStore.refreshOpencodeModels();
                                } else {
                                    WindowFactory.create(null, { initialPageIdx: "utilities", initialSubPage: "ai" });
                                }
                            }
                        }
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

        // Inline 1-click OpenCode Model Switcher Drawer
        StyledRect {
            visible: root.modelPickerOpen && CompanionStore.aiProvider === "opencode"
            Layout.fillWidth: true
            implicitHeight: Math.min(240, pickerCol.implicitHeight + 18)
            radius: Tokens.rounding.large
            color: Colours.tPalette.m3surfaceContainer
            border.width: 1
            border.color: Qt.alpha(Colours.palette.m3primary, 0.35)

            ColumnLayout {
                id: pickerCol

                anchors.fill: parent
                anchors.margins: 9
                spacing: 6

                RowLayout {
                    Layout.fillWidth: true
                    spacing: 6

                    StyledRect {
                        Layout.fillWidth: true
                        implicitHeight: 30
                        radius: Tokens.rounding.small
                        color: Colours.tPalette.m3surfaceContainerHigh

                        RowLayout {
                            anchors.fill: parent
                            anchors.leftMargin: 8
                            anchors.rightMargin: 8
                            spacing: 6

                            MaterialIcon {
                                text: "search"
                                color: Colours.palette.m3onSurfaceVariant
                                fontStyle: Tokens.font.icon.small
                                fontScale: 0.82
                            }

                            TextInput {
                                id: sideModelSearch

                                Layout.fillWidth: true
                                color: Colours.palette.m3onSurface
                                font: Tokens.font.label.small
                                text: root.modelSearch
                                clip: true
                                onTextChanged: root.modelSearch = text

                                Text {
                                    anchors.fill: parent
                                    verticalAlignment: Text.AlignVCenter
                                    visible: !sideModelSearch.text && !sideModelSearch.activeFocus
                                    text: qsTr("Поиск модели (%1)...").arg(CompanionStore.opencodeModels.length || "…")
                                    color: Colours.palette.m3onSurfaceVariant
                                    font: Tokens.font.label.small
                                }
                            }
                        }
                    }

                    Rectangle {
                        Layout.preferredWidth: 30
                        Layout.preferredHeight: 30
                        radius: Tokens.rounding.small
                        color: refModMa.containsMouse ? Colours.tPalette.m3surfaceContainerHighest : Colours.tPalette.m3surfaceContainerHigh

                        MaterialIcon {
                            anchors.centerIn: parent
                            text: CompanionStore.opencodeModelsLoading ? "hourglass_top" : "refresh"
                            color: Colours.palette.m3onSurfaceVariant
                            fontStyle: Tokens.font.icon.small
                            fontScale: 0.85
                        }

                        MouseArea {
                            id: refModMa
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: CompanionStore.refreshOpencodeModels()
                        }
                    }
                }

                ListView {
                    Layout.fillWidth: true
                    Layout.preferredHeight: Math.min(176, contentHeight)
                    clip: true
                    spacing: 3
                    model: root.quickModelList

                    delegate: Rectangle {
                        id: mRow

                        required property string modelData
                        readonly property bool isSelected: CompanionStore.aiModel === modelData
                        readonly property bool isFav: CompanionStore.isFavoriteModel(modelData)

                        width: ListView.view.width
                        height: 30
                        radius: Tokens.rounding.small
                        color: mRow.isSelected
                            ? Colours.tPalette.m3primaryContainer
                            : (mRowMa.containsMouse ? Colours.tPalette.m3surfaceContainerHigh : "transparent")

                        MouseArea {
                            id: mRowMa
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                CompanionStore.selectAiModel(mRow.modelData);
                                root.modelPickerOpen = false;
                                root.modelSearch = "";
                            }
                        }

                        RowLayout {
                            anchors.fill: parent
                            anchors.leftMargin: 8
                            anchors.rightMargin: 6
                            spacing: 6

                            StyledText {
                                Layout.fillWidth: true
                                elide: Text.ElideRight
                                text: mRow.modelData
                                font: Tokens.font.label.small
                                color: mRow.isSelected ? Colours.palette.m3onPrimaryContainer : Colours.palette.m3onSurface
                            }

                            Rectangle {
                                Layout.preferredWidth: 24
                                Layout.preferredHeight: 24
                                radius: Tokens.rounding.full
                                color: starMa.containsMouse ? Qt.rgba(1, 1, 1, 0.12) : "transparent"

                                MaterialIcon {
                                    anchors.centerIn: parent
                                    text: mRow.isFav ? "star" : "star_outline"
                                    fill: mRow.isFav ? 1 : 0
                                    color: mRow.isFav ? "#fbbf24" : Colours.palette.m3onSurfaceVariant
                                    fontStyle: Tokens.font.icon.small
                                    fontScale: 0.82
                                }

                                MouseArea {
                                    id: starMa
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: CompanionStore.toggleFavoriteModel(mRow.modelData)
                                }
                            }
                        }
                    }
                }
            }
        }

        // Quick action chips row (including Vision & Translate!)
        Flow {
            Layout.fillWidth: true
            spacing: Tokens.spacing.small

            Repeater {
                model: [
                    { id: "vision", icon: "visibility", label: qsTr("Экран") },
                    { id: "pomodoro", icon: "timer", label: CompanionStore.pomodoroPhase === "idle" ? qsTr("Фокус 25м") : (qsTr("Стоп ") + CompanionStore.formatPomodoroTime()) },
                    { id: "qr", icon: "qr_code_scanner", label: qsTr("QR") },
                    { id: "translate", icon: "translate", label: qsTr("Перевод") },
                    { id: "wall", icon: "wallpaper", label: qsTr("Обои") },
                    { id: "stats", icon: "monitoring", label: qsTr("Статус") }
                ]

                delegate: Rectangle {
                    id: qChip

                    required property var modelData

                    width: chipRow.implicitWidth + 16
                    height: 29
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
                            if (qChip.modelData.id === "vision") {
                                brain.askVision(qsTr("Посмотри на мой экран и кратко расскажи, что на нём, или помоги с тем, что видишь."));
                                return;
                            }
                            if (qChip.modelData.id === "pomodoro") {
                                const act = CompanionStore.pomodoroPhase === "idle" ? "pomodoro:25" : "pomodoro_stop";
                                const resP = brain.executeAction(act);
                                if (resP) {
                                    CompanionStore.pushMessage("assistant", resP, null);
                                    headerAvatar.triggerJoy();
                                    Qt.callLater(() => chatList.positionViewAtEnd());
                                }
                                return;
                            }
                            if (qChip.modelData.id === "translate") {
                                brain.executeAction("translate");
                                return;
                            }
                            const res = brain.executeAction(qChip.modelData.id);
                            if (res) {
                                CompanionStore.pushMessage("assistant", res, null);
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
                    required property int index
                    readonly property bool isUser: modelData.role === "user"
                    readonly property bool hasCmd: Boolean(modelData.cmd && modelData.cmd.length > 0)

                    width: chatList.width
                    height: bubble.implicitHeight

                    StyledRect {
                        id: bubble

                        anchors.right: msgWrap.isUser ? parent.right : undefined
                        anchors.left: msgWrap.isUser ? undefined : parent.left
                        width: msgWrap.hasCmd
                            ? parent.width * 0.94
                            : Math.min(parent.width * 0.88, Math.max(96, msgCol.implicitWidth + Tokens.padding.medium * 2))
                        implicitHeight: msgCol.implicitHeight + Tokens.padding.small * 2 + 6
                        radius: Tokens.rounding.medium
                        color: msgWrap.isUser ? Colours.tPalette.m3primaryContainer : Colours.tPalette.m3surfaceContainer

                        ColumnLayout {
                            id: msgCol

                            anchors.fill: parent
                            anchors.margins: Tokens.padding.small + 3
                            spacing: 6

                            // Vision attachment badge
                            RowLayout {
                                visible: Boolean(msgWrap.modelData.hasImage)
                                spacing: 4

                                MaterialIcon {
                                    text: "visibility"
                                    color: Colours.palette.m3onPrimaryContainer
                                    fontStyle: Tokens.font.icon.small
                                    fontScale: 0.78
                                }

                                StyledText {
                                    text: qsTr("Снимок экрана прикреплён")
                                    font: Tokens.font.label.small
                                    color: Qt.alpha(Colours.palette.m3onPrimaryContainer, 0.8)
                                }
                            }

                            StyledText {
                                Layout.fillWidth: true
                                visible: Boolean(msgWrap.modelData.text || msgWrap.modelData.streaming)
                                wrapMode: Text.WordWrap
                                textFormat: msgWrap.isUser ? Text.PlainText : Text.MarkdownText
                                text: msgWrap.modelData.text || (msgWrap.modelData.streaming ? qsTr("Печатает...") : "")
                                font: Tokens.font.body.small
                                color: msgWrap.isUser ? Colours.palette.m3onPrimaryContainer : Colours.palette.m3onSurface
                                linkColor: Colours.palette.m3primary
                                onLinkActivated: link => Qt.openUrlExternally(link)
                            }

                            // Safe shell command confirmation card
                            StyledRect {
                                visible: msgWrap.hasCmd
                                Layout.fillWidth: true
                                implicitHeight: cmdCardCol.implicitHeight + 16
                                radius: Tokens.rounding.small
                                color: Qt.rgba(0.03, 0.04, 0.06, 0.78)
                                border.width: 1
                                border.color: Qt.alpha(Colours.palette.m3primary, 0.35)

                                ColumnLayout {
                                    id: cmdCardCol

                                    anchors.fill: parent
                                    anchors.margins: 8
                                    spacing: 6

                                    RowLayout {
                                        Layout.fillWidth: true
                                        spacing: 6

                                        MaterialIcon {
                                            text: "terminal"
                                            color: Colours.palette.m3primary
                                            fontStyle: Tokens.font.icon.small
                                            fontScale: 0.85
                                        }

                                        StyledText {
                                            Layout.fillWidth: true
                                            wrapMode: Text.WrapAnywhere
                                            text: msgWrap.modelData.cmd || ""
                                            font.family: "monospace"
                                            font.pixelSize: 11
                                            color: "#e2e8f0"
                                        }
                                    }

                                    RowLayout {
                                        visible: msgWrap.modelData.cmdStatus === "pending"
                                        Layout.fillWidth: true
                                        spacing: 6

                                        Rectangle {
                                            Layout.fillWidth: true
                                            Layout.preferredHeight: 28
                                            radius: Tokens.rounding.small
                                            color: runCmdMa.containsMouse ? Qt.lighter(Colours.palette.m3primary, 1.08) : Colours.palette.m3primary

                                            StyledText {
                                                anchors.centerIn: parent
                                                text: qsTr("Выполнить")
                                                font.pixelSize: 12
                                                font.weight: Font.Bold
                                                color: Colours.palette.m3onPrimary
                                            }

                                            MouseArea {
                                                id: runCmdMa
                                                anchors.fill: parent
                                                hoverEnabled: true
                                                cursorShape: Qt.PointingHandCursor
                                                onClicked: brain.runConfirmedCommand(msgWrap.index, msgWrap.modelData.cmd)
                                            }
                                        }

                                        Rectangle {
                                            Layout.fillWidth: true
                                            Layout.preferredHeight: 28
                                            radius: Tokens.rounding.small
                                            color: cancelCmdMa.containsMouse ? Qt.rgba(1, 1, 1, 0.16) : Qt.rgba(1, 1, 1, 0.08)

                                            StyledText {
                                                anchors.centerIn: parent
                                                text: qsTr("Отмена")
                                                font: Tokens.font.label.small
                                                color: "#e2e8f0"
                                            }

                                            MouseArea {
                                                id: cancelCmdMa
                                                anchors.fill: parent
                                                hoverEnabled: true
                                                cursorShape: Qt.PointingHandCursor
                                                onClicked: brain.cancelCommand(msgWrap.index)
                                            }
                                        }
                                    }

                                    StyledText {
                                        visible: msgWrap.modelData.cmdStatus === "running"
                                        text: qsTr("Выполняется...")
                                        font: Tokens.font.label.small
                                        color: Colours.palette.m3primary
                                    }

                                    StyledText {
                                        visible: msgWrap.modelData.cmdStatus === "cancelled"
                                        text: qsTr("Отменено пользователем")
                                        font: Tokens.font.label.small
                                        color: Qt.rgba(1, 1, 1, 0.52)
                                    }

                                    StyledText {
                                        visible: msgWrap.modelData.cmdStatus === "done" && Boolean(msgWrap.modelData.cmdOutput)
                                        Layout.fillWidth: true
                                        wrapMode: Text.WrapAnywhere
                                        maximumLineCount: 8
                                        elide: Text.ElideRight
                                        text: msgWrap.modelData.cmdOutput || ""
                                        font.family: "monospace"
                                        font.pixelSize: 11
                                        color: "#a7f3d0"
                                    }
                                }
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
                        ? qsTr("Спроси что угодно, попроси открыть приложение, поставить таймер, перевести текст или нажми «Экран» для анализа картинки.")
                        : qsTr("Нажми на шестерёнку справа, вставь свой API-ключ — и я смогу отвечать в реальном времени, видеть экран и управлять системой.")
                    font: Tokens.font.body.small
                    color: Colours.palette.m3onSurfaceVariant
                }
            }
        }

        // Input bar with Vision eye button + Send button
        StyledRect {
            Layout.fillWidth: true
            implicitHeight: 44
            radius: Tokens.rounding.large
            color: Colours.tPalette.m3surfaceContainer
            border.width: 1
            border.color: chatInput.activeFocus ? Colours.palette.m3primary : Colours.tPalette.m3outlineVariant

            RowLayout {
                anchors.fill: parent
                anchors.leftMargin: 8
                anchors.rightMargin: 6
                spacing: Tokens.spacing.small

                // Push-to-Talk Voice button right in the chat input bar
                Rectangle {
                    Layout.preferredWidth: 30
                    Layout.preferredHeight: 30
                    radius: Tokens.rounding.full
                    color: brain.listening
                        ? Qt.rgba(0.94, 0.27, 0.27, 0.35)
                        : (micBtnMa.containsMouse ? Colours.tPalette.m3primaryContainer : "transparent")

                    MaterialIcon {
                        anchors.centerIn: parent
                        text: brain.listening ? "stop_circle" : (brain.transcribing ? "hourglass_top" : "mic")
                        color: brain.listening
                            ? "#f87171"
                            : (micBtnMa.containsMouse ? Colours.palette.m3onPrimaryContainer : Colours.palette.m3onSurfaceVariant)
                        fontStyle: Tokens.font.icon.small
                    }

                    MouseArea {
                        id: micBtnMa
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: brain.toggleVoice()
                    }
                }

                // Vision quick button (attach screen to prompt)
                Rectangle {
                    Layout.preferredWidth: 30
                    Layout.preferredHeight: 30
                    radius: Tokens.rounding.full
                    color: visBtnMa.containsMouse ? Colours.tPalette.m3primaryContainer : "transparent"

                    MaterialIcon {
                        anchors.centerIn: parent
                        text: "visibility"
                        color: visBtnMa.containsMouse ? Colours.palette.m3onPrimaryContainer : Colours.palette.m3onSurfaceVariant
                        fontStyle: Tokens.font.icon.small
                    }

                    MouseArea {
                        id: visBtnMa
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            const q = chatInput.text.trim();
                            chatInput.text = "";
                            brain.askVision(q || qsTr("Посмотри на экран и кратко опиши, что там или помоги с проблемой."));
                        }
                    }
                }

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
                            ? qsTr("Напиши %1...").arg(CompanionStore.petName)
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
                        text: brain.busy ? "hourglass_top" : "arrow_upward"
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
