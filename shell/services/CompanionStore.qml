pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io
import qs.utils

// Persistent configuration, shared chat history & AI provider settings
// for the Desktop Companion Pet and Sidebar Companion tab.
// Saved at ~/.config/caelestia/companion.json.
Singleton {
    id: root

    readonly property string configPath: `${Paths.config}/companion.json`

    readonly property var availableModels: [
        { id: "gemini", label: "Звезда Gemini", icon: "auto_awesome", sub: "Сияющая 4-лучевая звезда с живыми глазами" },
        { id: "antigravity", label: "Antigravity", icon: "change_history", sub: "Фирменная градиентная арка Antigravity" },
        { id: "cat", label: "Кибер-котик", icon: "pets", sub: "Реагирует на CPU и качает под бас" },
        { id: "orb", label: "Плазма-сфера", icon: "blur_circular", sub: "Минималистичный AI-орб с живой волной" }
    ]

    readonly property var availableProviders: [
        { id: "gemini", label: "Google Gemini", defaultModel: "gemini-2.5-flash", defaultEndpoint: "", needsKey: true },
        { id: "openai", label: "OpenAI / Совместимый", defaultModel: "gpt-4o-mini", defaultEndpoint: "https://api.openai.com/v1/chat/completions", needsKey: true },
        { id: "openrouter", label: "OpenRouter", defaultModel: "google/gemini-2.5-flash", defaultEndpoint: "https://openrouter.ai/api/v1/chat/completions", needsKey: true },
        { id: "ollama", label: "Ollama (локально)", defaultModel: "llama3.2", defaultEndpoint: "http://127.0.0.1:11434/api/chat", needsKey: false }
    ]

    property bool loaded: false
    property bool enabled: true
    property string model: "antigravity" // "gemini" | "antigravity" | "cat" | "orb"
    property string screen: "DP-3"
    property real scale: 1.0
    property int marginRight: 28
    property int marginBottom: 68
    property bool reactToAudio: true
    property bool reactToCpu: true
    property bool hideInFullscreen: true
    property bool hideInGameMode: true

    // AI brain configuration
    property string aiProvider: "gemini" // "gemini" | "openai" | "openrouter" | "ollama"
    property string aiModel: "gemini-2.5-flash"
    property string aiEndpoint: ""
    property string aiApiKey: ""
    property string aiSystemPrompt: "Ты живой, дружелюбный и остроумный компаньон на рабочем столе Linux (Caelestia KDE). Отвечай человечно, кратко и по делу на русском."

    // Shared in-memory conversation between desktop pet bubble & sidebar tab
    property var chatHistory: []

    readonly property bool aiReady: aiProvider === "ollama" || (aiApiKey && aiApiKey.trim().length > 0)

    function modelLabel(id: string): string {
        const hit = availableModels.find(m => m.id === id);
        return hit ? hit.label : id;
    }

    function providerInfo(id: string): var {
        return availableProviders.find(p => p.id === id) ?? availableProviders[0];
    }

    function pushMessage(role: string, text: string): void {
        const trimmed = (text || "").trim();
        if (!trimmed)
            return;
        const now = new Date();
        const hh = String(now.getHours()).padStart(2, "0");
        const mm = String(now.getMinutes()).padStart(2, "0");
        const next = chatHistory.slice();
        next.push({ role: role, text: trimmed, time: hh + ":" + mm });
        if (next.length > 40)
            next.splice(0, next.length - 40);
        chatHistory = next;
    }

    function clearHistory(): void {
        chatHistory = [];
    }

    function setEnabled(v: bool): void {
        enabled = v;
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
            version: 2,
            enabled: root.enabled,
            model: root.model,
            screen: root.screen,
            scale: root.scale,
            marginRight: root.marginRight,
            marginBottom: root.marginBottom,
            reactToAudio: root.reactToAudio,
            reactToCpu: root.reactToCpu,
            hideInFullscreen: root.hideInFullscreen,
            hideInGameMode: root.hideInGameMode,
            aiProvider: root.aiProvider,
            aiModel: root.aiModel,
            aiEndpoint: root.aiEndpoint,
            aiApiKey: root.aiApiKey,
            aiSystemPrompt: root.aiSystemPrompt
        }, null, 2);
        configFile.setText(payload);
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
                    if (typeof data.hideInFullscreen === "boolean")
                        root.hideInFullscreen = data.hideInFullscreen;
                    if (typeof data.hideInGameMode === "boolean")
                        root.hideInGameMode = data.hideInGameMode;
                    if (typeof data.aiProvider === "string")
                        root.aiProvider = data.aiProvider;
                    if (typeof data.aiModel === "string")
                        root.aiModel = data.aiModel;
                    if (typeof data.aiEndpoint === "string")
                        root.aiEndpoint = data.aiEndpoint;
                    if (typeof data.aiApiKey === "string")
                        root.aiApiKey = data.aiApiKey;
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
}
