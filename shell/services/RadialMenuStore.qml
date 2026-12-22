pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io
import qs.utils

// Persistent hierarchical tree store for the Kando-style Radial Menu.
// Saved at ~/.config/caelestia/radial_menu.json so users (and Nexus editor)
// can customize sectors, submenus, built-in actions, shell commands, and URLs.
Singleton {
    id: root

    readonly property string configPath: `${Paths.config}/radial_menu.json`

    property bool loaded: false
    property int ringRadius: 124
    property var items: defaultItems()

    function defaultItems(): var {
        return [
            {
                id: "capture",
                label: "Захват",
                icon: "screenshot_region",
                type: "submenu",
                items: [
                    { id: "screenshot", label: "Скриншот", icon: "screenshot_region", type: "action", action: "screenshot", sub: "Область экрана" },
                    { id: "qr", label: "Скан QR", icon: "qr_code_scanner", type: "action", action: "qr", sub: "QR-код с экрана" },
                    { id: "ocr", label: "OCR текст", icon: "document_scanner", type: "action", action: "ocr", sub: "Распознать текст" },
                    { id: "lens", label: "Поиск Lens", icon: "image_search", type: "action", action: "search", sub: "Поиск по области" },
                    { id: "record", label: "Запись видео", icon: "screen_record", type: "action", action: "record", sub: "Старт / Стоп" },
                    { id: "recordGif", label: "Запись GIF", icon: "gif_box", type: "action", action: "recordGif", sub: "Записать GIF" }
                ]
            },
            {
                id: "media",
                label: "Музыка",
                icon: "music_note",
                type: "submenu",
                items: [
                    { id: "playPause", label: "Плей / Пауза", icon: "play_arrow", type: "action", action: "mediaPlayPause" },
                    { id: "next", label: "След. трек", icon: "skip_next", type: "action", action: "mediaNext" },
                    { id: "prev", label: "Пред. трек", icon: "skip_previous", type: "action", action: "mediaPrev" },
                    { id: "audioCycle", label: "Сменить звук", icon: "headphones", type: "action", action: "audioCycle" },
                    { id: "audioMute", label: "Без звука", icon: "volume_off", type: "action", action: "audioMute" }
                ]
            },
            {
                id: "wallpapers",
                label: "Обои",
                icon: "wallpaper",
                type: "submenu",
                items: [
                    { id: "wallRandom", label: "Случайные", icon: "shuffle", type: "action", action: "wallRandom", sub: "Текущий монитор" },
                    { id: "wallNext", label: "Следующие", icon: "skip_next", type: "action", action: "wallNext", sub: "Плейлист skwd" },
                    { id: "wallPrev", label: "Предыдущие", icon: "skip_previous", type: "action", action: "wallPrev", sub: "Плейлист skwd" },
                    { id: "wallPicker", label: "Пикер skwd", icon: "photo_library", type: "action", action: "wallPicker", sub: "Галерея для экрана" },
                    { id: "wallPause", label: "Пауза / Старт", icon: "motion_photos_paused", type: "action", action: "wallPauseToggle", sub: "Живые обои" }
                ]
            },
            {
                id: "apps",
                label: "Приложения",
                icon: "apps",
                type: "submenu",
                items: [
                    { id: "browser", label: "Браузер", icon: "language", type: "command", command: "command -v zen-browser >/dev/null 2>&1 && zen-browser || xdg-open https://" },
                    { id: "files", label: "Файлы", icon: "folder", type: "command", command: "dolphin" },
                    { id: "term", label: "Терминал", icon: "terminal", type: "command", command: "konsole" },
                    { id: "nexus", label: "Настройки", icon: "settings", type: "action", action: "openNexus" }
                ]
            },
            { id: "gamemode", label: "Игровой", icon: "sports_esports", type: "action", action: "gamemode" },
            { id: "timer", label: "Таймер 10м", icon: "timer", type: "action", action: "timer10" },
            { id: "lock", label: "Блокировка", icon: "lock", type: "action", action: "lock" },
            {
                id: "power",
                label: "Питание",
                icon: "power_settings_new",
                type: "submenu",
                items: [
                    { id: "suspend", label: "Сон", icon: "bedtime", type: "command", command: "systemctl suspend" },
                    { id: "reboot", label: "Перезагрузка", icon: "restart_alt", type: "command", command: "systemctl reboot" },
                    { id: "shutdown", label: "Выключить", icon: "power_settings_new", type: "command", command: "systemctl poweroff" },
                    { id: "logout", label: "Выйти", icon: "logout", type: "command", command: "qdbus6 org.kde.Shutdown /Shutdown logout" }
                ]
            }
        ];
    }

    function setItems(nextItems: var): void {
        items = nextItems;
        save();
    }

    function setRingRadius(radius: int): void {
        ringRadius = Math.max(96, Math.min(180, radius));
        save();
    }

    function resetDefaults(): void {
        ringRadius = 124;
        items = defaultItems();
        save();
    }

    function save(): void {
        const payload = JSON.stringify({
            version: 1,
            ringRadius: root.ringRadius,
            items: root.items
        }, null, 2);
        configFile.setText(payload);
    }

    FileView {
        id: configFile

        path: root.configPath
        printErrors: false

        onLoaded: {
            try {
                const parsed = JSON.parse(text());
                if (parsed && Array.isArray(parsed.items) && parsed.items.length > 0)
                    root.items = parsed.items;
                if (parsed && typeof parsed.ringRadius === "number")
                    root.ringRadius = Math.max(96, Math.min(180, Math.round(parsed.ringRadius)));
            } catch (e) {
                console.warn("RadialMenuStore: failed to parse config, using defaults:", e);
            }
            root.loaded = true;
        }

        onLoadFailed: err => {
            root.loaded = true;
            if (err === FileViewError.FileNotFound)
                root.save();
        }
    }
}
