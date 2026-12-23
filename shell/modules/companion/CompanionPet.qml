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
import qs.components.misc
import qs.services
import qs.utils

// Floating Desktop Electronic Companion Pet (Antigravity / Gemini Star / Cyber Cat / Plasma Orb).
// Uses a full-screen click-through mask window so dragging the avatar never triggers
// Wayland layer-shell margin feedback jitter (butter-smooth 200Hz dragging anywhere on screen!).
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
                petLoader.item.showQuickToast(qsTr("Облик: %1").arg(label), "happy");
            return label;
        }

        function setModel(id: string): void {
            CompanionStore.setModel(id);
            if (petLoader.item)
                petLoader.item.showQuickToast(qsTr("Облик: %1").arg(CompanionStore.modelLabel(id)), "happy");
        }

        function say(text: string): void {
            if (petLoader.item && text)
                petLoader.item.showQuickToast(text, "happy");
        }

        function roam(): void {
            CompanionStore.roamingEnabled = !CompanionStore.roamingEnabled;
            CompanionStore.save();
            if (petLoader.item) {
                if (CompanionStore.roamingEnabled)
                    petLoader.item.triggerWalkNow();
                else
                    petLoader.item.stopWalking();
            }
        }

        function emote(mood: string): void {
            if (petLoader.item && mood)
                petLoader.item.showQuickToast("", mood);
        }

        function voice(): void {
            if (petLoader.item)
                petLoader.item.toggleVoiceFromOutside();
        }

        function pomodoro(minutes: int): void {
            if (CompanionStore.pomodoroPhase !== "idle") {
                CompanionStore.stopPomodoro();
                if (petLoader.item)
                    petLoader.item.showQuickToast(qsTr("Помодоро остановлен"), "normal");
            } else {
                const m = (minutes && minutes > 0) ? minutes : 25;
                CompanionStore.startPomodoro(m, 5);
                if (petLoader.item)
                    petLoader.item.showQuickToast(qsTr("🍅 Фокус на %1 мин!").arg(m), "focus");
            }
        }

        function ball(): void {
            if (petLoader.item)
                petLoader.item.toggleBallGame();
        }

        function explain(): void {
            if (petLoader.item)
                petLoader.item.flyToCursorAndExplain();
        }
    }

    CustomShortcut {
        name: "companionVoice"
        description: qsTr("Toggle voice input (Push-to-Talk) for Desktop Companion")
        onPressed: {
            if (petLoader.item)
                petLoader.item.toggleVoiceFromOutside();
        }
    }

    CustomShortcut {
        name: "companionExplain"
        description: qsTr("Fly Companion to cursor and translate or explain selected text")
        onPressed: {
            if (petLoader.item)
                petLoader.item.flyToCursorAndExplain();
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
                readonly property string currentTrackTitle: (player && player.trackTitle) ? String(player.trackTitle) : ""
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
                property string currentMood: "normal" // "normal" | "happy" | "love" | "excited" | "thinking" | "surprised" | "curious" | "sleepy" | "music" | "grumpy"
                property bool walking: false
                property real facingDir: 0.0
                property int pokeCount: 0
                property double lastPokeMs: 0
                property bool dragging: false
                property real dragAnchorX: 0
                property real dragAnchorY: 0
                property real dragAvatarStartX: 0
                property real dragAvatarStartY: 0

                function stopWalking(): void {
                    walkAnim.stop();
                    win.walking = false;
                    win.facingDir = 0.0;
                }

                function triggerWalkNow(): void {
                    if (win.dragging || win.panelOpen || win.width < 300 || win.height < 300)
                        return;
                    const minX = 28;
                    const maxX = Math.max(minX + 40, win.width - avatarHitBox.width - 28);
                    // Stay politely along the lower desktop zone so we never block center content
                    const minY = Math.max(28, win.height - avatarHitBox.height - 170);
                    const maxY = Math.max(minY + 10, win.height - avatarHitBox.height - 48);

                    // Pick a target at least 140px away horizontally for a fun visible stroll
                    let targetX = minX + Math.random() * (maxX - minX);
                    if (Math.abs(targetX - avatarHitBox.x) < 140)
                        targetX = (avatarHitBox.x > win.width * 0.5) ? (minX + Math.random() * 240) : (maxX - Math.random() * 240);
                    const targetY = minY + Math.random() * (maxY - minY);

                    const dist = Math.hypot(targetX - avatarHitBox.x, targetY - avatarHitBox.y);
                    const dur = Math.max(1400, Math.min(5800, Math.round(dist * 7.5)));

                    win.facingDir = targetX >= avatarHitBox.x ? 1.0 : -1.0;
                    win.walking = true;
                    win.wakeUp();
                    walkXAnim.to = Math.round(targetX);
                    walkXAnim.duration = dur;
                    walkYAnim.to = Math.round(targetY);
                    walkYAnim.duration = dur;
                    walkAnim.restart();
                }

                ParallelAnimation {
                    id: walkAnim

                    NumberAnimation {
                        id: walkXAnim
                        target: avatarHitBox
                        property: "x"
                        easing.type: Easing.InOutSine
                    }
                    NumberAnimation {
                        id: walkYAnim
                        target: avatarHitBox
                        property: "y"
                        easing.type: Easing.InOutSine
                    }
                    onFinished: {
                        win.walking = false;
                        win.facingDir = 0.0;
                        // Occasionally glance curiously after arriving
                        if (Math.random() < 0.35 && !win.panelOpen) {
                            win.currentMood = "curious";
                            moodResetTimer.restart();
                        }
                    }
                }

                // Pomodoro Buddy milestone celebrations (focus done -> walk + hearts break reminder!)
                Connections {
                    target: CompanionStore
                    function onPomodoroPhaseFinished(finishedPhase, completedSessions): void {
                        if (finishedPhase === "focus") {
                            win.panelOpen = false;
                            win.showQuickToast(
                                qsTr("🎉 Фокус #%1 завершён! Перерыв %2 мин — разомнись и попей воды ♥")
                                    .arg(completedSessions)
                                    .arg(CompanionStore.pomodoroBreakMinutes),
                                "love"
                            );
                            if (CompanionStore.roamingEnabled)
                                win.triggerWalkNow();
                        } else if (finishedPhase === "break") {
                            win.showQuickToast(qsTr("⚡ Перерыв окончен! Готов к новому раунду фокуса?"), "excited");
                        }
                    }
                }

                // Autonomous desktop behavior scheduler (strolls, curious peeks, joyful hops; paused during Pomodoro focus)
                Timer {
                    id: roamScheduler
                    interval: 14000 + Math.round(Math.random() * 14000)
                    repeat: true
                    running: win.visible && CompanionStore.roamingEnabled && CompanionStore.pomodoroPhase !== "focus" && !win.dragging && !win.panelOpen && !win.walking && !brain.busy && !brain.listening && win.currentMood !== "sleepy"
                    onTriggered: {
                        interval = 14000 + Math.round(Math.random() * 16000);
                        if (avatarMa.containsMouse)
                            return;
                        const r = Math.random();
                        if (r < 0.62) {
                            win.triggerWalkNow();
                        } else if (r < 0.80) {
                            win.currentMood = "curious";
                            moodResetTimer.restart();
                        } else {
                            win.currentMood = "excited";
                            avatar.triggerJoy();
                            moodResetTimer.restart();
                        }
                    }
                }

                // Autonomous reaction throttling
                property string lastAnnouncedTrack: ""
                property double lastTrackToastMs: 0
                property int highCpuTicks: 0
                property double lastCpuToastMs: 0
                property string lastSeenNotifId: ""
                property bool fileDragHover: false

                // Interactive physics Ball Game state
                property bool ballActive: false
                property bool ballDragging: false
                property real ballX: 300
                property real ballY: 300
                property real ballVx: 10
                property real ballVy: -12
                property int ballCatches: 0
                property int ballCooldownTicks: 0
                property real ballLastDragX: 0
                property real ballLastDragY: 0

                function toggleBallGame(): void {
                    if (ballActive) {
                        ballActive = false;
                        ballDragging = false;
                        win.walking = false;
                        win.facingDir = 0;
                        return;
                    }
                    win.panelOpen = false;
                    win.stopWalking();
                    ballCatches = 0;
                    ballCooldownTicks = 18;
                    ballX = Math.max(40, Math.min(win.width - 80, avatarHitBox.x - 140));
                    ballY = Math.max(80, Math.min(win.height - 140, avatarHitBox.y - 120));
                    ballVx = (avatarHitBox.x > win.width * 0.5 ? -11 : 11);
                    ballVy = -13;
                    ballActive = true;
                    win.showQuickToast(qsTr("Кидай мячик мышкой — я поймаю! 🎾"), "excited");
                }

                function flyToCursorAndExplain(): void {
                    wakeUp();
                    stopWalking();
                    ballActive = false;
                    // Glide smoothly near current cursor (or center-right fallback)
                    let cx = win.width * 0.55;
                    let cy = win.height * 0.45;
                    try {
                        const cp = Kwin.cursorPos();
                        if (cp && (cp.x > 0 || cp.y > 0)) {
                            const sx = win.screen?.x ?? 0;
                            const sy = win.screen?.y ?? 0;
                            cx = cp.x - sx + 24;
                            cy = cp.y - sy + 20;
                        }
                    } catch (e) {}

                    const maxX = Math.max(16, win.width - avatarHitBox.width - 16);
                    const maxY = Math.max(16, win.height - avatarHitBox.height - 16);
                    const tx = Math.max(16, Math.min(maxX, Math.round(cx)));
                    const ty = Math.max(16, Math.min(maxY, Math.round(cy)));

                    win.facingDir = tx >= avatarHitBox.x ? 1.0 : -1.0;
                    win.walking = true;
                    walkXAnim.to = tx;
                    walkXAnim.duration = 420;
                    walkYAnim.to = ty;
                    walkYAnim.duration = 420;
                    walkAnim.restart();

                    win.toastVisible = false;
                    win.panelOpen = true;
                    win.currentMood = "curious";
                    win.speechText = qsTr("Подлетел! Читаю выделенное...");
                    brain.explainSelectedText();
                }

                // 60 FPS Ball physics + Pet chase loop (runs ONLY while ballActive)
                Timer {
                    id: ballPhysicsTimer
                    interval: 16
                    repeat: true
                    running: win.visible && win.ballActive
                    onTriggered: {
                        const bw = ballItem.width;
                        const bh = ballItem.height;
                        const maxBX = Math.max(bw, win.width - bw - 8);
                        const maxBY = Math.max(bh, win.height - bh - 44);

                        if (!win.ballDragging) {
                            win.ballVy += 0.55; // gravity
                            win.ballX += win.ballVx;
                            win.ballY += win.ballVy;

                            if (win.ballX < 8) {
                                win.ballX = 8;
                                win.ballVx = Math.abs(win.ballVx) * 0.82;
                            } else if (win.ballX > maxBX) {
                                win.ballX = maxBX;
                                win.ballVx = -Math.abs(win.ballVx) * 0.82;
                            }
                            if (win.ballY < 8) {
                                win.ballY = 8;
                                win.ballVy = Math.abs(win.ballVy) * 0.82;
                            } else if (win.ballY > maxBY) {
                                win.ballY = maxBY;
                                win.ballVy = -Math.abs(win.ballVy) * 0.76;
                                win.ballVx *= 0.96;
                                if (Math.abs(win.ballVy) < 1.2)
                                    win.ballVy = 0;
                            }
                        }

                        if (win.ballCooldownTicks > 0)
                            win.ballCooldownTicks--;

                        // Mini-Antigravity chases the ball!
                        if (!win.dragging) {
                            const petCx = avatarHitBox.x + avatarHitBox.width * 0.5;
                            const petCy = avatarHitBox.y + avatarHitBox.height * 0.5;
                            const ballCx = win.ballX + bw * 0.5;
                            const ballCy = win.ballY + bh * 0.5;
                            const dx = ballCx - petCx;
                            const dy = ballCy - petCy;
                            const dist = Math.hypot(dx, dy);

                            if (dist > 28) {
                                const step = Math.min(dist, 9.5);
                                avatarHitBox.x = Math.max(8, Math.min(win.width - avatarHitBox.width - 8, avatarHitBox.x + (dx / dist) * step));
                                avatarHitBox.y = Math.max(8, Math.min(win.height - avatarHitBox.height - 8, avatarHitBox.y + (dy / dist) * step));
                                win.facingDir = dx >= 0 ? 1.0 : -1.0;
                                win.walking = true;
                            } else if (!win.ballDragging && win.ballCooldownTicks === 0) {
                                // Caught the ball! Bounce it playfully back into the air!
                                win.ballCatches++;
                                win.ballCooldownTicks = 45;
                                win.ballVx = (Math.random() < 0.5 ? -1 : 1) * (9 + Math.random() * 8);
                                win.ballVy = -(13 + Math.random() * 6);
                                win.showQuickToast(qsTr("Поймал! (#%1) Кидай ещё! 🎾").arg(win.ballCatches), "love");
                            }
                        }
                    }
                }

                function wakeUp(): void {
                    if (currentMood === "sleepy")
                        currentMood = "normal";
                    sleepTimer.restart();
                }

                function toggleVoiceFromOutside(): void {
                    wakeUp();
                    stopWalking();
                    if (!brain.listening) {
                        win.showQuickToast(qsTr("🎤 Слушаю... нажми ещё раз, чтобы отправить"), "listening");
                    } else {
                        win.toastVisible = false;
                        win.panelOpen = true;
                        win.speechText = qsTr("Распознаю речь...");
                    }
                    brain.toggleVoice();
                }

                function showQuickToast(msg: string, moodHint): void {
                    wakeUp();
                    if (msg) {
                        speechText = msg;
                        toastVisible = true;
                        toastHideTimer.restart();
                    }
                    if (moodHint)
                        currentMood = moodHint;
                    if (moodHint !== "grumpy" && moodHint !== "sleepy")
                        avatar.triggerJoy();
                    moodResetTimer.restart();
                }

                // Compute avatar X/Y from saved margins (clamped safely inside screen)
                function syncAvatarFromMargins(): void {
                    if (dragging || win.width <= 0 || win.height <= 0)
                        return;
                    const maxX = Math.max(8, win.width - avatarHitBox.width - 8);
                    const maxY = Math.max(8, win.height - avatarHitBox.height - 8);
                    avatarHitBox.x = Math.max(8, Math.min(maxX, win.width - avatarHitBox.width - CompanionStore.marginRight));
                    avatarHitBox.y = Math.max(8, Math.min(maxY, win.height - avatarHitBox.height - CompanionStore.marginBottom));
                }

                onWidthChanged: syncAvatarFromMargins()
                onHeightChanged: syncAvatarFromMargins()
                Component.onCompleted: {
                    syncAvatarFromMargins();
                    lastAnnouncedTrack = currentTrackTitle;
                    if (Notifs.list && Notifs.list.length > 0 && Notifs.list[0])
                        lastSeenNotifId = Notifs.list[0].id || "";
                }

                // Live notification reactions
                Connections {
                    target: Notifs
                    function onListChanged(): void {
                        if (!CompanionStore.autonomousReactions || Notifs.quiet || win.shouldHide || win.panelOpen)
                            return;
                        const list = Notifs.list;
                        if (!list || list.length === 0)
                            return;
                        const newest = list[0];
                        if (!newest || !newest.id || newest.id === win.lastSeenNotifId)
                            return;
                        win.lastSeenNotifId = newest.id;
                        if (newest.closed || !newest.popup)
                            return;
                        const app = newest.appName || qsTr("Уведомление");
                        const sum = (newest.summary || "").trim();
                        win.showQuickToast(sum ? ("📩 " + app + ": " + sum) : ("📩 " + app), "surprised");
                    }
                }

                Connections {
                    target: CompanionStore
                    function onMarginRightChanged(): void { win.syncAvatarFromMargins(); }
                    function onMarginBottomChanged(): void { win.syncAvatarFromMargins(); }
                    function onScaleChanged(): void { Qt.callLater(() => win.syncAvatarFromMargins()); }
                }

                // Autonomous track reaction
                onCurrentTrackTitleChanged: {
                    if (!CompanionStore.autonomousReactions || !isPlaying || !currentTrackTitle)
                        return;
                    if (currentTrackTitle === lastAnnouncedTrack)
                        return;
                    lastAnnouncedTrack = currentTrackTitle;
                    const now = Date.now();
                    if (now - lastTrackToastMs < 45000 || win.panelOpen)
                        return;
                    lastTrackToastMs = now;
                    showQuickToast(qsTr("🎵 %1").arg(currentTrackTitle), "music");
                }

                // Autonomous high-CPU reaction
                Timer {
                    interval: 2000
                    repeat: true
                    running: win.visible && CompanionStore.autonomousReactions && CompanionStore.reactToCpu
                    onTriggered: {
                        if (win.cpuLevel >= 0.85) {
                            win.highCpuTicks++;
                            const now = Date.now();
                            if (win.highCpuTicks >= 3 && (now - win.lastCpuToastMs > 180000) && !win.panelOpen) {
                                win.lastCpuToastMs = now;
                                win.highCpuTicks = 0;
                                win.showQuickToast(qsTr("CPU на %1%! Что-то тяжёлое крутится 🔥").arg(Math.round(win.cpuLevel * 100)), "surprised");
                            }
                        } else {
                            win.highCpuTicks = 0;
                        }
                    }
                }

                // Idle sleepy timer (4 minutes of calm inactivity)
                Timer {
                    id: sleepTimer
                    interval: 240000
                    repeat: false
                    running: win.visible && !win.panelOpen && !win.isPlaying
                    onTriggered: {
                        if (!win.panelOpen && !win.isPlaying && !avatarMa.containsMouse)
                            win.currentMood = "sleepy";
                    }
                }

                Timer {
                    id: moodResetTimer
                    interval: 4200
                    repeat: false
                    onTriggered: {
                        if (!brain.busy && win.currentMood !== "sleepy")
                            win.currentMood = "normal";
                    }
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
                    onMoodRequested: m => {
                        win.currentMood = m;
                        if (m === "excited" && CompanionStore.roamingEnabled)
                            win.triggerWalkNow();
                        if (m !== "thinking" && m !== "sleepy")
                            moodResetTimer.restart();
                    }
                    onStreamUpdated: txt => {
                        win.speechText = txt;
                    }
                    onReplied: text => {
                        win.speechText = text;
                        avatar.triggerJoy();
                    }
                    onBallRequested: win.toggleBallGame()
                }

                Timer {
                    id: toastHideTimer
                    interval: 3600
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
                anchors {
                    top: true
                    bottom: true
                    left: true
                    right: true
                }
                visible: !win.shouldHide
                color: "transparent"
                surfaceFormat.opaque: false

                // Click-through everywhere except the avatar and open bubble/toast (and full screen only while actively dragging)
                mask: Region {
                    Region { item: (win.dragging || win.ballDragging) ? dragCatcher : null }
                    Region { item: avatarHitBox }
                    Region { item: ballItem.visible ? ballItem : null }
                    Region { item: pomodoroBadge.visible ? pomodoroBadge : null }
                    Region { item: speechCard.visible ? speechCard : null }
                    Region { item: miniToast.visible ? miniToast : null }
                }

                // Glowing Interactive Energy Ball (grab & throw with mouse, right-click to put away)
                Item {
                    id: ballItem

                    visible: win.ballActive
                    x: Math.round(win.ballX)
                    y: Math.round(win.ballY)
                    width: Math.round(34 * win.uiScale)
                    height: width
                    z: 20

                    Rectangle {
                        anchors.fill: parent
                        radius: width / 2
                        gradient: Gradient {
                            GradientStop { position: 0.0; color: "#fde047" }
                            GradientStop { position: 0.55; color: "#fb923c" }
                            GradientStop { position: 1.0; color: "#ec4899" }
                        }
                        border.width: 2
                        border.color: "#ffffff"

                        StyledText {
                            anchors.centerIn: parent
                            text: "✦"
                            color: "#ffffff"
                            font.pixelSize: Math.round(14 * win.uiScale)
                            font.bold: true
                        }
                    }

                    MouseArea {
                        id: ballMa
                        anchors.fill: parent
                        anchors.margins: -6
                        acceptedButtons: Qt.LeftButton | Qt.RightButton
                        cursorShape: win.ballDragging ? Qt.ClosedHandCursor : Qt.OpenHandCursor

                        onPressed: mouse => {
                            if (mouse.button === Qt.RightButton) {
                                win.toggleBallGame();
                                return;
                            }
                            const pt = ballMa.mapToItem(win.contentItem, mouse.x, mouse.y);
                            win.ballDragging = true;
                            win.ballVx = 0;
                            win.ballVy = 0;
                            win.ballLastDragX = pt.x;
                            win.ballLastDragY = pt.y;
                        }

                        onPositionChanged: mouse => {
                            if (win.ballDragging) {
                                const pt = ballMa.mapToItem(win.contentItem, mouse.x, mouse.y);
                                const dvx = pt.x - win.ballLastDragX;
                                const dvy = pt.y - win.ballLastDragY;
                                win.ballX = Math.max(8, Math.min(win.width - ballItem.width - 8, pt.x - ballItem.width * 0.5));
                                win.ballY = Math.max(8, Math.min(win.height - ballItem.height - 8, pt.y - ballItem.height * 0.5));
                                win.ballVx = Math.max(-28, Math.min(28, dvx * 1.15));
                                win.ballVy = Math.max(-28, Math.min(28, dvy * 1.15));
                                win.ballLastDragX = pt.x;
                                win.ballLastDragY = pt.y;
                            }
                        }

                        onReleased: mouse => {
                            if (mouse.button === Qt.LeftButton) {
                                win.ballDragging = false;
                                win.ballCooldownTicks = 15;
                            }
                        }
                    }
                }

                // Floating compact Pomodoro countdown badge under the pet while Focus/Break is running
                Rectangle {
                    id: pomodoroBadge

                    visible: CompanionStore.pomodoroPhase !== "idle" && !win.dragging
                    x: Math.max(8, Math.min(win.width - width - 8, avatarHitBox.x + (avatarHitBox.width - width) / 2))
                    y: Math.min(win.height - height - 4, avatarHitBox.y + avatarHitBox.height + 2)
                    width: pomoRow.implicitWidth + 16
                    height: Math.round(22 * win.uiScale)
                    radius: height / 2
                    color: Qt.rgba(0.04, 0.05, 0.075, 0.92)
                    border.width: 1
                    border.color: CompanionStore.pomodoroPhase === "focus" ? "#fde047" : "#4ade80"

                    RowLayout {
                        id: pomoRow
                        anchors.centerIn: parent
                        spacing: 4

                        StyledText {
                            text: CompanionStore.pomodoroPhase === "focus" ? "🎯" : "☕"
                            font.pixelSize: Math.round(10 * win.uiScale)
                        }

                        StyledText {
                            text: CompanionStore.formatPomodoroTime()
                            color: "#ffffff"
                            font.pixelSize: Math.round(11 * win.uiScale)
                            font.weight: Font.Bold
                        }
                    }

                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            CompanionStore.stopPomodoro();
                            win.showQuickToast(qsTr("Помодоро остановлен"), "normal");
                        }
                    }
                }

                // Full-screen invisible drag catcher ONLY active while dragging (prevents losing pointer on fast flicks)
                Item {
                    id: dragCatcher
                    anchors.fill: parent
                    visible: win.dragging
                }

                // Smart positioning helpers for cards relative to avatarHitBox
                readonly property bool placeCardBelow: avatarHitBox.y < Math.round(260 * win.uiScale)
                readonly property real cardX: Math.max(12, Math.min(win.width - speechCard.width - 12, avatarHitBox.x + avatarHitBox.width - speechCard.width))
                readonly property real cardY: placeCardBelow
                    ? Math.min(win.height - speechCard.height - 12, avatarHitBox.y + avatarHitBox.height + Math.round(10 * win.uiScale))
                    : Math.max(12, avatarHitBox.y - speechCard.height - Math.round(10 * win.uiScale))

                // -------------------------------------------------------------
                // MINI TOAST BUBBLE (on right-click / autonomous reactions / IPC)
                // -------------------------------------------------------------
                Rectangle {
                    id: miniToast

                    visible: win.toastVisible && !win.panelOpen && !win.dragging
                    x: Math.max(12, Math.min(win.width - width - 12, avatarHitBox.x + avatarHitBox.width - width))
                    y: win.placeCardBelow
                        ? (avatarHitBox.y + avatarHitBox.height + Math.round(8 * win.uiScale))
                        : Math.max(12, avatarHitBox.y - height - Math.round(8 * win.uiScale))
                    width: Math.min(Math.round(280 * win.uiScale), toastText.implicitWidth + Math.round(24 * win.uiScale))
                    height: toastText.implicitHeight + Math.round(14 * win.uiScale)
                    radius: Math.round(14 * win.uiScale)
                    color: Qt.rgba(0.04, 0.05, 0.07, 0.92)
                    border.width: 1
                    border.color: Qt.alpha(Colours.palette.m3primary, 0.45)

                    StyledText {
                        id: toastText

                        anchors.centerIn: parent
                        width: Math.min(implicitWidth, Math.round(252 * win.uiScale))
                        wrapMode: Text.WordWrap
                        text: win.speechText
                        color: "#ffffff"
                        font.pixelSize: Math.round(11.5 * win.uiScale)
                        font.weight: Font.Medium
                    }
                }

                // -------------------------------------------------------------
                // INTERACTIVE SPEECH / ACTION / STREAMING AI CARD
                // -------------------------------------------------------------
                Rectangle {
                    id: speechCard

                    visible: win.panelOpen && !win.dragging
                    x: win.cardX
                    y: win.cardY
                    width: Math.round(320 * win.uiScale)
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

                        // Header: Pet name + model switcher pill + close
                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 6

                            StyledText {
                                Layout.fillWidth: true
                                text: CompanionStore.petName
                                color: Colours.palette.m3primary
                                font.pixelSize: Math.round(12 * win.uiScale)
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

                        // Live streaming speech reply area
                        StyledText {
                            Layout.fillWidth: true
                            wrapMode: Text.WordWrap
                            maximumLineCount: 6
                            elide: Text.ElideRight
                            textFormat: Text.MarkdownText
                            text: (brain.busy && !win.speechText)
                                ? qsTr("Думаю...")
                                : (win.speechText || brain.contextualGreeting())
                            color: "#ffffff"
                            linkColor: Colours.palette.m3primary
                            font.pixelSize: Math.round(12 * win.uiScale)
                            lineHeight: 1.28
                            onLinkActivated: link => Qt.openUrlExternally(link)
                        }

                        // Quick action chips (Vision / Voice / Pomodoro / Walk)
                        RowLayout {
                            Layout.fillWidth: true
                            spacing: Math.round(6 * win.uiScale)

                            Repeater {
                                model: [
                                    { id: "vision", icon: "visibility", label: "Экран" },
                                    { id: "voice", icon: brain.listening ? "stop_circle" : "mic", label: brain.listening ? "Стоп" : "Голос" },
                                    { id: "pomodoro", icon: "timer", label: CompanionStore.pomodoroPhase === "idle" ? "Фокус" : "Стоп" },
                                    { id: "ball", icon: "sports_tennis", label: win.ballActive ? "Убрать" : "Мячик" }
                                ]

                                delegate: Rectangle {
                                    id: chip

                                    required property var modelData
                                    readonly property bool isActiveVoice: chip.modelData.id === "voice" && brain.listening
                                    readonly property bool isActivePomo: chip.modelData.id === "pomodoro" && CompanionStore.pomodoroPhase !== "idle"

                                    Layout.fillWidth: true
                                    Layout.preferredHeight: Math.round(28 * win.uiScale)
                                    radius: Math.round(10 * win.uiScale)
                                    color: isActiveVoice
                                        ? Qt.rgba(0.95, 0.28, 0.28, 0.38)
                                        : (isActivePomo
                                            ? Qt.rgba(0.98, 0.80, 0.08, 0.28)
                                            : (chipMa.containsMouse ? Qt.alpha(Colours.palette.m3primary, 0.28) : Qt.rgba(1, 1, 1, 0.08)))

                                    RowLayout {
                                        anchors.centerIn: parent
                                        spacing: 4

                                        MaterialIcon {
                                            text: chip.modelData.icon
                                            color: chip.isActiveVoice ? "#f87171" : (chipMa.containsMouse ? Colours.palette.m3primary : Qt.rgba(1, 1, 1, 0.85))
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
                                            if (chip.modelData.id === "vision") {
                                                win.speechText = "";
                                                brain.askVision(qsTr("Посмотри на мой экран и кратко опиши, что там происходит или помоги с тем, что видишь."));
                                                return;
                                            }
                                            if (chip.modelData.id === "voice") {
                                                win.speechText = brain.listening ? qsTr("Распознаю речь...") : qsTr("🎤 Слушаю... нажми «Стоп», когда закончишь.");
                                                brain.toggleVoice();
                                                return;
                                            }
                                            if (chip.modelData.id === "pomodoro") {
                                                if (CompanionStore.pomodoroPhase !== "idle") {
                                                    const r1 = brain.executeAction("pomodoro_stop");
                                                    win.speechText = r1;
                                                    brain.speakText(r1);
                                                } else {
                                                    const r2 = brain.executeAction("pomodoro:25");
                                                    win.speechText = r2;
                                                    brain.speakText(r2);
                                                }
                                                return;
                                            }
                                            if (chip.modelData.id === "ball") {
                                                const wasActive = win.ballActive;
                                                win.toggleBallGame();
                                                if (!wasActive)
                                                    brain.speakText(qsTr("Лови мячик! Кидай мышкой, я поймаю!"));
                                                return;
                                            }
                                        }
                                    }
                                }
                            }
                        }

                        // Command / AI chat input box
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
                                        text: CompanionStore.aiReady
                                            ? qsTr("Спроси %1...").arg(CompanionStore.petName)
                                            : qsTr("/qr, /wall, /stats (или API-ключ)...")
                                        color: Qt.rgba(1, 1, 1, 0.42)
                                        font.pixelSize: Math.round(11 * win.uiScale)
                                        elide: Text.ElideRight
                                    }

                                    Keys.onReturnPressed: {
                                        const q = promptInput.text;
                                        promptInput.text = "";
                                        win.speechText = "";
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
                                        text: brain.busy ? "hourglass_top" : "arrow_upward"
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
                                            win.speechText = "";
                                            brain.submitPrompt(q);
                                        }
                                    }
                                }
                            }
                        }
                    }
                }

                // -------------------------------------------------------------
                // FLOATING COMPANION AVATAR (ZERO-JITTER DRAG / CLICK / RCLICK)
                // -------------------------------------------------------------
                Item {
                    id: avatarHitBox

                    width: avatar.implicitWidth
                    height: avatar.implicitHeight

                    // Glowing drop ring when dragging a file/image over the companion
                    Rectangle {
                        anchors.centerIn: parent
                        width: parent.width + 10
                        height: parent.height + 10
                        radius: width / 2
                        visible: win.fileDragHover
                        color: Qt.alpha(Colours.palette.m3primary, 0.16)
                        border.width: 2
                        border.color: Colours.palette.m3primary
                    }

                    DropArea {
                        anchors.fill: parent
                        anchors.margins: -8
                        onEntered: drag => {
                            if (drag.hasUrls) {
                                win.fileDragHover = true;
                                win.wakeUp();
                                win.stopWalking();
                                win.showQuickToast(qsTr("Брось файл сюда — разберу! 📎"), "curious");
                                drag.acceptProposedAction();
                            }
                        }
                        onExited: win.fileDragHover = false
                        onDropped: drop => {
                            win.fileDragHover = false;
                            if (drop.hasUrls && drop.urls.length > 0) {
                                const firstUrl = String(drop.urls[0]);
                                win.toastVisible = false;
                                win.panelOpen = true;
                                win.speechText = "";
                                brain.analyzeFile(firstUrl);
                                drop.acceptProposedAction();
                            }
                        }
                    }

                    CompanionAvatar {
                        id: avatar

                        anchors.centerIn: parent
                        modelId: CompanionStore.model
                        mood: brain.listening
                            ? "listening"
                            : (win.fileDragHover
                                ? "curious"
                                : (brain.busy || brain.transcribing
                                    ? "thinking"
                                    : (CompanionStore.pomodoroPhase === "focus" ? "focus" : win.currentMood)))
                        walking: win.walking
                        facingDir: win.facingDir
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
                        acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
                        cursorShape: win.dragging ? Qt.ClosedHandCursor : Qt.PointingHandCursor

                        onEntered: win.wakeUp()

                        onPressed: mouse => {
                            win.wakeUp();
                            win.stopWalking();
                            if (mouse.button === Qt.LeftButton) {
                                const pt = avatarMa.mapToItem(win.contentItem, mouse.x, mouse.y);
                                win.dragging = false;
                                win.dragAnchorX = pt.x;
                                win.dragAnchorY = pt.y;
                                win.dragAvatarStartX = avatarHitBox.x;
                                win.dragAvatarStartY = avatarHitBox.y;
                            }
                        }

                        onDoubleClicked: mouse => {
                            if (mouse.button === Qt.LeftButton) {
                                win.panelOpen = false;
                                win.showQuickToast(qsTr("Мурр, спасибо за поглаживание! ♥"), "love");
                            }
                        }

                        onPositionChanged: mouse => {
                            if (pressedButtons & Qt.LeftButton) {
                                const pt = avatarMa.mapToItem(win.contentItem, mouse.x, mouse.y);
                                const dx = pt.x - win.dragAnchorX;
                                const dy = pt.y - win.dragAnchorY;
                                if (!win.dragging && (Math.abs(dx) > 6 || Math.abs(dy) > 6))
                                    win.dragging = true;
                                if (win.dragging) {
                                    const maxX = Math.max(8, win.width - avatarHitBox.width - 8);
                                    const maxY = Math.max(8, win.height - avatarHitBox.height - 8);
                                    avatarHitBox.x = Math.max(8, Math.min(maxX, Math.round(win.dragAvatarStartX + dx)));
                                    avatarHitBox.y = Math.max(8, Math.min(maxY, Math.round(win.dragAvatarStartY + dy)));
                                }
                            }
                        }

                        onReleased: mouse => {
                            if (mouse.button === Qt.LeftButton) {
                                if (win.dragging) {
                                    win.dragging = false;
                                    const mr = Math.max(8, Math.round(win.width - avatarHitBox.width - avatarHitBox.x));
                                    const mb = Math.max(8, Math.round(win.height - avatarHitBox.height - avatarHitBox.y));
                                    CompanionStore.setMargins(mr, mb);
                                } else {
                                    const now = Date.now();
                                    if (now - win.lastPokeMs < 1100)
                                        win.pokeCount++;
                                    else
                                        win.pokeCount = 1;
                                    win.lastPokeMs = now;

                                    if (win.pokeCount >= 5) {
                                        win.pokeCount = 0;
                                        win.panelOpen = false;
                                        win.showQuickToast(qsTr("Эй, щекотно же! >.<"), "grumpy");
                                        return;
                                    }

                                    win.toastVisible = false;
                                    win.panelOpen = !win.panelOpen;
                                    if (win.panelOpen) {
                                        win.speechText = brain.contextualGreeting();
                                        avatar.triggerJoy();
                                    }
                                }
                            } else if (mouse.button === Qt.RightButton) {
                                const label = CompanionStore.cycleModel();
                                win.showQuickToast(qsTr("Облик: %1").arg(label), "happy");
                            } else if (mouse.button === Qt.MiddleButton) {
                                win.triggerWalkNow();
                                win.showQuickToast(qsTr("Пошёл гулять! 🐾"), "excited");
                            }
                        }
                    }
                }
            }
        }
    }
}
