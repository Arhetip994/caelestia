pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io
import qs.utils

// Persistent configuration, disk-backed chat history & cloud AI provider settings
// for the Desktop Companion Pet and Sidebar Companion tab.
// Config: ~/.config/caelestia/companion.json
// Chat:   ~/.config/caelestia/companion_chat.json
Singleton {
    id: root

    readonly property string configPath: `${Paths.config}/companion.json`
    readonly property string chatPath: `${Paths.config}/companion_chat.json`

    readonly property var availableModels: [
        { id: "antigravity", label: "Antigravity", icon: "change_history", sub: "Фирменная градиентная арка Antigravity" },
        { id: "gemini", label: "Звезда Gemini", icon: "auto_awesome", sub: "Сияющая 4-лучевая звезда с живыми глазами" },
        { id: "cat", label: "Кибер-котик", icon: "pets", sub: "Реагирует на CPU и качает под бас" },
        { id: "orb", label: "Плазма-сфера", icon: "blur_circular", sub: "Минималистичный AI-орб с живой волной" }
    ]

    readonly property var availableProviders: [
        { id: "opencode", label: "OpenCode Agent (CLI)", defaultModel: "xingchi/gpt-6.1-sol", defaultEndpoint: "" },
        { id: "gemini", label: "Google Gemini", defaultModel: "gemini-2.5-flash", defaultEndpoint: "" },
        { id: "openai", label: "OpenAI / Совместимый", defaultModel: "gpt-4o-mini", defaultEndpoint: "https://api.openai.com/v1/chat/completions" },
        { id: "openrouter", label: "OpenRouter", defaultModel: "google/gemini-2.5-flash", defaultEndpoint: "https://openrouter.ai/api/v1/chat/completions" }
    ]

    readonly property var personaPresets: [
        {
            id: "friendly",
            label: "Дружелюбный",
            icon: "sentiment_satisfied",
            prompt: "Ты живой, дружелюбный и остроумный компаньон на рабочем столе Linux (Caelestia KDE). Отвечай тепло, человечно, кратко и по делу на русском."
        },
        {
            id: "sarcastic",
            label: "Саркастичный",
            icon: "mood",
            prompt: "Ты харизматичный компаньон на Linux с лёгким добрым сарказмом и сухим юмором, но всегда реально помогаешь. Отвечай кратко и метко на русском."
        },
        {
            id: "minimalist",
            label: "Минималист",
            icon: "short_text",
            prompt: "Ты лаконичный ассистент на рабочем столе Linux. Отвечай максимально коротко, чётко и без воды на русском."
        },
        {
            id: "tech",
            label: "Технарь",
            icon: "terminal",
            prompt: "Ты опытный Linux/Arch/KDE-инженер и компаньон разработчика. Отвечай точно, технически грамотно и лаконично на русском."
        }
    ]

    property bool loaded: false
    property bool enabled: true
    property string petName: "Антигравити"
    property string model: "antigravity" // "antigravity" | "gemini" | "cat" | "orb"
    property string screen: "DP-3"
    property real scale: 1.0
    property int marginRight: 28
    property int marginBottom: 68
    property bool reactToAudio: true
    property bool reactToCpu: true
    property bool autonomousReactions: true
    property bool roamingEnabled: true
    property bool hideInFullscreen: true
    property bool hideInGameMode: true

    // Pomodoro Buddy state (shared between Pet, Sidebar Chat, and IPC)
    property string pomodoroPhase: "idle" // "idle" | "focus" | "break"
    property int pomodoroRemainingSec: 0
    property int pomodoroFocusMinutes: 25
    property int pomodoroBreakMinutes: 5
    property int pomodoroCompletedSessions: 0

    // Voice Push-to-Talk & TTS state
    property string voiceLang: "ru-RU"
    property string whisperApiKey: ""
    property string whisperEndpoint: ""
    property bool ttsEnabled: true
    property string ttsVoice: "ru-RU-DmitryNeural" // "ru-RU-DmitryNeural" | "ru-RU-SvetlanaNeural"

    signal pomodoroPhaseFinished(string finishedPhase, int completedSessions)

    function formatPomodoroTime(): string {
        const s = Math.max(0, pomodoroRemainingSec);
        const mins = Math.floor(s / 60);
        const secs = s % 60;
        return String(mins).padStart(2, "0") + ":" + String(secs).padStart(2, "0");
    }

    function startPomodoro(focusMin, breakMin): void {
        if (focusMin && focusMin > 0)
            pomodoroFocusMinutes = Math.max(1, Math.min(120, Math.round(focusMin)));
        if (breakMin && breakMin > 0)
            pomodoroBreakMinutes = Math.max(1, Math.min(30, Math.round(breakMin)));
        pomodoroPhase = "focus";
        pomodoroRemainingSec = pomodoroFocusMinutes * 60;
    }

    function stopPomodoro(): void {
        pomodoroPhase = "idle";
        pomodoroRemainingSec = 0;
    }

    Timer {
        id: pomodoroTickTimer
        interval: 1000
        repeat: true
        running: root.pomodoroPhase !== "idle"
        onTriggered: {
            if (root.pomodoroRemainingSec > 1) {
                root.pomodoroRemainingSec--;
            } else if (root.pomodoroPhase === "focus") {
                root.pomodoroCompletedSessions++;
                root.pomodoroPhase = "break";
                root.pomodoroRemainingSec = root.pomodoroBreakMinutes * 60;
                root.pomodoroPhaseFinished("focus", root.pomodoroCompletedSessions);
            } else if (root.pomodoroPhase === "break") {
                root.pomodoroPhase = "idle";
                root.pomodoroRemainingSec = 0;
                root.pomodoroPhaseFinished("break", root.pomodoroCompletedSessions);
            }
        }
    }

    // Cloud AI & OpenCode Agent configuration
    property string aiProvider: "opencode" // "opencode" | "gemini" | "openai" | "openrouter"
    property string aiModel: "xingchi/gpt-6.1-sol"
    property string aiEndpoint: ""
    property string aiApiKey: ""
    property string opencodeSessionId: ""
    property bool opencodeAutoApprove: true
    property string opencodeWorkdir: "~"
    property var opencodeModels: []
    property bool opencodeModelsLoading: false
    property var favoriteModels: [
        "xingchi/gpt-6.1-sol",
        "bansos/claude-opus-5.5",
        "bansos/gemini-4-neon"
    ]
    property var recentModels: []
    property string personaPreset: "friendly"
    property string aiSystemPrompt: personaPresets[0].prompt

    // Disk-persisted conversation shared between desktop pet bubble & sidebar tab
    // Item shape: { role: "user"|"assistant", text: string, time: string, streaming?: bool, cmd?: string, cmdStatus?: "pending"|"running"|"done"|"cancelled", cmdOutput?: string, hasImage?: bool }
    property var chatHistory: []

    readonly property bool aiReady: aiProvider === "opencode" || Boolean(aiApiKey && aiApiKey.trim().length > 0)

    function modelLabel(id: string): string {
        const hit = availableModels.find(m => m.id === id);
        return hit ? hit.label : id;
    }

    function providerInfo(id: string): var {
        return availableProviders.find(p => p.id === id) ?? availableProviders[0];
    }

    function nowTimeStr(): string {
        const now = new Date();
        return String(now.getHours()).padStart(2, "0") + ":" + String(now.getMinutes()).padStart(2, "0");
    }

    function pushMessage(role: string, text: string, extra): void {
        const trimmed = (text || "").trim();
        if (!trimmed && !(extra && extra.cmd))
            return;
        const next = chatHistory.slice();
        const entry = {
            role: role,
            text: trimmed,
            time: nowTimeStr(),
            streaming: Boolean(extra && extra.streaming),
            cmd: (extra && extra.cmd) ? String(extra.cmd) : "",
            cmdStatus: (extra && extra.cmd) ? "pending" : "",
            cmdOutput: "",
            hasImage: Boolean(extra && extra.hasImage)
        };
        next.push(entry);
        if (next.length > 50)
            next.splice(0, next.length - 50);
        chatHistory = next;
        if (!entry.streaming)
            saveChat();
    }

    function startStreamingMessage(): int {
        const next = chatHistory.slice();
        next.push({
            role: "assistant",
            text: "",
            time: nowTimeStr(),
            streaming: true,
            cmd: "",
            cmdStatus: "",
            cmdOutput: "",
            hasImage: false
        });
        if (next.length > 50)
            next.splice(0, next.length - 50);
        chatHistory = next;
        return chatHistory.length - 1;
    }

    function updateStreamingMessage(idx: int, fullText: string): void {
        if (idx < 0 || idx >= chatHistory.length)
            return;
        const next = chatHistory.slice();
        const item = Object.assign({}, next[idx]);
        item.text = fullText;
        next[idx] = item;
        chatHistory = next;
    }

    function finalizeStreamingMessage(idx: int, finalText: string, cmdStr: string): void {
        if (idx < 0 || idx >= chatHistory.length)
            return;
        const next = chatHistory.slice();
        const item = Object.assign({}, next[idx]);
        item.text = (finalText || "").trim();
        item.streaming = false;
        if (cmdStr) {
            item.cmd = cmdStr;
            item.cmdStatus = "pending";
        }
        next[idx] = item;
        chatHistory = next;
        saveChat();
    }

    function updateCommandStatus(idx: int, status: string, output: string): void {
        if (idx < 0 || idx >= chatHistory.length)
            return;
        const next = chatHistory.slice();
        const item = Object.assign({}, next[idx]);
        item.cmdStatus = status;
        if (output !== undefined)
            item.cmdOutput = output;
        next[idx] = item;
        chatHistory = next;
        saveChat();
    }

    function clearHistory(): void {
        chatHistory = [];
        opencodeSessionId = "";
        save();
        saveChat();
    }

    function setOpencodeSessionId(sid: string): void {
        if (opencodeSessionId === sid)
            return;
        opencodeSessionId = sid || "";
        save();
    }

    function selectAiModel(modelId: string): void {
        const clean = (modelId || "").trim();
        if (!clean)
            return;
        aiModel = clean;
        const nextRec = recentModels.filter(m => m !== clean);
        nextRec.unshift(clean);
        if (nextRec.length > 8)
            nextRec.length = 8;
        recentModels = nextRec;
        save();
    }

    function isFavoriteModel(modelId: string): bool {
        return favoriteModels.indexOf(modelId) !== -1;
    }

    function toggleFavoriteModel(modelId: string): void {
        const clean = (modelId || "").trim();
        if (!clean)
            return;
        const next = favoriteModels.slice();
        const idx = next.indexOf(clean);
        if (idx >= 0)
            next.splice(idx, 1);
        else
            next.unshift(clean);
        favoriteModels = next;
        save();
    }

    function refreshOpencodeModels(): void {
        if (opencodeModelsProc.running)
            return;
        opencodeModelsLoading = true;
        opencodeModelsProc.collected = "";
        opencodeModelsProc.running = true;
    }

    Process {
        id: opencodeModelsProc

        property string collected: ""

        command: ["bash", "-c", "OC=$(command -v opencode || echo \"$HOME/.opencode/bin/opencode\"); [ -x \"$OC\" ] && \"$OC\" models 2>/dev/null || true"]
        stdout: SplitParser {
            onRead: line => {
                const s = (line || "").trim();
                if (s && s.indexOf("/") !== -1 && s.indexOf(" ") === -1)
                    opencodeModelsProc.collected += s + "\n";
            }
        }
        onRunningChanged: {
            if (!running) {
                root.opencodeModelsLoading = false;
                const lines = opencodeModelsProc.collected.split("\n").map(s => s.trim()).filter(s => s.length > 0);
                if (lines.length > 0)
                    root.opencodeModels = lines;
                opencodeModelsProc.collected = "";
            }
        }
    }

    function setEnabled(v: bool): void {
        enabled = v;
        save();
    }

    function setPetName(name: string): void {
        petName = (name || "").trim() || "Антигравити";
        save();
    }

    function setPersonaPreset(presetId: string): void {
        const hit = personaPresets.find(p => p.id === presetId);
        if (!hit)
            return;
        personaPreset = hit.id;
        aiSystemPrompt = hit.prompt;
        save();
    }

    function setModel(id: string): void {
        if (!availableModels.some(m => m.id === id))
            return;
        model = id;
        save();
    }

    function cycleModel(): string {
        const idx = availableModels.findIndex(m => m.id === model);
        const next = availableModels[(idx + 1) % availableModels.length];
        model = next.id;
        save();
        return next.label;
    }

    function setProvider(id: string): void {
        const info = providerInfo(id);
        aiProvider = info.id;
        aiModel = info.defaultModel;
        aiEndpoint = info.defaultEndpoint;
        save();
    }

    function setScreen(scr: string): void {
        screen = scr;
        save();
    }

    function setScale(val: real): void {
        scale = Math.max(0.75, Math.min(1.5, Math.round(val * 100) / 100));
        save();
    }

    function setMargins(mr: int, mb: int): void {
        marginRight = Math.max(8, Math.min(2400, mr));
        marginBottom = Math.max(8, Math.min(2000, mb));
        save();
    }

    function save(): void {
        const payload = JSON.stringify({
            version: 3,
            enabled: root.enabled,
            petName: root.petName,
            model: root.model,
            screen: root.screen,
            scale: root.scale,
            marginRight: root.marginRight,
            marginBottom: root.marginBottom,
            reactToAudio: root.reactToAudio,
            reactToCpu: root.reactToCpu,
            autonomousReactions: root.autonomousReactions,
            roamingEnabled: root.roamingEnabled,
            ttsEnabled: root.ttsEnabled,
            ttsVoice: root.ttsVoice,
            hideInFullscreen: root.hideInFullscreen,
            hideInGameMode: root.hideInGameMode,
            aiProvider: root.aiProvider,
            aiModel: root.aiModel,
            aiEndpoint: root.aiEndpoint,
            aiApiKey: root.aiApiKey,
            opencodeSessionId: root.opencodeSessionId,
            opencodeAutoApprove: root.opencodeAutoApprove,
            opencodeWorkdir: root.opencodeWorkdir,
            favoriteModels: root.favoriteModels,
            recentModels: root.recentModels,
            personaPreset: root.personaPreset,
            aiSystemPrompt: root.aiSystemPrompt
        }, null, 2);
        configFile.setText(payload);
    }

    function saveChat(): void {
        const clean = chatHistory.slice(-50).map(m => ({
            role: m.role || "assistant",
            text: m.text || "",
            time: m.time || "",
            cmd: m.cmd || "",
            cmdStatus: m.cmdStatus === "running" ? "pending" : (m.cmdStatus || ""),
            cmdOutput: m.cmdOutput || "",
            hasImage: Boolean(m.hasImage)
        }));
        chatFile.setText(JSON.stringify({ version: 1, messages: clean }, null, 2));
    }

    FileView {
        id: configFile

        path: root.configPath
        printErrors: false
        onLoaded: {
            try {
                const raw = text();
                if (raw && raw.trim().length > 0) {
                    const data = JSON.parse(raw);
                    if (typeof data.enabled === "boolean")
                        root.enabled = data.enabled;
                    if (typeof data.petName === "string" && data.petName.trim().length > 0)
                        root.petName = data.petName.trim();
                    if (typeof data.model === "string" && root.availableModels.some(m => m.id === data.model))
                        root.model = data.model;
                    if (typeof data.screen === "string")
                        root.screen = data.screen;
                    if (typeof data.scale === "number")
                        root.scale = Math.max(0.75, Math.min(1.5, data.scale));
                    if (typeof data.marginRight === "number")
                        root.marginRight = Math.max(8, Math.round(data.marginRight));
                    if (typeof data.marginBottom === "number")
                        root.marginBottom = Math.max(8, Math.round(data.marginBottom));
                    if (typeof data.reactToAudio === "boolean")
                        root.reactToAudio = data.reactToAudio;
                    if (typeof data.reactToCpu === "boolean")
                        root.reactToCpu = data.reactToCpu;
                    if (typeof data.autonomousReactions === "boolean")
                        root.autonomousReactions = data.autonomousReactions;
                    if (typeof data.roamingEnabled === "boolean")
                        root.roamingEnabled = data.roamingEnabled;
                    if (typeof data.ttsEnabled === "boolean")
                        root.ttsEnabled = data.ttsEnabled;
                    if (typeof data.ttsVoice === "string" && data.ttsVoice.length > 0)
                        root.ttsVoice = data.ttsVoice;
                    if (typeof data.hideInFullscreen === "boolean")
                        root.hideInFullscreen = data.hideInFullscreen;
                    if (typeof data.hideInGameMode === "boolean")
                        root.hideInGameMode = data.hideInGameMode;
                    if (typeof data.aiProvider === "string" && root.availableProviders.some(p => p.id === data.aiProvider))
                        root.aiProvider = data.aiProvider;
                    if (typeof data.aiModel === "string" && data.aiModel.trim().length > 0)
                        root.aiModel = data.aiModel;
                    if (typeof data.aiEndpoint === "string")
                        root.aiEndpoint = data.aiEndpoint;
                    if (typeof data.aiApiKey === "string")
                        root.aiApiKey = data.aiApiKey;
                    if (typeof data.opencodeSessionId === "string")
                        root.opencodeSessionId = data.opencodeSessionId;
                    if (typeof data.opencodeAutoApprove === "boolean")
                        root.opencodeAutoApprove = data.opencodeAutoApprove;
                    if (typeof data.opencodeWorkdir === "string" && data.opencodeWorkdir.trim().length > 0)
                        root.opencodeWorkdir = data.opencodeWorkdir.trim();
                    if (Array.isArray(data.favoriteModels))
                        root.favoriteModels = data.favoriteModels.filter(x => typeof x === "string" && x.length > 0);
                    if (Array.isArray(data.recentModels))
                        root.recentModels = data.recentModels.filter(x => typeof x === "string" && x.length > 0);
                    if (typeof data.personaPreset === "string")
                        root.personaPreset = data.personaPreset;
                    if (typeof data.aiSystemPrompt === "string" && data.aiSystemPrompt.trim().length > 0)
                        root.aiSystemPrompt = data.aiSystemPrompt;
                }
            } catch (e) {
                console.warn("[CompanionStore] Failed to parse companion.json:", e);
            }
            root.loaded = true;
        }
        onLoadFailed: {
            root.loaded = true;
        }
    }

    FileView {
        id: chatFile

        path: root.chatPath
        printErrors: false
        onLoaded: {
            try {
                const raw = text();
                if (raw && raw.trim().length > 0) {
                    const data = JSON.parse(raw);
                    if (Array.isArray(data.messages)) {
                        root.chatHistory = data.messages.slice(-50);
                    }
                }
            } catch (e) {
                console.warn("[CompanionStore] Failed to parse companion_chat.json:", e);
            }
        }
    }
}
