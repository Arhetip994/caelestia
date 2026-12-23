pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Services.Mpris
import Caelestia.Config
import Caelestia.Services
import qs.services

// Streaming + Vision + Tool-Calling AI Brain shared by CompanionPet and CompanionChatPanel.
Item {
    id: root

    visible: false

    property var regionSelector: null
    property string currentScreenName: ""
    property bool busy: false
    property bool listening: false
    property bool transcribing: false
    property string streamingPreview: ""

    property int _streamMsgIdx: -1
    property string _streamBuffer: ""
    property string _pendingVisionPrompt: ""
    property int _runningCmdMsgIdx: -1

    readonly property var effectiveRegionSelector: regionSelector ?? ShellState.shellRoot?.regionSelector ?? null
    readonly property string backendScriptPath: Quickshell.shellPath("scripts/companion_ai.py")
    readonly property string voiceScriptPath: Quickshell.shellPath("scripts/companion_voice.py")
    readonly property string ttsScriptPath: Quickshell.shellPath("scripts/companion_tts.py")
    readonly property string voiceWavPath: "/tmp/qs-companion-voice.wav"

    signal replied(string text)
    signal streamUpdated(string text)
    signal moodRequested(string mood)
    signal ballRequested()

    function speakText(text: string): void {
        if (!CompanionStore.ttsEnabled || !text)
            return;
        const clean = String(text).trim();
        if (!clean)
            return;
        Quickshell.execDetached(["python3", root.ttsScriptPath, clean, CompanionStore.ttsVoice || "ru-RU-DmitryNeural"]);
    }

    function explainSelectedText(): void {
        if (busy || explainProc.running)
            return;
        explainProc.clipText = "";
        explainProc.running = true;
    }

    Process {
        id: explainProc

        property string clipText: ""

        command: ["bash", "-c", "wl-paste --primary 2>/dev/null || wl-paste 2>/dev/null || true"]
        stdout: SplitParser {
            splitMarker: ""
            onRead: chunk => { explainProc.clipText += chunk; }
        }
        onRunningChanged: {
            if (!running) {
                const t = explainProc.clipText.trim().slice(0, 1400);
                explainProc.clipText = "";
                if (!t) {
                    root.emitLocalReply(qsTr("Выдели сначала слово, фразу или ошибку — я сразу переведу или объясню!"));
                    return;
                }
                if (!CompanionStore.aiReady) {
                    root.emitLocalReply(qsTr("Выделено: «%1». Подключи ИИ для перевода/объяснения.").arg(t.slice(0, 90)));
                    return;
                }
                CompanionStore.pushMessage("user", "🔎 " + t.slice(0, 120), null);
                root.askLlm(
                    "Пользователь выделил этот фрагмент на экране. Если это иностранный текст — дай точный перевод на русский. Если это код, термин или текст ошибки — кратко (2-3 предложения) объясни суть и как исправить:\n\n" + t,
                    ""
                );
            }
        }
    }

    function toggleVoice(): void {
        if (transcribing || busy)
            return;
        if (listening)
            stopVoice();
        else
            startVoice();
    }

    function startVoice(): void {
        if (listening || transcribing || busy)
            return;
        listening = true;
        moodRequested("listening");
        voiceRecProc.command = ["bash", "-c", `rm -f '${root.voiceWavPath}' && exec pw-record --rate 16000 --channels 1 '${root.voiceWavPath}'`];
        voiceRecProc.running = true;
        voiceMaxTimer.restart();
    }

    function stopVoice(): void {
        if (!listening)
            return;
        voiceMaxTimer.stop();
        listening = false;
        // Gracefully stop pw-record so WAV header is flushed cleanly
        Quickshell.execDetached(["pkill", "-INT", "-f", `pw-record.*${root.voiceWavPath}`]);
        voiceSttDelayTimer.restart();
    }

    Timer {
        id: voiceMaxTimer
        interval: 20000
        repeat: false
        onTriggered: root.stopVoice()
    }

    Timer {
        id: voiceSttDelayTimer
        interval: 220
        repeat: false
        onTriggered: {
            root.transcribing = true;
            root.moodRequested("thinking");
            voiceSttProc.collected = "";
            voiceSttProc.command = [
                "python3", "-u", root.voiceScriptPath,
                root.voiceWavPath,
                CompanionStore.voiceLang || "ru-RU",
                CompanionStore.whisperApiKey || "",
                CompanionStore.whisperEndpoint || ""
            ];
            voiceSttProc.running = true;
        }
    }

    Process {
        id: voiceRecProc
    }

    Process {
        id: voiceSttProc

        property string collected: ""

        stdout: SplitParser {
            onRead: line => { voiceSttProc.collected += line; }
        }

        onRunningChanged: {
            if (!running) {
                root.transcribing = false;
                const raw = (voiceSttProc.collected || "").trim();
                voiceSttProc.collected = "";
                try {
                    const res = JSON.parse(raw);
                    if (res.ok && res.text) {
                        root.submitPrompt(res.text);
                    } else {
                        root.emitLocalReply(res.error || qsTr("Речь не распознана."));
                    }
                } catch (e) {
                    root.emitLocalReply(raw || qsTr("Ошибка распознавания речи."));
                }
            }
        }
    }

    function contextualGreeting(): string {
        const player = Players.active;
        if (player && player.playbackState === MprisPlaybackState.Playing && player.trackTitle) {
            return qsTr("Качаем под «%1»").arg(player.trackTitle);
        }
        const cpu = Math.round((Cpu.percentage ?? 0) * 100);
        if (cpu >= 75) {
            return qsTr("CPU разогрет до %1% — держимся!").arg(cpu);
        }
        if (GameMode.enabled) {
            return qsTr("Игровой режим активен. Удачи в катке!");
        }
        const hour = new Date().getHours();
        if (hour < 6)
            return qsTr("Ночной режим. Чем займёмся?");
        if (hour < 12)
            return qsTr("Доброе утро! Я %1, готов к задачам.").arg(CompanionStore.petName);
        if (hour < 18)
            return qsTr("На связи! Нажми кнопку или напиши мне.");
        return qsTr("Добрый вечер! Могу посмотреть на экран, отсканировать QR или помочь с задачами.");
    }

    function executeAction(rawAction: string): string {
        const parts = String(rawAction || "").split(":");
        const act = (parts[0] || "").trim().toLowerCase();
        const arg = parts.slice(1).join(":").trim();

        if (act === "qr") {
            effectiveRegionSelector?.qr();
            return qsTr("Выделяй QR-код на экране!");
        }
        if (act === "screenshot") {
            effectiveRegionSelector?.screenshot();
            return qsTr("Открываю выделение для скриншота.");
        }
        if (act === "ocr") {
            effectiveRegionSelector?.ocr();
            return qsTr("Выделяй текст для распознавания.");
        }
        if (act === "wall") {
            const scr = root.currentScreenName || CompanionStore.screen;
            if (Wallpapers.hasSkwd && scr && scr !== "active")
                Quickshell.execDetached(["skwd-helm", "random", "-o", scr]);
            else
                Wallpapers.random();
            return qsTr("Поставил свежие обои!");
        }
        if (act === "play") {
            if (Players.active) {
                Players.active.togglePlaying();
                return qsTr("Переключил воспроизведение.");
            }
            return qsTr("Активный плеер не найден.");
        }
        if (act === "next") {
            if (Players.active) {
                Players.active.next();
                return qsTr("Включил следующий трек.");
            }
            return qsTr("Активный плеер не найден.");
        }
        if (act === "prev") {
            if (Players.active) {
                Players.active.previous();
                return qsTr("Вернул предыдущий трек.");
            }
            return qsTr("Активный плеер не найден.");
        }
        if (act === "gamemode") {
            GameMode.enabled = !GameMode.enabled;
            return GameMode.enabled ? qsTr("Игровой режим включён!") : qsTr("Игровой режим выключен.");
        }
        if (act === "model") {
            const name = CompanionStore.cycleModel();
            return qsTr("Переключился на «%1»").arg(name);
        }
        if (act === "stats") {
            const cpu = Math.round((Cpu.percentage ?? 0) * 100);
            const mem = Math.round((Memory.percentage ?? 0) * 100);
            return qsTr("CPU: %1% · RAM: %2%").arg(cpu).arg(mem);
        }
        if (act === "volume") {
            const num = parseInt(arg, 10);
            if (!isNaN(num) && Audio.sink?.audio) {
                const clamped = Math.max(0, Math.min(100, num));
                Audio.sink.audio.volume = clamped / 100.0;
                Audio.sink.audio.muted = false;
                return qsTr("Громкость установлена на %1%.").arg(clamped);
            }
            return qsTr("Не удалось изменить громкость.");
        }
        if (act === "mute") {
            if (Audio.sink?.audio) {
                Audio.sink.audio.muted = !Audio.sink.audio.muted;
                return Audio.sink.audio.muted ? qsTr("Звук выключен.") : qsTr("Звук включён.");
            }
            return "";
        }
        if (act === "timer") {
            const mins = Math.max(1, Math.min(240, parseInt(arg, 10) || 10));
            Timers.start(mins * 60, qsTr("Таймер (%1 мин)").arg(mins));
            return qsTr("Запустил таймер на %1 мин.").arg(mins);
        }
        if (act === "dnd") {
            const wantOn = arg === "on" || arg === "1" || arg === "true" || (!arg && !Notifs.quiet);
            Notifs.quiet = wantOn;
            return wantOn ? qsTr("Режим «Не беспокоить» включён.") : qsTr("Режим «Не беспокоить» выключен.");
        }
        if (act === "open" && arg) {
            // Safe app launcher (no shell metacharacters)
            const safeApp = arg.replace(/[^a-zA-Z0-9._\-+:/ ]/g, "").trim();
            if (safeApp) {
                Quickshell.execDetached(["bash", "-c", `nohup ${safeApp} >/dev/null 2>&1 &`]);
                return qsTr("Запускаю %1...").arg(safeApp);
            }
            return "";
        }
        if (act === "close" && arg) {
            const safeProc = arg.replace(/[^a-zA-Z0-9._\-]/g, "").trim();
            if (safeProc) {
                Quickshell.execDetached(["pkill", "-TERM", "-i", safeProc]);
                return qsTr("Отправил сигнал закрытия для %1.").arg(safeProc);
            }
            return "";
        }
        if (act === "find" && arg) {
            const safeQ = arg.replace(/['"`$\\]/g, "").trim();
            if (safeQ) {
                findProc.command = ["bash", "-c", `find "$HOME" -maxdepth 4 -iname "*${safeQ}*" -not -path "*/.*" 2>/dev/null | head -n 6`];
                findProc.running = true;
                return qsTr("Ищу «%1»...").arg(safeQ);
            }
            return "";
        }
        if (act === "translate") {
            translateProc.running = true;
            return qsTr("Беру выделенный текст для перевода...");
        }
        if (act === "vision") {
            askVision(arg || qsTr("Посмотри на экран и кратко опиши, что там происходит или помоги с тем, что видишь."));
            return "";
        }
        if (act === "walk") {
            CompanionStore.roamingEnabled = true;
            CompanionStore.save();
            moodRequested("excited");
            return qsTr("Пошёл гулять по рабочему столу! 🐾");
        }
        if (act === "stay") {
            CompanionStore.roamingEnabled = false;
            CompanionStore.save();
            moodRequested("normal");
            return qsTr("Хорошо, сижу на месте.");
        }
        if (act === "pet" || act === "love") {
            moodRequested("love");
            return qsTr("Мурр, спасибо! ♥");
        }
        if (act === "dance" || act === "excited") {
            moodRequested("excited");
            return qsTr("Погнали танцевать! ✦");
        }
        if (act === "sleep") {
            moodRequested("sleepy");
            return qsTr("Ладно, чуть-чуть подремлю... zZz");
        }
        if (act === "curious") {
            moodRequested("curious");
            return qsTr("Хмм, что тут у нас?");
        }
        if (act === "pomodoro") {
            const mins = parseInt(arg, 10) || CompanionStore.pomodoroFocusMinutes || 25;
            CompanionStore.startPomodoro(mins, CompanionStore.pomodoroBreakMinutes || 5);
            moodRequested("focus");
            return qsTr("🍅 Фокус-сессия на %1 мин запущена! Надеваю очки и не отвлекаю.").arg(mins);
        }
        if (act === "pomodoro_stop") {
            CompanionStore.stopPomodoro();
            moodRequested("normal");
            return qsTr("Помодоро остановлен.");
        }
        if (act === "ball" || act === "playball") {
            ballRequested();
            moodRequested("excited");
            return qsTr("Лови мячик! Кидай мышкой — я поймаю! 🎾");
        }
        return "";
    }

    function emitLocalReply(text: string): void {
        CompanionStore.pushMessage("assistant", text, null);
        root.streamingPreview = text;
        replied(text);
        speakText(text);
    }

    function submitPrompt(rawInput: string): void {
        const text = (rawInput || "").trim();
        if (!text || busy)
            return;
        CompanionStore.pushMessage("user", text, null);
        const low = text.toLowerCase();

        // Instant offline slash/keyword commands
        if (low === "/qr" || low === "qr") {
            emitLocalReply(executeAction("qr"));
            return;
        }
        if (low === "/shot") {
            emitLocalReply(executeAction("screenshot"));
            return;
        }
        if (low === "/ocr") {
            emitLocalReply(executeAction("ocr"));
            return;
        }
        if (low === "/wall") {
            emitLocalReply(executeAction("wall"));
            return;
        }
        if (low === "/play") {
            emitLocalReply(executeAction("play"));
            return;
        }
        if (low === "/next") {
            emitLocalReply(executeAction("next"));
            return;
        }
        if (low === "/game") {
            emitLocalReply(executeAction("gamemode"));
            return;
        }
        if (low === "/model") {
            emitLocalReply(executeAction("model"));
            return;
        }
        if (low === "/stats") {
            emitLocalReply(executeAction("stats"));
            return;
        }
        if (low === "/vision" || low === "/screen") {
            askVision(qsTr("Посмотри на мой экран и кратко расскажи, что на нём, или помоги, если видишь ошибку."));
            return;
        }
        if (low === "/tr" || low === "/translate") {
            translateProc.running = true;
            return;
        }
        if (low === "/walk" || low === "погуляй") {
            emitLocalReply(executeAction("walk"));
            return;
        }
        if (low === "/stay" || low === "стой") {
            emitLocalReply(executeAction("stay"));
            return;
        }
        if (low === "/pet" || low === "погладить") {
            emitLocalReply(executeAction("pet"));
            return;
        }
        if (low === "/dance" || low === "потанцуй") {
            emitLocalReply(executeAction("dance"));
            return;
        }
        if (low === "/sleep" || low === "поспи") {
            emitLocalReply(executeAction("sleep"));
            return;
        }
        if (low === "/pomodoro" || low === "/focus" || low === "помодоро" || low === "фокус") {
            emitLocalReply(executeAction("pomodoro:25"));
            return;
        }
        if (low === "/pomodoro_stop" || low === "стоп помодоро") {
            emitLocalReply(executeAction("pomodoro_stop"));
            return;
        }
        if (low === "/ball" || low === "мяч" || low === "мячик" || low.includes("поиграем")) {
            emitLocalReply(executeAction("ball"));
            return;
        }

        if (CompanionStore.aiReady) {
            // Auto-trigger Vision if user asks to look at the screen
            if (low.includes("на экране") || low.includes("посмотри экран") || low.includes("что за ошибка") || low.includes("видишь на экране")) {
                askVision(text, true);
                return;
            }
            askLlm(text, "");
            return;
        }

        if (low.includes("привет") || low.includes("ку") || low.includes("хай")) {
            emitLocalReply(qsTr("Привет! Я %1. Сейчас работаю в локальном режиме (/qr, /shot, /wall, /stats, /play). Добавь API-ключ в Nexus → Компаньон и ИИ, и я оживу на полную!").arg(CompanionStore.petName));
            return;
        }
        emitLocalReply(qsTr("Добавь API-ключ в Nexus → Компаньон и ИИ для живого ИИ и зрения. Локально доступны: /qr · /shot · /wall · /play · /stats · /model."));
    }

    function askVision(promptText: string, alreadyPushedUser): void {
        if (busy)
            return;
        if (!CompanionStore.aiReady) {
            emitLocalReply(qsTr("Для анализа экрана (Vision) нужен API-ключ в Nexus → Компаньон и ИИ."));
            return;
        }
        const q = (promptText || "").trim() || qsTr("Посмотри на экран и объясни, что на нём.");
        if (!alreadyPushedUser)
            CompanionStore.pushMessage("user", q, { hasImage: true });
        root._pendingVisionPrompt = q;
        root.busy = true;
        moodRequested("thinking");
        visionCaptureProc.command = [
            "bash", "-c",
            "rm -f /tmp/qs-companion-vis.png /tmp/qs-companion-vis.jpg && " +
            "spectacle -b -n -m -o /tmp/qs-companion-vis.png && " +
            "magick /tmp/qs-companion-vis.png -resize '1280x1280>' -quality 82 /tmp/qs-companion-vis.jpg && " +
            "rm -f /tmp/qs-companion-vis.png && echo OK"
        ];
        visionCaptureProc.running = true;
    }

    function analyzeFile(rawPath: string): void {
        if (busy || !rawPath)
            return;
        const localPath = rawPath.startsWith("file://") ? decodeURIComponent(rawPath.slice(7)) : rawPath;
        const parts = localPath.split("/");
        const fname = parts[parts.length - 1] || localPath;
        const isImg = /\.(png|jpe?g|webp|gif|bmp)$/i.test(fname);

        if (!CompanionStore.aiReady) {
            emitLocalReply(qsTr("Получил файл «%1». Подключи ИИ в Nexus → Компаньон и ИИ, чтобы я мог его проанализировать!").arg(fname));
            return;
        }

        CompanionStore.pushMessage("user", (isImg ? "🖼️ " : "📎 ") + fname, { hasImage: isImg });
        const prompt = isImg
            ? qsTr("Посмотри на это изображение (%1) и кратко опиши, что на нём, или помоги, если там код/ошибка.").arg(fname)
            : qsTr("Проанализируй прикреплённый файл (%1): кратко объясни суть, структуру и отметь возможные ошибки или улучшения.").arg(fname);
        askLlm(prompt, isImg ? localPath : "", isImg ? "" : localPath);
    }

    function askLlm(promptText: string, imagePath: string, filePath): void {
        root.busy = true;
        moodRequested("thinking");

        const persona = (CompanionStore.aiSystemPrompt || "").trim();
        const toolsHint =
            " Тебя зовут " + CompanionStore.petName + "." +
            " Если пользователь просит выполнить действие на ПК, добавь в конец ответа ОДИН из тегов:" +
            " [ACTION:qr] (скан QR), [ACTION:screenshot] (скриншот), [ACTION:ocr] (распознать текст)," +
            " [ACTION:wall] (сменить обои), [ACTION:play] (плей/пауза), [ACTION:next] (след. трек), [ACTION:prev] (пред. трек)," +
            " [ACTION:gamemode] (игровой режим), [ACTION:stats] (CPU/RAM), [ACTION:model] (сменить облик)," +
            " [ACTION:volume:50] (громкость 0-100), [ACTION:mute] (выкл/вкл звук), [ACTION:timer:10] (таймер на N мин)," +
            " [ACTION:dnd:on] или [ACTION:dnd:off] (не беспокоить), [ACTION:open:konsole] (открыть приложение)," +
            " [ACTION:close:firefox] (закрыть приложение), [ACTION:find:имя] (найти файл)," +
            " [ACTION:walk] (погулять по столу), [ACTION:stay] (остановиться), [ACTION:dance] (станцевать), [ACTION:love] (обрадоваться с сердечками), [ACTION:sleep] (подремать), [ACTION:ball] (поиграть с мячиком на экране), [ACTION:pomodoro:25] (запустить фокус-таймер Помодоро на N мин), [ACTION:pomodoro_stop] (остановить Помодоро)." +
            " Если для решения задачи лучше выполнить команду в терминале Linux, НЕ выдумывай её вывод — вместо этого добавь в конец тег [CMD:точная_команда], и пользователь сможет запустить её одной кнопкой подтверждения.";

        const recent = CompanionStore.chatHistory.slice(-9, -1).map(m => ({
            role: m.role === "user" ? "user" : "assistant",
            text: m.text || ""
        }));

        const reqObj = {
            mode: "chat",
            provider: CompanionStore.aiProvider || "opencode",
            model: CompanionStore.aiModel || "xingchi/gpt-6.1-sol",
            apiKey: (CompanionStore.aiApiKey || "").trim(),
            endpoint: (CompanionStore.aiEndpoint || "").trim(),
            sessionId: CompanionStore.opencodeSessionId || "",
            autoApprove: CompanionStore.opencodeAutoApprove,
            workdir: CompanionStore.opencodeWorkdir || "~",
            systemPrompt: persona + toolsHint,
            history: recent,
            prompt: promptText,
            imagePath: imagePath || "",
            filePath: filePath || ""
        };

        root._streamBuffer = "";
        root.streamingPreview = "";
        root._streamMsgIdx = CompanionStore.startStreamingMessage();

        const reqB64 = Qt.btoa(unescape(encodeURIComponent(JSON.stringify(reqObj))));
        llmProc.command = [
            "bash", "-c",
            `printf '%s' '${reqB64}' | base64 -d | python3 -u '${root.backendScriptPath}'; rm -f /tmp/qs-companion-vis.jpg`
        ];
        llmProc.running = true;
    }

    function runConfirmedCommand(msgIdx: int, cmdStr: string): void {
        if (!cmdStr || cmdProc.running)
            return;
        root._runningCmdMsgIdx = msgIdx;
        CompanionStore.updateCommandStatus(msgIdx, "running", "");
        cmdProc.collected = "";
        cmdProc.command = ["bash", "-c", cmdStr + " 2>&1 | head -c 2400"];
        cmdProc.running = true;
    }

    function cancelCommand(msgIdx: int): void {
        CompanionStore.updateCommandStatus(msgIdx, "cancelled", "");
    }

    Process {
        id: visionCaptureProc

        property string out: ""

        stdout: SplitParser {
            onRead: line => { visionCaptureProc.out += line; }
        }

        onRunningChanged: {
            if (!running) {
                const ok = visionCaptureProc.out.indexOf("OK") !== -1;
                visionCaptureProc.out = "";
                const p = root._pendingVisionPrompt;
                root._pendingVisionPrompt = "";
                if (ok) {
                    root.askLlm(p, "/tmp/qs-companion-vis.jpg");
                } else {
                    root.busy = false;
                    root.emitLocalReply(qsTr("Не удалось снять экран для Vision."));
                }
            }
        }
    }

    Process {
        id: translateProc

        property string clipText: ""

        command: ["bash", "-c", "wl-paste --primary 2>/dev/null || wl-paste 2>/dev/null || true"]
        stdout: SplitParser {
            splitMarker: ""
            onRead: chunk => { translateProc.clipText += chunk; }
        }
        onRunningChanged: {
            if (!running) {
                const t = translateProc.clipText.trim().slice(0, 1500);
                translateProc.clipText = "";
                if (!t) {
                    root.emitLocalReply(qsTr("Буфер выделения пуст — сначала выдели текст."));
                    return;
                }
                if (!CompanionStore.aiReady) {
                    root.emitLocalReply(qsTr("Выделено: «%1». Для перевода нужен API-ключ.").arg(t.slice(0, 80)));
                    return;
                }
                root.askLlm("Переведи этот текст (если он на английском — на русский, если на русском — на английский). Дай только чистый перевод:\n\n" + t, "");
            }
        }
    }

    Process {
        id: findProc

        property string found: ""

        stdout: SplitParser {
            splitMarker: ""
            onRead: chunk => { findProc.found += chunk; }
        }
        onRunningChanged: {
            if (!running) {
                const out = findProc.found.trim();
                findProc.found = "";
                if (out)
                    root.emitLocalReply(qsTr("Нашёл файлы:\n") + out);
                else
                    root.emitLocalReply(qsTr("Ничего не нашёл в домашней папке."));
            }
        }
    }

    Process {
        id: cmdProc

        property string collected: ""

        stdout: SplitParser {
            splitMarker: ""
            onRead: chunk => { cmdProc.collected += chunk; }
        }
        onRunningChanged: {
            if (!running && root._runningCmdMsgIdx >= 0) {
                const out = (cmdProc.collected || "").trim() || qsTr("(выполнено без вывода)");
                CompanionStore.updateCommandStatus(root._runningCmdMsgIdx, "done", out);
                root._runningCmdMsgIdx = -1;
                cmdProc.collected = "";
            }
        }
    }

    Process {
        id: llmProc

        stdout: SplitParser {
            onRead: line => {
                const s = (line || "").trim();
                if (!s)
                    return;
                try {
                    const evt = JSON.parse(s);
                    if (evt.type === "session" && evt.sessionId) {
                        CompanionStore.setOpencodeSessionId(evt.sessionId);
                    } else if (evt.type === "status" && evt.text && !root._streamBuffer) {
                        root.streamingPreview = evt.text;
                        CompanionStore.updateStreamingMessage(root._streamMsgIdx, evt.text);
                        root.streamUpdated(evt.text);
                    } else if (evt.type === "delta" && evt.text) {
                        root._streamBuffer += evt.text;
                        // Hide incomplete tag brackets during live stream
                        const cleanPreview = root._streamBuffer.replace(/\[(ACTION|CMD):[^\]]*\]?/gi, "").trim();
                        root.streamingPreview = cleanPreview;
                        CompanionStore.updateStreamingMessage(root._streamMsgIdx, cleanPreview);
                        root.streamUpdated(cleanPreview);
                    } else if (evt.type === "error" && evt.text) {
                        root._streamBuffer = evt.text;
                    }
                } catch (e) {
                    // ignore partial lines
                }
            }
        }

        onRunningChanged: {
            if (!running) {
                root.busy = false;
                let answer = (root._streamBuffer || "").trim();
                root._streamBuffer = "";
                if (!answer)
                    answer = qsTr("Не получил ответ от ИИ.");

                // Parse optional [CMD:...] safe confirmation tag
                let pendingCmd = "";
                const cmdMatch = answer.match(/\[CMD:([^\]]+)\]/i);
                if (cmdMatch) {
                    pendingCmd = cmdMatch[1].trim();
                    answer = answer.replace(/\[CMD:[^\]]+\]/gi, "").trim();
                }

                // Parse optional [ACTION:...] tool tag
                const actMatch = answer.match(/\[ACTION:([^\]]+)\]/i);
                if (actMatch) {
                    answer = answer.replace(/\[ACTION:[^\]]+\]/gi, "").trim();
                    const actRes = root.executeAction(actMatch[1].trim());
                    if (!answer && actRes)
                        answer = actRes;
                }

                CompanionStore.finalizeStreamingMessage(root._streamMsgIdx, answer, pendingCmd);
                root._streamMsgIdx = -1;
                root.streamingPreview = answer;
                root.moodRequested("happy");
                root.replied(answer);
                root.speakText(answer);
            }
        }
    }
}
