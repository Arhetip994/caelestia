pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Services.Mpris
import Caelestia.Config
import qs.services

// Local brain + multi-provider LLM API bridge (Gemini / OpenAI / OpenRouter / Ollama)
// shared by the Desktop Companion Pet and the Sidebar Companion tab.
Item {
    id: root

    visible: false

    property var regionSelector: null
    property string currentScreenName: ""
    property bool busy: false

    readonly property var effectiveRegionSelector: regionSelector ?? ShellState.shellRoot?.regionSelector ?? null

    signal replied(string text)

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
            return qsTr("Доброе утро! Готов к задачам.");
        if (hour < 18)
            return qsTr("На связи! Нажми кнопку или напиши мне.");
        return qsTr("Добрый вечер! Могу отсканировать QR, сменить обои или поболтать.");
    }

    function executeAction(actionId: string): string {
        if (actionId === "qr") {
            effectiveRegionSelector?.qr();
            return qsTr("Выделяй QR-код на экране!");
        }
        if (actionId === "screenshot") {
            effectiveRegionSelector?.screenshot();
            return qsTr("Открываю выделение для скриншота.");
        }
        if (actionId === "ocr") {
            effectiveRegionSelector?.ocr();
            return qsTr("Выделяй текст для распознавания.");
        }
        if (actionId === "wall") {
            const scr = root.currentScreenName || CompanionStore.screen;
            if (Wallpapers.hasSkwd && scr && scr !== "active")
                Quickshell.execDetached(["skwd-helm", "random", "-o", scr]);
            else
                Wallpapers.random();
            return qsTr("Поставил свежие обои!");
        }
        if (actionId === "play") {
            if (Players.active) {
                Players.active.togglePlaying();
                return qsTr("Переключил воспроизведение.");
            }
            return qsTr("Активный плеер не найден.");
        }
        if (actionId === "next") {
            if (Players.active) {
                Players.active.next();
                return qsTr("Включил следующий трек.");
            }
            return qsTr("Активный плеер не найден.");
        }
        if (actionId === "gamemode") {
            GameMode.enabled = !GameMode.enabled;
            return GameMode.enabled ? qsTr("Игровой режим включён!") : qsTr("Игровой режим выключен.");
        }
        if (actionId === "model") {
            const name = CompanionStore.cycleModel();
            return qsTr("Переключился на «%1»").arg(name);
        }
        if (actionId === "stats") {
            const cpu = Math.round((Cpu.percentage ?? 0) * 100);
            const mem = Math.round((Memory.percentage ?? 0) * 100);
            return qsTr("CPU: %1% · RAM: %2%").arg(cpu).arg(mem);
        }
        return "";
    }

    function emitReply(text: string): void {
        CompanionStore.pushMessage("assistant", text);
        replied(text);
    }

    function submitPrompt(rawInput: string): void {
        const text = (rawInput || "").trim();
        if (!text)
            return;
        CompanionStore.pushMessage("user", text);
        const low = text.toLowerCase();

        // Fast local slash/keyword commands (zero latency, work offline)
        if (low === "/qr" || low === "qr" || low.includes("скан qr") || low.includes("qr код") || low.includes("qr-код")) {
            emitReply(executeAction("qr"));
            return;
        }
        if (low === "/shot" || low === "скрин" || low === "скриншот") {
            emitReply(executeAction("screenshot"));
            return;
        }
        if (low === "/ocr" || low === "ocr") {
            emitReply(executeAction("ocr"));
            return;
        }
        if (low === "/wall" || low === "обои" || low.includes("смени обои")) {
            emitReply(executeAction("wall"));
            return;
        }
        if (low === "/play" || low === "пауза" || low === "плей") {
            emitReply(executeAction("play"));
            return;
        }
        if (low === "/next" || low === "следующий трек") {
            emitReply(executeAction("next"));
            return;
        }
        if (low === "/game" || low === "игровой режим") {
            emitReply(executeAction("gamemode"));
            return;
        }
        if (low === "/model" || low === "смени облик") {
            emitReply(executeAction("model"));
            return;
        }
        if (low === "/stats" || low === "статус" || low === "cpu") {
            emitReply(executeAction("stats"));
            return;
        }

        // If AI provider is ready (API key set or Ollama selected), call LLM
        if (CompanionStore.aiReady) {
            askLlm(text);
            return;
        }

        // Friendly offline fallback + clear pointer to Nexus AI Companion settings
        if (low.includes("привет") || low.includes("ку") || low.includes("хай")) {
            emitReply(qsTr("Привет! Я пока в локальном режиме — знаю /qr, /shot, /wall, /play, /stats, /model. Подключи API-ключ в Nexus → Компаньон и ИИ, и смогу общаться как живой ассистент!"));
            return;
        }
        emitReply(qsTr("Локальные команды: /qr · /shot · /wall · /play · /stats · /model. Чтобы я отвечал с ИИ и выполнял просьбы на обычном языке, добавь ключ в Nexus → Компаньон и ИИ."));
    }

    function askLlm(promptText: string): void {
        if (busy)
            return;
        busy = true;
        const provider = CompanionStore.aiProvider || "gemini";
        const model = CompanionStore.aiModel || "gemini-2.5-flash";
        const apiKey = (CompanionStore.aiApiKey || "").trim();
        const endpoint = (CompanionStore.aiEndpoint || "").trim();
        const customPersona = (CompanionStore.aiSystemPrompt || "").trim();

        // Include last 6 turns for natural multi-turn dialogue
        const recent = CompanionStore.chatHistory.slice(-7, -1).map(m => ({
            role: m.role === "user" ? "user" : "assistant",
            text: m.text
        }));

        const pyScript = `
import json, sys, urllib.request, urllib.error

provider, model, api_key, endpoint, persona, history_json, prompt = sys.argv[1:8]
actions_hint = (
    " Если пользователь просит выполнить действие на ПК, добавь в конце ответа один из тегов: "
    "[ACTION:qr] (скан QR), [ACTION:screenshot] (скриншот), [ACTION:ocr] (распознать текст), "
    "[ACTION:wall] (случайные обои), [ACTION:play] (плей/пауза музыки), [ACTION:next] (след. трек), "
    "[ACTION:gamemode] (игровой режим), [ACTION:stats] (статус CPU/RAM), [ACTION:model] (сменить облик)."
)
sys_prompt = (persona or "Ты дружелюбный компаньон на рабочем столе Linux.") + actions_hint
history = json.loads(history_json) if history_json else []

try:
    if provider == "gemini":
        url = endpoint or f"https://generativelanguage.googleapis.com/v1beta/models/{model}:generateContent?key={api_key}"
        contents = []
        for h in history:
            contents.append({
                "role": "user" if h["role"] == "user" else "model",
                "parts": [{"text": h["text"]}]
            })
        contents.append({"role": "user", "parts": [{"text": prompt}]})
        payload = {
            "system_instruction": {"parts": [{"text": sys_prompt}]},
            "contents": contents
        }
        req = urllib.request.Request(url, data=json.dumps(payload).encode("utf-8"), headers={"Content-Type": "application/json"})
        with urllib.request.urlopen(req, timeout=25) as resp:
            data = json.loads(resp.read().decode("utf-8"))
        out = data["candidates"][0]["content"]["parts"][0]["text"].strip()
    elif provider == "ollama":
        url = endpoint or "http://127.0.0.1:11434/api/chat"
        msgs = [{"role": "system", "content": sys_prompt}]
        for h in history:
            msgs.append({"role": h["role"], "content": h["text"]})
        msgs.append({"role": "user", "content": prompt})
        payload = {"model": model, "messages": msgs, "stream": False}
        req = urllib.request.Request(url, data=json.dumps(payload).encode("utf-8"), headers={"Content-Type": "application/json"})
        with urllib.request.urlopen(req, timeout=35) as resp:
            data = json.loads(resp.read().decode("utf-8"))
        out = data["message"]["content"].strip()
    else:
        default_url = "https://openrouter.ai/api/v1/chat/completions" if provider == "openrouter" else "https://api.openai.com/v1/chat/completions"
        url = endpoint or default_url
        msgs = [{"role": "system", "content": sys_prompt}]
        for h in history:
            msgs.append({"role": h["role"], "content": h["text"]})
        msgs.append({"role": "user", "content": prompt})
        headers = {"Content-Type": "application/json", "Authorization": f"Bearer {api_key}"}
        if provider == "openrouter":
            headers["HTTP-Referer"] = "https://github.com/Arhetip994/caelestia"
            headers["X-Title"] = "Caelestia Companion"
        payload = {"model": model, "messages": msgs}
        req = urllib.request.Request(url, data=json.dumps(payload).encode("utf-8"), headers=headers)
        with urllib.request.urlopen(req, timeout=25) as resp:
            data = json.loads(resp.read().decode("utf-8"))
        out = data["choices"][0]["message"]["content"].strip()
    print(out)
except urllib.error.HTTPError as e:
    err_body = e.read().decode("utf-8", errors="ignore")[:180]
    print(f"Ошибка API ({e.code}): {err_body}")
except Exception as e:
    print(f"Ошибка подключения: {e}")
`;
        llmProc.command = ["python3", "-c", pyScript, provider, model, apiKey, endpoint, customPersona, JSON.stringify(recent), promptText];
        llmProc.running = true;
    }

    Process {
        id: llmProc

        property string collected: ""

        stdout: SplitParser {
            splitMarker: ""
            onRead: chunk => {
                llmProc.collected += chunk;
            }
        }

        onRunningChanged: {
            if (!running) {
                root.busy = false;
                let answer = (llmProc.collected || "").trim();
                llmProc.collected = "";
                if (!answer)
                    answer = qsTr("Не получил ответ от ИИ.");
                const actionMatch = answer.match(/\[ACTION:([a-z]+)\]/i);
                if (actionMatch) {
                    answer = answer.replace(/\[ACTION:[a-z]+\]/gi, "").trim();
                    const actRes = root.executeAction(actionMatch[1].toLowerCase());
                    if (!answer && actRes)
                        answer = actRes;
                }
                root.emitReply(answer);
            }
        }
    }
}
