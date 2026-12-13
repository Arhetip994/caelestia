import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import Caelestia.Config
import Caelestia.Services
import qs.components
import qs.components.containers
import qs.components.controls
import qs.services
import qs.utils
import qs.modules.nexus.common

PageBase {
    id: root

    readonly property list<MenuItem> lyricsItems: [
        MenuItem { text: qsTr("Auto") },
        MenuItem { text: qsTr("Local") },
        MenuItem { text: "BetterLyrics" },
        MenuItem { text: "lrc.red" },
        MenuItem { text: "BiniLyrics" },
        MenuItem { text: "LyricsPlus" },
        MenuItem { text: "BetterLyrics Portato" },
        MenuItem { text: "Unison" },
        MenuItem { text: "LRCLIB" },
        MenuItem { text: "Musixmatch" },
        MenuItem { text: "KuGou" },
        MenuItem { text: "NetEase" },
        MenuItem { text: "QQ Music" },
        MenuItem { text: "Deezer" },
        MenuItem { text: "Яндекс" }
    ]

    readonly property var defaultProviders: [
        { id: "BetterLyrics", badge: "TTML", desc: "Apple Music (пословная синхронизация TTML)" },
        { id: "lrc.red", badge: "TTML / LRC", desc: "Apple Music (послоговая синхронизация по ISRC / названию)" },
        { id: "BiniLyrics", badge: "TTML / LRC", desc: "Apple Music по точному ISRC записи" },
        { id: "LyricsPlus", badge: "Слова", desc: "Зеркала сообщества (послоговая синхронизация)" },
        { id: "BetterLyrics Portato", badge: "QRC", desc: "QQ Music караоке через BetterLyrics (пословная)" },
        { id: "Unison", badge: "TTML / LRC", desc: "Пользовательская база синхронизированных текстов" },
        { id: "LRCLIB", badge: "LRC", desc: "Открытая база LRCLIB (построчная синхронизация)" },
        { id: "Musixmatch", badge: "Слова / LRC", desc: "Крупнейшая мировая база текстов (построчно/пословно)" },
        { id: "KuGou", badge: "LRC", desc: "KuGou Music (богатый азиатский и мировой каталог)" },
        { id: "NetEase", badge: "Слова / LRC", desc: "NetEase Cloud Music (LRC построчно и YRC по словам)" },
        { id: "QQ Music", badge: "LRC", desc: "Tencent QQ Music (LRC построчно)" },
        { id: "Deezer", badge: "LRC", desc: "Deezer Music (LRC построчно)" },
        { id: "Яндекс", badge: "LRC", desc: "Яндекс Музыка (встроенная база)" }
    ]

    property var providerOrder: defaultProviders.map(p => p.id)
    property var providerEnabled: defaultProviders.map(p => p.id)

    function providerMeta(id: string): var {
        for (let i = 0; i < defaultProviders.length; i++) {
            if (defaultProviders[i].id === id)
                return defaultProviders[i];
        }
        return { id: id, badge: "LRC", desc: "" };
    }

    function isProviderEnabled(id: string): bool {
        return providerEnabled.indexOf(id) !== -1;
    }

    function saveProvidersConfig(): void {
        providersFile.setText(JSON.stringify({
            order: root.providerOrder,
            enabled: root.providerEnabled
        }, null, 2));
        Lyrics.refresh();
    }

    function loadProvidersJson(raw: string): void {
        try {
            const obj = JSON.parse(raw);
            const allIds = defaultProviders.map(p => p.id);
            const nextOrder = [];
            if (Array.isArray(obj.order)) {
                for (let i = 0; i < obj.order.length; i++) {
                    const id = obj.order[i];
                    if (allIds.indexOf(id) !== -1 && nextOrder.indexOf(id) === -1)
                        nextOrder.push(id);
                }
            }
            for (let i = 0; i < allIds.length; i++) {
                if (nextOrder.indexOf(allIds[i]) === -1)
                    nextOrder.push(allIds[i]);
            }
            root.providerOrder = nextOrder;
            if (Array.isArray(obj.enabled)) {
                root.providerEnabled = obj.enabled.filter(id => allIds.indexOf(id) !== -1);
            } else {
                root.providerEnabled = allIds.slice();
            }
        } catch (e) {
            root.providerOrder = defaultProviders.map(p => p.id);
            root.providerEnabled = defaultProviders.map(p => p.id);
        }
    }

    function moveProvider(index: int, delta: int): void {
        const target = index + delta;
        if (target < 0 || target >= root.providerOrder.length)
            return;
        const copy = root.providerOrder.slice();
        const tmp = copy[index];
        copy[index] = copy[target];
        copy[target] = tmp;
        root.providerOrder = copy;
        saveProvidersConfig();
    }

    function toggleProvider(id: string, checked: bool): void {
        const copy = root.providerEnabled.slice();
        const idx = copy.indexOf(id);
        if (checked && idx === -1)
            copy.push(id);
        else if (!checked && idx !== -1)
            copy.splice(idx, 1);
        root.providerEnabled = copy;
        saveProvidersConfig();
    }

    function resetProvidersOrder(): void {
        root.providerOrder = defaultProviders.map(p => p.id);
        root.providerEnabled = defaultProviders.map(p => p.id);
        saveProvidersConfig();
    }

    Item {
        visible: false

        FileView {
            id: providersFile

            path: `${Quickshell.env("XDG_CONFIG_HOME") || Paths.home + "/.config"}/caelestia/lyrics_providers.json`
            printErrors: false
            onLoaded: root.loadProvidersJson(text())
        }
    }

    readonly property list<MenuItem> gpuItems: [
        MenuItem {
            text: qsTr("Auto")
        },
        MenuItem {
            text: "NVIDIA"
        },
        MenuItem {
            text: qsTr("Generic")
        },
        MenuItem {
            text: qsTr("None")
        }
    ]

    readonly property list<string> gpuValues: ["", "NVIDIA", "GENERIC", "None"]

    // Visualiser capture source (there must be one for each value of the VisualiserInput enum)
    readonly property list<MenuItem> visualiserInputItems: [
        MenuItem {
            text: qsTr("Output")
            value: VisualiserInput.Output
        },
        MenuItem {
            text: qsTr("Input")
            value: VisualiserInput.Input
        }
    ]

    function alarmSoundName(name: string): string {
        if (!name)
            return qsTr("Shell chime");

        const parts = String(name).split("/");
        const file = parts[parts.length - 1].replace(/\.[^/.]+$/, "").replace(/-/g, " ");
        return parts.length > 1 ? qsTr("%1 · %2").arg(file).arg(parts[0]) : file;
    }

    function gpuKeyToIndex(key: string): int {
        const u = (key ?? "").trim().toUpperCase();
        if (u === "")
            return 0;
        if (u === "NVIDIA")
            return 1;
        if (u === "GENERIC")
            return 2;
        return 3;
    }

    title: qsTr("System Services")

    ColumnLayout {
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.top: parent.top
        width: root.cappedWidth
        spacing: Tokens.spacing.extraSmall / 2

        Variants {
            id: playerVariants

            model: [...new Set(Players.list.map(p => Players.getIdentity(p)).filter(id => id))]

            MenuItem {
                required property string modelData

                text: modelData
                icon: modelData === GlobalConfig.services.defaultPlayer ? "check" : ""
                activeIcon: "music_note"
            }
        }

        SectionHeader {
            first: true
            text: qsTr("Media & lyrics")
        }

        SelectRow {
            first: true
            label: qsTr("Lyrics backend")
            subtext: qsTr("Source used to fetch synced lyrics")
            menuItems: root.lyricsItems
            active: root.lyricsItems[Lyrics.preferredBackend] ?? root.lyricsItems[0]
            onSelected: item => Lyrics.preferredBackend = root.lyricsItems.indexOf(item)
        }

        ToggleRow {
            text: qsTr("Romanize lyrics")
            subtext: qsTr("Use Latin letters for Hindi lyrics (approximate; requires ICU)")
            reset: ({ node: GlobalConfig.services, setting: "romanizeIndicLyrics" })
            checked: GlobalConfig.services.romanizeIndicLyrics
            enabled: Lyrics.romanizationAvailable
            onToggled: GlobalConfig.services.romanizeIndicLyrics = checked
        }

        FontPickerRow {
            id: lyricsFontPicker

            rootParent: root.flickable
            icon: "font_download"
            label: GlobalConfig.services.lyricsArabicFont ? qsTr("Urdu lyrics font: %1").arg(GlobalConfig.services.lyricsArabicFont) : qsTr("Urdu lyrics font: Automatic")
            header: qsTr("Choose an installed font")
            selectedFamily: GlobalConfig.services.lyricsArabicFont
            allowAutomatic: true
            onOpenChanged: if (open) selectedFamily = GlobalConfig.services.lyricsArabicFont
            onFontSelected: family => GlobalConfig.services.lyricsArabicFont = family
        }

        SelectRow {
            last: true
            label: qsTr("Default player")
            subtext: qsTr("Preferred media player when several are open")
            menuItems: playerVariants.instances
            active: menuItems.find(i => i.text === GlobalConfig.services.defaultPlayer) ?? null
            fallbackIcon: "music_note"
            fallbackText: GlobalConfig.services.defaultPlayer || qsTr("Auto")
            onSelected: item => GlobalConfig.services.defaultPlayer = item.text
        }

        SectionHeader {
            text: qsTr("Порядок провайдеров текстов (режим Авто)")
        }

        RowLayout {
            Layout.fillWidth: true
            spacing: Tokens.spacing.small

            StyledText {
                Layout.fillWidth: true
                text: qsTr("Поиск идёт сверху вниз по включённым базам.")
                color: Colours.palette.m3onSurfaceVariant
                font: Tokens.font.body.small
                wrapMode: Text.Wrap
            }

            TextButton {
                text: qsTr("Сбросить порядок")
                type: TextButton.Tonal
                onClicked: root.resetProvidersOrder()
            }

            TextButton {
                text: qsTr("Очистить кэш")
                type: TextButton.Tonal
                onClicked: {
                    Quickshell.execDetached([`${Paths.home}/.local/bin/caelestia-lyrics`, "--clear-cache"]);
                    Lyrics.refresh();
                }
            }
        }

        Column {
            Layout.fillWidth: true
            spacing: 4

            Repeater {
                model: root.providerOrder

                StyledRect {
                    id: provRow

                    required property string modelData
                    required property int index

                    readonly property var meta: root.providerMeta(modelData)
                    readonly property bool isFirst: index === 0
                    readonly property bool isLast: index === root.providerOrder.length - 1

                    width: parent.width
                    implicitHeight: Math.max(48, rowLayout.implicitHeight + Tokens.padding.small * 2)
                    height: implicitHeight
                    color: Colours.tPalette.m3surfaceContainer
                    topLeftRadius: isFirst ? Tokens.rounding.normal : Tokens.rounding.extraSmall
                    topRightRadius: isFirst ? Tokens.rounding.normal : Tokens.rounding.extraSmall
                    bottomLeftRadius: isLast ? Tokens.rounding.normal : Tokens.rounding.extraSmall
                    bottomRightRadius: isLast ? Tokens.rounding.normal : Tokens.rounding.extraSmall

                    RowLayout {
                        id: rowLayout

                        anchors.left: parent.left
                        anchors.right: parent.right
                        anchors.verticalCenter: parent.verticalCenter
                        anchors.margins: Tokens.padding.medium
                        spacing: Tokens.spacing.medium

                        StyledSwitch {
                            checked: root.isProviderEnabled(provRow.modelData)
                            onToggled: root.toggleProvider(provRow.modelData, checked)
                        }

                        ColumnLayout {
                            Layout.fillWidth: true
                            spacing: 2

                            RowLayout {
                                spacing: Tokens.spacing.small

                                StyledText {
                                    text: `${provRow.index + 1}. ${provRow.modelData}`
                                    font: Tokens.font.body.medium
                                }

                                StyledRect {
                                    implicitWidth: badgeText.implicitWidth + Tokens.padding.small * 2
                                    implicitHeight: badgeText.implicitHeight + 4
                                    radius: Tokens.rounding.extraSmall
                                    color: Colours.palette.m3surfaceContainerHighest

                                    StyledText {
                                        id: badgeText

                                        anchors.centerIn: parent
                                        text: provRow.meta.badge
                                        color: Colours.palette.m3onSurfaceVariant
                                        font: Tokens.font.label.small
                                    }
                                }
                            }

                            StyledText {
                                Layout.fillWidth: true
                                text: provRow.meta.desc
                                color: Colours.palette.m3onSurfaceVariant
                                font: Tokens.font.body.small
                                elide: Text.ElideRight
                            }
                        }

                        IconButton {
                            icon: "arrow_upward"
                            type: IconButton.Text
                            enabled: !provRow.isFirst
                            onClicked: root.moveProvider(provRow.index, -1)
                        }

                        IconButton {
                            icon: "arrow_downward"
                            type: IconButton.Text
                            enabled: !provRow.isLast
                            onClicked: root.moveProvider(provRow.index, 1)
                        }
                    }
                }
            }
        }

        SectionHeader {
            text: qsTr("Input increments")
        }

        StepperRow {
            first: true
            label: qsTr("Volume step")
            subtext: qsTr("Amount the volume changes per scroll (%)")
            reset: ({ node: GlobalConfig.services, setting: "audioIncrement" })
            value: Math.round(GlobalConfig.services.audioIncrement * 100)
            from: 1
            to: 50
            stepSize: 1
            onMoved: v => GlobalConfig.services.audioIncrement = v / 100
        }

        StepperRow {
            label: qsTr("Brightness step")
            subtext: qsTr("Amount the brightness changes per scroll (%)")
            reset: ({ node: GlobalConfig.services, setting: "brightnessIncrement" })
            value: Math.round(GlobalConfig.services.brightnessIncrement * 100)
            from: 1
            to: 50
            stepSize: 1
            onMoved: v => GlobalConfig.services.brightnessIncrement = v / 100
        }

        StepperRow {
            last: true
            label: qsTr("Max volume")
            subtext: qsTr("Upper limit for output volume (%)")
            reset: ({ node: GlobalConfig.services, setting: "maxVolume" })
            value: Math.round(GlobalConfig.services.maxVolume * 100)
            from: 50
            to: 200
            stepSize: 5
            onMoved: v => GlobalConfig.services.maxVolume = v / 100
        }

        SectionHeader {
            text: qsTr("Timers")
        }

        ToggleRow {
            first: true
            text: qsTr("Alarm until dismissed")
            subtext: qsTr("Repeat the chime until the finished timer is reset")
            reset: ({ node: GlobalConfig.services, setting: "timerAlarmUntilDismissed" })
            checked: GlobalConfig.services.timerAlarmUntilDismissed
            onToggled: GlobalConfig.services.timerAlarmUntilDismissed = checked
        }

        StepperRow {
            visible: !GlobalConfig.services.timerAlarmUntilDismissed
            label: qsTr("Alarm length")
            subtext: qsTr("Seconds the chime repeats at zero; 0 silences it")
            reset: ({ node: GlobalConfig.services, setting: "timerAlarmDuration" })
            value: GlobalConfig.services.timerAlarmDuration
            from: 0
            to: 60
            stepSize: 5
            onMoved: v => GlobalConfig.services.timerAlarmDuration = v
        }

        Variants {
            id: alarmSoundVariants

            model: Audio.systemSounds

            MenuItem {
                required property string modelData

                text: root.alarmSoundName(modelData)
                value: modelData
            }
        }

        SelectRow {
            last: true
            label: qsTr("Alarm sound")
            subtext: qsTr("Played while a finished timer waits to be dismissed")
            menuItems: alarmSoundVariants.instances
            active: menuItems.find(i => i.value === GlobalConfig.services.timerAlarmSound) ?? null
            fallbackText: root.alarmSoundName(GlobalConfig.services.timerAlarmSound)
            onSelected: item => {
                GlobalConfig.services.timerAlarmSound = item.value;
                if (!Audio.playSystemSound(item.value, GlobalConfig.audio.sounds.notificationVolume))
                    Audio.playNotification();
            }
        }

        SectionHeader {
            text: qsTr("Service tuning")
        }

        NavRow {
            first: true
            icon: "chat"
            label: qsTr("Discord Rich Presence")
            status: qsTr("Broadcast your status to Vesktop")
            onClicked: root.nState.openSubPage("arpc")
        }

        StepperRow {
            label: qsTr("Visualiser bars")
            subtext: qsTr("Number of bars in the audio visualisers")
            reset: ({ node: GlobalConfig.services, setting: "visualiserBars" })
            value: GlobalConfig.services.visualiserBars
            from: 10
            to: 120
            stepSize: 2
            onMoved: v => GlobalConfig.services.visualiserBars = v
        }

        SelectRow {
            label: qsTr("Visualiser input")
            subtext: qsTr("Audio the visualisers react to")
            menuItems: root.visualiserInputItems
            active: root.visualiserInputItems.find(i => i.value === GlobalConfig.services.visualiserInput)
            onSelected: item => GlobalConfig.services.visualiserInput = item.value
        }

        SelectRow {
            Layout.fillWidth: true
            label: qsTr("GPU")
            subtext: Gpu.name ? qsTr("Monitoring: %1").arg(Gpu.name) : qsTr("Override for GPU type")
            menuOnTop: true
            menuItems: root.gpuItems
            active: root.gpuItems[root.gpuKeyToIndex(GlobalConfig.services.gpuType)]
            onSelected: item => GlobalConfig.services.gpuType = root.gpuValues[root.gpuItems.indexOf(item)]
        }

        SectionHeader {
            text: qsTr("Calendar")
        }

        NavRow {
            first: true
            last: true
            icon: "calendar_month"
            label: qsTr("Calendars & agenda")
            status: CalendarEvents.configured ? qsTr("%1 calendar(s)").arg(CalendarEvents.sources.length) : qsTr("No calendar added")
            onClicked: root.nState.openSubPage("calendar")
        }

        SectionHeader {
            text: qsTr("System")
        }

        NavRow {
            first: true
            icon: "print"
            label: qsTr("Printers")
            status: Launch.kcmAvailable("kcm_printer_manager") ? qsTr("Add and manage printers") : qsTr("Install print-manager to enable printing")
            onClicked: Launch.kcm("kcm_printer_manager")
        }

        NavRow {
            icon: "keyboard_alt"
            label: qsTr("On-screen keyboard")
            status: Launch.kcmAvailable("kcm_virtualkeyboard") ? qsTr("Touch keyboard, activation and layout") : qsTr("Install plasma-desktop to configure it")
            onClicked: Launch.kcm("kcm_virtualkeyboard")
        }

        NavRow {
            last: true
            icon: "accessibility_new"
            label: qsTr("System accessibility")
            status: qsTr("Screen reader, sticky keys, bounce keys")
            onClicked: Launch.kcm("kcm_access")
        }
    }
}
