pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import Quickshell.Services.Mpris
import Quickshell.Wayland
import Caelestia.Config
import Caelestia.Services
import qs.components
import qs.components.containers
import qs.components.controls
import qs.services
import qs.utils

// Floating Desktop Electronic Companion Pet (Gemini Star / Antigravity / Cyber Cat / Plasma Orb).
// Zero idle RAM when disabled via CompanionStore.enabled.
Scope {
    id: root

    property var regionSelector: null

    readonly property ShellScreen targetScreen: {
        const screens = Screens.screens;
        if (!screens || screens.length === 0)
            return null;
        if (CompanionStore.screen && CompanionStore.screen !== "active") {
            const match = screens.find(s => s.name === CompanionStore.screen);
            if (match)
                return match;
        }
        return Screens.activeScreen ?? screens[0];
    }

    IpcHandler {
        target: "companion"

        function toggle(): void {
            CompanionStore.setEnabled(!CompanionStore.enabled);
        }

        function cycleModel(): string {
            const label = CompanionStore.cycleModel();
            if (petLoader.item)
                petLoader.item.showQuickToast(qsTr("Облик: %1").arg(label));
            return label;
        }

        function setModel(id: string): void {
            CompanionStore.setModel(id);
            if (petLoader.item)
                petLoader.item.showQuickToast(qsTr("Облик: %1").arg(CompanionStore.modelLabel(id)));
        }

        function say(text: string): void {
            if (petLoader.item && text)
                petLoader.item.showQuickToast(text);
        }
    }

    Loader {
        id: petLoader

        active: CompanionStore.enabled && root.targetScreen !== null
        sourceComponent: Component {
            StyledWindow {
                id: win

                readonly property real uiScale: Math.max(0.75, Math.min(1.5, CompanionStore.scale))
                readonly property var player: Players.active
                readonly property bool isPlaying: Boolean(player && player.playbackState === MprisPlaybackState.Playing)
                readonly property real audioLevel: {
                    if (!CompanionStore.reactToAudio || !isPlaying)
                        return 0.0;
                    const vals = Audio.cava?.values;
                    if (vals && vals.length >= 2) {
                        const b = ((Number(vals[0]) || 0) + (Number(vals[1]) || 0)) * 0.5;
                        return Math.min(1.0, b * 1.45);
                    }
                    return 0.35;
                }
                readonly property real cpuLevel: CompanionStore.reactToCpu ? Math.max(0.0, Math.min(1.0, Cpu.percentage ?? 0.0)) : 0.0

                readonly property bool shouldHide:
                    (CompanionStore.hideInFullscreen && Kwin.hasFullscreenOn(win.screen?.name ?? ""))
                    || (CompanionStore.hideInGameMode && Boolean(GameMode.enabled))

                property bool panelOpen: false
                property bool toastVisible: false
                property string speechText: ""
                property bool dragging: false
                property real dragStartX: 0
                property real dragStartY: 0
                property int dragStartMR: 0
                property int dragStartMB: 0

                function showQuickToast(msg: string): void {
                    speechText = msg;
                    toastVisible = true;
                    avatar.triggerJoy();
                    toastHideTimer.restart();
                }

                ServiceRef {
                    service: (win.visible && CompanionStore.reactToAudio && win.isPlaying) ? Audio.cava : null
                }

                ServiceRef {
                    service: (win.visible && CompanionStore.reactToCpu) ? Cpu : null
                }

                ServiceRef {
                    service: (win.visible && win.panelOpen) ? Memory : null
                }

                CompanionBrain {
                    id: brain

                    regionSelector: root.regionSelector
                    currentScreenName: win.screen?.name ?? ""
                    onReplied: text => {
                        win.speechText = text;
                        avatar.triggerJoy();
                    }
                }

                Timer {
                    id: toastHideTimer
                    interval: 3400
                    repeat: false
                    onTriggered: win.toastVisible = false
                }

                screen: root.targetScreen
                Config.screen: root.targetScreen.name
                Tokens.screen: root.targetScreen.name
                name: "companion-pet"
                WlrLayershell.namespace: "caelestia-companion"
                WlrLayershell.layer: WlrLayer.Top
                WlrLayershell.exclusionMode: ExclusionMode.Ignore
                WlrLayershell.keyboardFocus: win.panelOpen ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.None
                anchors.right: true
                anchors.bottom: true
                margins.right: CompanionStore.marginRight
                margins.bottom: CompanionStore.marginBottom
                visible: !win.shouldHide
                color: "transparent"
                surfaceFormat.opaque: false

                implicitWidth: Math.round(316 * win.uiScale)
                implicitHeight: Math.round(280 * win.uiScale)

                mask: Region {
                    Region { item: avatarHitBox }
                    Region { item: speechCard.visible ? speechCard : null }
                    Region { item: miniToast.visible ? miniToast : null }
                }

                // -------------------------------------------------------------
                // MINI TOAST BUBBLE (on right-click model switch / IPC say)
                // -------------------------------------------------------------
                Rectangle {
                    id: miniToast

                    visible: win.toastVisible && !win.panelOpen
                    anchors.right: parent.right
                    anchors.bottom: avatarHitBox.top
                    anchors.bottomMargin: Math.round(8 * win.uiScale)
                    width: Math.min(parent.width, toastText.implicitWidth + Math.round(24 * win.uiScale))
                    height: toastText.implicitHeight + Math.round(14 * win.uiScale)
                    radius: Math.round(14 * win.uiScale)
                    color: Qt.rgba(0.04, 0.05, 0.07, 0.92)
                    border.width: 1
                    border.color: Qt.alpha(Colours.palette.m3primary, 0.45)

                    StyledText {
                        id: toastText

                        anchors.centerIn: parent
                        width: Math.min(implicitWidth, Math.round(260 * win.uiScale))
                        wrapMode: Text.WordWrap
                        text: win.speechText
                        color: "#ffffff"
                        font.pixelSize: Math.round(11.5 * win.uiScale)
                        font.weight: Font.Medium
                    }
                }

                // -------------------------------------------------------------
                // INTERACTIVE SPEECH / ACTION / FUTURE AI CHAT CARD
                // -------------------------------------------------------------
                Rectangle {
                    id: speechCard

                    visible: win.panelOpen
                    anchors.right: parent.right
                    anchors.bottom: avatarHitBox.top
                    anchors.bottomMargin: Math.round(10 * win.uiScale)
                    width: Math.round(308 * win.uiScale)
                    height: cardCol.implicitHeight + Math.round(24 * win.uiScale)
                    radius: Math.round(22 * win.uiScale)
                    color: Qt.rgba(0.035, 0.04, 0.055, 0.95)
                    border.width: 1
                    border.color: Qt.alpha(Colours.palette.m3primary, 0.42)

                    ColumnLayout {
                        id: cardCol

                        anchors.left: parent.left
                        anchors.right: parent.right
                        anchors.top: parent.top
                        anchors.margins: Math.round(12 * win.uiScale)
                        spacing: Math.round(9 * win.uiScale)

                        // Header: Model name + switcher pill + close
                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 6

                            StyledText {
                                Layout.fillWidth: true
                                text: CompanionStore.modelLabel(CompanionStore.model)
                                color: Colours.palette.m3primary
                                font.pixelSize: Math.round(11.5 * win.uiScale)
                                font.weight: Font.Bold
                                elide: Text.ElideRight
                            }

                            Rectangle {
                                implicitWidth: modelSwitchRow.implicitWidth + 14
                                implicitHeight: Math.round(24 * win.uiScale)
                                radius: height / 2
                                color: modelBtnMa.containsMouse ? Qt.rgba(1, 1, 1, 0.16) : Qt.rgba(1, 1, 1, 0.08)

                                RowLayout {
                                    id: modelSwitchRow
                                    anchors.centerIn: parent
                                    spacing: 4

                                    MaterialIcon {
                                        text: "autorenew"
                                        color: "#ffffff"
                                        fontStyle: Tokens.font.icon.small
                                        fontScale: 0.78 * win.uiScale
                                    }

                                    StyledText {
                                        text: qsTr("Облик")
                                        color: "#ffffff"
                                        font.pixelSize: Math.round(10.5 * win.uiScale)
                                        font.weight: Font.Medium
                                    }
                                }

                                MouseArea {
                                    id: modelBtnMa
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: {
                                        win.speechText = brain.executeAction("model");
                                        avatar.triggerJoy();
                                    }
                                }
                            }

                            Rectangle {
                                Layout.preferredWidth: Math.round(24 * win.uiScale)
                                Layout.preferredHeight: Layout.preferredWidth
                                radius: Layout.preferredWidth / 2
                                color: closeCardMa.containsMouse ? Qt.rgba(1, 1, 1, 0.16) : Qt.rgba(1, 1, 1, 0.08)

                                MaterialIcon {
                                    anchors.centerIn: parent
                                    text: "close"
                                    color: Qt.rgba(1, 1, 1, 0.78)
                                    fontStyle: Tokens.font.icon.small
                                    fontScale: 0.78 * win.uiScale
                                }

                                MouseArea {
                                    id: closeCardMa
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: win.panelOpen = false
                                }
                            }
                        }

                        // Speech reply area
                        StyledText {
                            Layout.fillWidth: true
                            wrapMode: Text.WordWrap
                            maximumLineCount: 4
                            elide: Text.ElideRight
                            text: brain.busy ? qsTr("Думаю...") : (win.speechText || brain.contextualGreeting())
                            color: "#ffffff"
                            font.pixelSize: Math.round(12 * win.uiScale)
                            lineHeight: 1.25
                        }

                        // Quick action chips
                        RowLayout {
                            Layout.fillWidth: true
                            spacing: Math.round(6 * win.uiScale)

                            Repeater {
                                model: [
                                    { id: "qr", icon: "qr_code_scanner", label: "QR" },
                                    { id: "screenshot", icon: "screenshot_region", label: "Скрин" },
                                    { id: "wall", icon: "wallpaper", label: "Обои" },
                                    { id: "stats", icon: "monitoring", label: "CPU" }
                                ]

                                delegate: Rectangle {
                                    id: chip

                                    required property var modelData

                                    Layout.fillWidth: true
                                    Layout.preferredHeight: Math.round(28 * win.uiScale)
                                    radius: Math.round(10 * win.uiScale)
                                    color: chipMa.containsMouse ? Qt.alpha(Colours.palette.m3primary, 0.28) : Qt.rgba(1, 1, 1, 0.08)

                                    RowLayout {
                                        anchors.centerIn: parent
                                        spacing: 4

                                        MaterialIcon {
                                            text: chip.modelData.icon
                                            color: chipMa.containsMouse ? Colours.palette.m3primary : Qt.rgba(1, 1, 1, 0.85)
                                            fontStyle: Tokens.font.icon.small
                                            fontScale: 0.78 * win.uiScale
                                        }

                                        StyledText {
                                            text: chip.modelData.label
                                            color: "#ffffff"
                                            font.pixelSize: Math.round(10.5 * win.uiScale)
                                            font.weight: Font.Medium
                                        }
                                    }

                                    MouseArea {
                                        id: chipMa
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: {
                                            const res = brain.executeAction(chip.modelData.id);
                                            if (chip.modelData.id === "qr" || chip.modelData.id === "screenshot")
                                                win.panelOpen = false;
                                            else if (res)
                                                win.speechText = res;
                                        }
                                    }
                                }
                            }
                        }

                        // Command / future AI chat input box
                        Rectangle {
                            Layout.fillWidth: true
                            Layout.preferredHeight: Math.round(34 * win.uiScale)
                            radius: Math.round(12 * win.uiScale)
                            color: Qt.rgba(1, 1, 1, 0.07)
                            border.width: 1
                            border.color: promptInput.activeFocus ? Colours.palette.m3primary : Qt.rgba(1, 1, 1, 0.12)

                            RowLayout {
                                anchors.fill: parent
                                anchors.leftMargin: 10
                                anchors.rightMargin: 6
                                spacing: 6

                                TextInput {
                                    id: promptInput

                                    Layout.fillWidth: true
                                    color: "#ffffff"
                                    selectionColor: Colours.palette.m3primary
                                    font.pixelSize: Math.round(11.5 * win.uiScale)
                                    clip: true

                                    Text {
                                        anchors.fill: parent
                                        verticalAlignment: Text.AlignVCenter
                                        visible: !promptInput.text && !promptInput.activeFocus
                                        text: CompanionStore.aiApiKey
                                            ? qsTr("Спроси AI или введи команду...")
                                            : qsTr("/qr, /wall, /stats (или AI-ключ)...")
                                        color: Qt.rgba(1, 1, 1, 0.42)
                                        font.pixelSize: Math.round(11 * win.uiScale)
                                        elide: Text.ElideRight
                                    }

                                    Keys.onReturnPressed: {
                                        const q = promptInput.text;
                                        promptInput.text = "";
                                        brain.submitPrompt(q);
                                    }
                                    Keys.onEscapePressed: win.panelOpen = false
                                }

                                Rectangle {
                                    Layout.preferredWidth: Math.round(24 * win.uiScale)
                                    Layout.preferredHeight: Layout.preferredWidth
                                    radius: Layout.preferredWidth / 2
                                    color: sendMa.containsMouse ? Colours.palette.m3primary : Qt.alpha(Colours.palette.m3primary, 0.25)

                                    MaterialIcon {
                                        anchors.centerIn: parent
                                        text: "arrow_upward"
                                        color: sendMa.containsMouse ? "#0b0d12" : "#ffffff"
                                        fontStyle: Tokens.font.icon.small
                                        fontScale: 0.78 * win.uiScale
                                    }

                                    MouseArea {
                                        id: sendMa
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: {
                                            const q = promptInput.text;
                                            promptInput.text = "";
                                            brain.submitPrompt(q);
                                        }
                                    }
                                }
                            }
                        }
                    }
                }

                // -------------------------------------------------------------
                // FLOATING COMPANION AVATAR (CLICK / RIGHT-CLICK / DRAG)
                // -------------------------------------------------------------
                Item {
                    id: avatarHitBox

                    anchors.right: parent.right
                    anchors.bottom: parent.bottom
                    width: avatar.implicitWidth
                    height: avatar.implicitHeight

                    CompanionAvatar {
                        id: avatar

                        anchors.centerIn: parent
                        modelId: CompanionStore.model
                        playing: win.isPlaying
                        audioLevel: win.audioLevel
                        cpuLevel: win.cpuLevel
                        hovered: avatarMa.containsMouse
                        happy: win.panelOpen
                        thinking: brain.busy
                        uiScale: win.uiScale
                        lookX: avatarMa.containsMouse ? Math.max(-1, Math.min(1, (avatarMa.mouseX / width - 0.5) * 2.2)) : 0
                        lookY: avatarMa.containsMouse ? Math.max(-1, Math.min(1, (avatarMa.mouseY / height - 0.5) * 2.2)) : 0
                    }

                    MouseArea {
                        id: avatarMa

                        anchors.fill: parent
                        hoverEnabled: true
                        acceptedButtons: Qt.LeftButton | Qt.RightButton
                        cursorShape: win.dragging ? Qt.ClosedHandCursor : Qt.PointingHandCursor

                        onPressed: mouse => {
                            if (mouse.button === Qt.LeftButton) {
                                win.dragging = false;
                                win.dragStartX = mouse.x;
                                win.dragStartY = mouse.y;
                                win.dragStartMR = CompanionStore.marginRight;
                                win.dragStartMB = CompanionStore.marginBottom;
                            }
                        }

                        onPositionChanged: mouse => {
                            if (pressedButtons & Qt.LeftButton) {
                                const dx = mouse.x - win.dragStartX;
                                const dy = mouse.y - win.dragStartY;
                                if (!win.dragging && (Math.abs(dx) > 6 || Math.abs(dy) > 6))
                                    win.dragging = true;
                                if (win.dragging) {
                                    const maxW = Math.max(200, (win.screen?.width ?? 1920) - avatarHitBox.width - 16);
                                    const maxH = Math.max(200, (win.screen?.height ?? 1080) - avatarHitBox.height - 16);
                                    CompanionStore.marginRight = Math.max(8, Math.min(maxW, Math.round(CompanionStore.marginRight - dx)));
                                    CompanionStore.marginBottom = Math.max(8, Math.min(maxH, Math.round(CompanionStore.marginBottom - dy)));
                                }
                            }
                        }

                        onReleased: mouse => {
                            if (mouse.button === Qt.LeftButton) {
                                if (win.dragging) {
                                    win.dragging = false;
                                    CompanionStore.setMargins(CompanionStore.marginRight, CompanionStore.marginBottom);
                                } else {
                                    win.toastVisible = false;
                                    win.panelOpen = !win.panelOpen;
                                    if (win.panelOpen) {
                                        win.speechText = brain.contextualGreeting();
                                        avatar.triggerJoy();
                                    }
                                }
                            } else if (mouse.button === Qt.RightButton) {
                                const label = CompanionStore.cycleModel();
                                win.showQuickToast(qsTr("Облик: %1").arg(label));
                            }
                        }
                    }
                }
            }
        }
    }
}
