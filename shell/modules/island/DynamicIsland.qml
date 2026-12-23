pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import Quickshell.Services.Mpris
import Quickshell.Wayland
import Caelestia.Config
import Caelestia.Images
import Caelestia.Services
import qs.components
import qs.components.containers
import qs.components.controls
import qs.components.filedialog
import qs.services
import qs.utils
import qs.modules.nexus

Scope {
    id: root

    property var regionSelector: null
    property real secondaryDimLevel: 0.0

    IpcHandler {
        target: "island"

        function showQr(text: string): void {
            const winItem = islandLoader.item;
            if (!winItem) {
                if (text && text !== "__NOT_FOUND__")
                    Quickshell.execDetached(["notify-send", "QR-код распознан", text, "-a", "QR Scanner"]);
                else
                    Quickshell.execDetached(["notify-send", "QR-код не найден", "Попробуйте выделить область точнее", "-a", "QR Scanner"]);
                return;
            }
            winItem.presentQrResult(text);
        }
    }

    readonly property var cfg: GlobalConfig.island
    readonly property ShellScreen targetScreen: {
        const screens = Screens.screens;
        if (!screens || screens.length === 0)
            return null;
        if (cfg.screen && cfg.screen !== "active") {
            const match = screens.find(s => s.name === cfg.screen);
            if (match)
                return match;
        }
        return Screens.activeScreen ?? screens[0];
    }

    MonitorDimmer {
        primaryScreenName: root.targetScreen?.name ?? ""
        dimLevel: root.secondaryDimLevel
    }

    Loader {
        id: islandLoader

        active: root.cfg.enabled && root.targetScreen !== null
        sourceComponent: Component {
            StyledWindow {
                id: win

                readonly property real uiScale: Math.max(0.75, Math.min(1.5, root.cfg.scale))
                readonly property var player: Players.active
                readonly property bool hasMedia: Boolean(player && player.trackTitle)
                readonly property bool isPlaying: Boolean(hasMedia && player.playbackState === MprisPlaybackState.Playing)
                readonly property string artUrl: hasMedia ? Players.ensureLocalArt(Players.getArtUrl(player)) : ""
                readonly property var activeTimer: Timers.activeTimer
                readonly property bool hasTimer: activeTimer !== null
                readonly property bool isRecording: Recorder.running
                readonly property bool hasShelf: shelfItems.length > 0
                readonly property bool isDimmed: root.secondaryDimLevel > 0.01
                readonly property real downloadBps: NetworkUsage.downloadSpeed ?? 0
                readonly property real downloadShowThreshold: 5 * 1024 * 1024 // 5 MB/s
                readonly property real downloadHideThreshold: 2.5 * 1024 * 1024 // 2.5 MB/s
                property int downloadHighTicks: 0
                property bool downloadActive: false
                property var steamDownload: ({ active: false, name: "", percent: 0, downloaded: 0, total: 0 })
                readonly property bool hasSteamDownload: Boolean(steamDownload && steamDownload.active)
                readonly property bool showSideBubble: panelMode === "pill" && (hasTimer || isRecording || hasShelf || hasSteamDownload || downloadActive || isDimmed)

                readonly property color obsidianBg: Qt.rgba(0.025, 0.028, 0.036, 0.95)
                readonly property color accentColor: {
                    if (root.cfg.adaptiveColor && hasMedia && artUrl && coverAnalyser.dominantColour.a > 0.1) {
                        const c = coverAnalyser.dominantColour;
                        return Qt.hsla(c.hslHue, Math.max(0.48, Math.min(0.85, c.hslSaturation)), Math.max(0.60, Math.min(0.76, c.hslLightness)), 1.0);
                    }
                    return Colours.palette.m3primary;
                }
                readonly property color timerAccent: "#ff9f0a"

                ImageAnalyser {
                    id: coverAnalyser

                    source: (root.cfg.adaptiveColor && win.hasMedia && win.artUrl) ? win.artUrl : ""
                    rescaleSize: 48
                }

                property string panelMode: "pill" // "pill" | "player" | "menu" | "timer" | "mixer" | "shelf" | "weather" | "notif" | "qr"
                property bool hovered: false
                property bool dragHover: false
                property bool tempHidden: false
                property bool volumeOsdVisible: false
                property bool lyricsManualScroll: false
                property int quickTimerMinutes: 10
                property real livePos: 0
                property string lastTrackKey: ""
                property var shelfItems: []
                property string lastSeenNotifId: ""
                property var activeNotif: null
                property var activeQr: null

                function parseQrPayload(rawText: string): var {
                    const txt = (rawText || "").trim();
                    if (!txt || txt === "__NOT_FOUND__") {
                        return {
                            found: false,
                            kind: "empty",
                            badge: qsTr("QR Scanner"),
                            title: qsTr("QR-код не найден"),
                            subtitle: qsTr("Выделите область с QR-кодом чётче"),
                            raw: "",
                            copyValue: "",
                            openUrl: ""
                        };
                    }
                    if (/^https?:\/\/\S+/i.test(txt)) {
                        return {
                            found: true,
                            kind: "url",
                            badge: qsTr("QR · Ссылка"),
                            title: txt,
                            subtitle: qsTr("Скопировано в буфер обмена"),
                            raw: txt,
                            copyValue: txt,
                            openUrl: txt
                        };
                    }
                    if (txt.toUpperCase().startsWith("WIFI:")) {
                        const ssidMatch = txt.match(/(?:^|;)S:([^;]*)/i);
                        const passMatch = txt.match(/(?:^|;)P:([^;]*)/i);
                        const ssid = ssidMatch ? ssidMatch[1] : qsTr("Wi-Fi сеть");
                        const pass = passMatch ? passMatch[1] : "";
                        return {
                            found: true,
                            kind: "wifi",
                            badge: qsTr("QR · Wi-Fi"),
                            title: ssid,
                            subtitle: pass ? (qsTr("Пароль: ") + pass) : qsTr("Открытая сеть"),
                            raw: txt,
                            copyValue: pass || ssid,
                            openUrl: ""
                        };
                    }
                    return {
                        found: true,
                        kind: "text",
                        badge: qsTr("QR · Текст"),
                        title: txt,
                        subtitle: qsTr("Скопировано в буфер обмена"),
                        raw: txt,
                        copyValue: txt,
                        openUrl: ""
                    };
                }

                function presentQrResult(rawText: string): void {
                    win.tempHidden = false;
                    win.activeQr = win.parseQrPayload(rawText);
                    win.panelMode = "qr";
                    qrDismissTimer.restart();
                }

                Timer {
                    id: qrDismissTimer
                    interval: 9000
                    repeat: false
                    onTriggered: {
                        if (win.panelMode === "qr" && !win.hovered)
                            win.panelMode = "pill";
                    }
                }

                ServiceRef {
                    service: win.visible ? NetworkUsage : null
                }

                onDownloadBpsChanged: {
                    if (downloadBps >= downloadShowThreshold) {
                        downloadHoldTimer.stop();
                        downloadHighTicks++;
                        if (downloadHighTicks >= 2)
                            downloadActive = true;
                    } else if (downloadBps >= downloadHideThreshold && downloadActive) {
                        // Still actively downloading above hysteresis floor
                        downloadHoldTimer.stop();
                    } else {
                        downloadHighTicks = 0;
                        if (downloadActive && !downloadHoldTimer.running)
                            downloadHoldTimer.start();
                    }
                }

                Timer {
                    id: downloadHoldTimer
                    interval: 3000
                    repeat: false
                    onTriggered: {
                        if (win.downloadBps < win.downloadHideThreshold)
                            win.downloadActive = false;
                    }
                }

                // Local Steam download tracker (~2ms Python check; 4s while active, 15s while idle)
                Timer {
                    interval: (win.downloadActive || win.hasSteamDownload) ? 4000 : 15000
                    repeat: true
                    running: win.visible
                    triggeredOnStart: true
                    onTriggered: {
                        if (!steamPollProc.running) {
                            steamPollProc.collected = "";
                            steamPollProc.running = true;
                        }
                    }
                }

                Process {
                    id: steamPollProc

                    property string collected: ""

                    command: ["python3", Quickshell.shellPath("scripts/steam_downloads.py")]
                    stdout: SplitParser {
                        onRead: line => { steamPollProc.collected += line; }
                    }
                    onRunningChanged: {
                        if (!running) {
                            const raw = (steamPollProc.collected || "").trim();
                            steamPollProc.collected = "";
                            if (!raw)
                                return;
                            try {
                                const parsed = JSON.parse(raw);
                                win.steamDownload = parsed;
                                if (!parsed.active && win.panelMode === "steam")
                                    win.panelMode = "pill";
                            } catch (e) {}
                        }
                    }
                }

                function formatSteamEta(): string {
                    if (!win.hasSteamDownload || win.downloadBps < 100000)
                        return "";
                    const rem = Math.max(0, (win.steamDownload.total || 0) - (win.steamDownload.downloaded || 0));
                    const secs = Math.round(rem / win.downloadBps);
                    if (secs < 60)
                        return secs + " с";
                    const mins = Math.floor(secs / 60);
                    if (mins < 60)
                        return mins + " мин";
                    const hrs = Math.floor(mins / 60);
                    return hrs + " ч " + (mins % 60) + " мин";
                }

                Timer {
                    id: notifDismissTimer
                    interval: 4500
                    repeat: false
                    onTriggered: {
                        if (win.panelMode === "notif" && !win.hovered)
                            win.panelMode = "pill";
                    }
                }

                Connections {
                    target: Notifs
                    function onListChanged(): void {
                        const list = Notifs.list;
                        if (!list || list.length === 0)
                            return;
                        const newest = list[0];
                        if (!newest || !newest.id || newest.id === win.lastSeenNotifId)
                            return;
                        win.lastSeenNotifId = newest.id;
                        if (newest.closed || !newest.popup || Notifs.quiet || win.shouldHide)
                            return;
                        if (win.panelMode !== "pill" && win.panelMode !== "notif")
                            return;
                        win.activeNotif = {
                            appName: newest.appName || qsTr("Notification"),
                            summary: newest.summary || "",
                            body: newest.body || "",
                            icon: newest.materialIcon || "notifications",
                            image: newest.image || ""
                        };
                        win.panelMode = "notif";
                        notifDismissTimer.restart();
                    }
                }

                function addShelfUrls(urls: var): void {
                    if (!urls || urls.length === 0)
                        return;
                    const next = shelfItems.slice();
                    for (let i = 0; i < urls.length; i++) {
                        const raw = String(urls[i]);
                        if (!raw)
                            continue;
                        const localPath = raw.startsWith("file://") ? decodeURIComponent(raw.slice(7)) : raw;
                        const url = raw.startsWith("file://") ? raw : ("file://" + localPath);
                        if (next.some(it => it.path === localPath))
                            continue;
                        const parts = localPath.split("/");
                        const name = parts[parts.length - 1] || localPath;
                        const isImage = /\.(png|jpe?g|webp|gif|bmp|svg)$/i.test(name);
                        next.push({ path: localPath, url: url, name: name, isImage: isImage });
                    }
                    shelfItems = next;
                }

                function removeShelfItem(idx: int): void {
                    const next = shelfItems.slice();
                    if (idx >= 0 && idx < next.length) {
                        next.splice(idx, 1);
                        shelfItems = next;
                    }
                }

                FileDialog {
                    id: shelfFileDialog
                    title: qsTr("Add file to Dynamic Island Shelf")
                    onAccepted: path => {
                        win.addShelfUrls([path]);
                        win.panelMode = "shelf";
                    }
                }

                readonly property var drawerVis: win.screen
                    ? (Visibilities.screens.get(Kwin.monitorFor(win.screen)) ?? Visibilities.screens.get(win.screen.name))
                    : null
                readonly property bool drawerBlockingTop: Boolean(drawerVis && (drawerVis.dashboard || drawerVis.overview || drawerVis.session))

                readonly property bool shouldHide: tempHidden
                    || drawerBlockingTop
                    || (root.cfg.hideInFullscreen && Kwin.hasFullscreenOn(win.screen?.name ?? ""))
                    || (root.cfg.hideInGameMode && Boolean(GameMode.enabled))

                readonly property int activeLyricIndex: Lyrics.hasLyrics ? Lyrics.indexForTime(win.livePos) : -1
                readonly property string activeLyricText: {
                    if (!Lyrics.hasLyrics || activeLyricIndex < 0 || activeLyricIndex >= Lyrics.lyrics.length)
                        return "";
                    return Lyrics.lyrics[activeLyricIndex] || "";
                }

                readonly property string pillDisplayText: {
                    if (win.hasMedia) {
                        if (root.cfg.showLyricsInPill && win.activeLyricText)
                            return win.activeLyricText;
                        return win.player.trackTitle || "";
                    }
                    const timeStr = Time.format("hh:mm");
                    return Weather.hasWeather ? (timeStr + "  ·  " + Weather.temp) : timeStr;
                }

                // Drive Cava FFT only while island is visible and music is actively playing
                ServiceRef {
                    service: (win.visible && win.isPlaying && (win.panelMode === "pill" || win.panelMode === "player")) ? Audio.cava : null
                }

                function syncTrack(): void {
                    if (!hasMedia) {
                        if (lastTrackKey !== "") {
                            lastTrackKey = "";
                            Lyrics.clearTrack();
                        }
                        return;
                    }
                    const artist = player.trackArtist || "";
                    const title = player.trackTitle || "";
                    const album = player.trackAlbum || "";
                    const length = player.length || 0;
                    const key = artist + "\u0000" + title + "\u0000" + album;
                    if (key !== lastTrackKey) {
                        lastTrackKey = key;
                        Lyrics.setTrack(artist, title, album, length);
                        lyricsManualScroll = false;
                    }
                    livePos = player.position || 0;
                }

                onPlayerChanged: syncTrack()
                Component.onCompleted: {
                    syncTrack();
                    if (Notifs.list && Notifs.list.length > 0 && Notifs.list[0])
                        lastSeenNotifId = Notifs.list[0].id || "";
                }

                Connections {
                    target: win.player
                    ignoreUnknownSignals: true
                    function onTrackTitleChanged(): void { win.syncTrack(); }
                    function onTrackArtistChanged(): void { win.syncTrack(); }
                    function onPositionChanged(): void {
                        if (win.player)
                            win.livePos = win.player.position || 0;
                    }
                }

                Timer {
                    interval: 200
                    repeat: true
                    running: win.visible && win.isPlaying && (win.panelMode === "player" || (win.panelMode === "pill" && root.cfg.showLyricsInPill))
                    onTriggered: {
                        if (win.player)
                            win.livePos = win.player.position || (win.livePos + 0.2);
                    }
                }

                Timer {
                    id: tempHideTimer
                    interval: 5000
                    repeat: false
                    onTriggered: win.tempHidden = false
                }

                Timer {
                    id: volumeOsdTimer
                    interval: 1600
                    repeat: false
                    onTriggered: win.volumeOsdVisible = false
                }

                Timer {
                    id: manualScrollResetTimer
                    interval: 4500
                    repeat: false
                    onTriggered: win.lyricsManualScroll = false
                }

                Timer {
                    id: autoCollapseTimer
                    interval: Math.max(1000, root.cfg.autoCollapseSeconds * 1000)
                    repeat: false
                    onTriggered: {
                        if (root.cfg.autoCollapseSeconds > 0 && !win.hovered && !win.lyricsManualScroll)
                            win.panelMode = "pill";
                    }
                }

                function updateAutoCollapse(): void {
                    if (win.panelMode === "notif") {
                        if (win.hovered)
                            notifDismissTimer.stop();
                        else
                            notifDismissTimer.restart();
                        autoCollapseTimer.stop();
                        return;
                    }
                    if (win.panelMode === "qr") {
                        if (win.hovered)
                            qrDismissTimer.stop();
                        else
                            qrDismissTimer.restart();
                        autoCollapseTimer.stop();
                        return;
                    }
                    if (root.cfg.autoCollapseSeconds > 0 && win.panelMode !== "pill" && !win.hovered && !win.lyricsManualScroll)
                        autoCollapseTimer.restart();
                    else
                        autoCollapseTimer.stop();
                }

                onPanelModeChanged: updateAutoCollapse()
                onHoveredChanged: updateAutoCollapse()
                onLyricsManualScrollChanged: updateAutoCollapse()

                screen: root.targetScreen
                Config.screen: root.targetScreen.name
                Tokens.screen: root.targetScreen.name
                name: "dynamic-island"
                WlrLayershell.namespace: "caelestia-island"
                WlrLayershell.layer: WlrLayer.Overlay
                WlrLayershell.exclusionMode: ExclusionMode.Ignore
                WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
                anchors.top: true
                margins.top: Math.max(0, root.cfg.topMargin)
                visible: !win.shouldHide
                color: "transparent"
                surfaceFormat.opaque: false

                // Wide enough for dynamic pill expansion + side bubble without clipping
                implicitWidth: Math.round(740 * win.uiScale)
                implicitHeight: Math.round(400 * win.uiScale)

                mask: Region {
                    Region { item: islandPill }
                    Region { item: sideBubble.visible ? sideBubble : null }
                }

                // =============================================================
                // MAIN ISLAND PILL / EXPANDED CONTAINER
                // =============================================================
                Rectangle {
                    id: islandPill

                    readonly property real maxDynamicPillWidth: Math.round((win.showSideBubble ? 460 : 560) * win.uiScale)
                    readonly property real minDynamicPillWidth: Math.round((win.hasMedia ? 210 : 156) * win.uiScale)
                    readonly property real dynamicPillChrome: Math.round((win.hasMedia ? 96 : 36) * win.uiScale)

                    readonly property real targetWidth: {
                        if (win.panelMode === "player")
                            return Math.round(440 * win.uiScale);
                        if (win.panelMode === "notif")
                            return Math.round(396 * win.uiScale);
                        if (win.panelMode === "qr")
                            return Math.round(420 * win.uiScale);
                        if (win.panelMode === "steam")
                            return Math.round(410 * win.uiScale);
                        if (win.panelMode === "mixer")
                            return Math.round(360 * win.uiScale);
                        if (win.panelMode === "shelf")
                            return Math.round(430 * win.uiScale);
                        if (win.panelMode === "weather")
                            return Math.round(390 * win.uiScale);
                        if (win.panelMode === "menu")
                            return Math.round(300 * win.uiScale);
                        if (win.panelMode === "timer")
                            return Math.round(326 * win.uiScale);
                        if (win.volumeOsdVisible)
                            return Math.round(235 * win.uiScale);
                        const needed = pillLyricText.desiredWidth + dynamicPillChrome;
                        return Math.max(minDynamicPillWidth, Math.min(maxDynamicPillWidth, Math.round(needed)));
                    }

                    readonly property real targetHeight: {
                        if (win.panelMode === "player") {
                            if (!win.hasMedia)
                                return Math.round(168 * win.uiScale);
                            return Math.round((Lyrics.hasLyrics ? 344 : 204) * win.uiScale);
                        }
                        if (win.panelMode === "notif")
                            return Math.round(112 * win.uiScale);
                        if (win.panelMode === "qr")
                            return Math.round(138 * win.uiScale);
                        if (win.panelMode === "steam")
                            return Math.round(118 * win.uiScale);
                        if (win.panelMode === "mixer")
                            return Math.round(Math.min(370, (Audio.sinks.length > 1 ? 186 : 150) + Math.max(1, Audio.appStreams.length) * 50) * win.uiScale);
                        if (win.panelMode === "shelf")
                            return Math.round(168 * win.uiScale);
                        if (win.panelMode === "weather")
                            return Math.round(224 * win.uiScale);
                        if (win.panelMode === "menu")
                            return Math.round((Screens.screens.length > 1 ? 394 : 352) * win.uiScale);
                        if (win.panelMode === "timer")
                            return Math.round(174 * win.uiScale);
                        return Math.round(38 * win.uiScale);
                    }

                    anchors.top: parent.top
                    anchors.horizontalCenter: parent.horizontalCenter
                    anchors.horizontalCenterOffset: win.showSideBubble ? -Math.round((sideBubble.width + 8 * win.uiScale) / 2) : 0
                    width: targetWidth
                    height: targetHeight
                    radius: win.panelMode === "pill" ? height / 2 : Math.round(28 * win.uiScale)
                    color: win.obsidianBg
                    border.width: win.dragHover ? 2 : 1
                    border.color: win.dragHover
                        ? win.accentColor
                        : (win.hovered || win.panelMode !== "pill"
                            ? Qt.alpha(win.accentColor, 0.48)
                            : Qt.alpha(win.accentColor, 0.24))
                    clip: true

                    // Silky smooth non-jittery quintic easing for dynamic pill stretching & expansion
                    Behavior on width { NumberAnimation { duration: 360; easing.type: Easing.OutQuint } }
                    Behavior on height { NumberAnimation { duration: 360; easing.type: Easing.OutQuint } }
                    Behavior on radius { NumberAnimation { duration: 300; easing.type: Easing.OutCubic } }
                    Behavior on anchors.horizontalCenterOffset { NumberAnimation { duration: 320; easing.type: Easing.OutQuint } }
                    Behavior on border.color { ColorAnimation { duration: 200 } }

                    // Soft ambient top-left accent glow in expanded mode
                    Rectangle {
                        opacity: win.panelMode === "player" ? 1 : 0
                        width: parent.width * 0.65
                        height: parent.height * 0.55
                        x: -width * 0.22
                        y: -height * 0.30
                        radius: width / 2
                        color: Qt.alpha(win.accentColor, 0.08)

                        Behavior on opacity { NumberAnimation { duration: 300; easing.type: Easing.OutCubic } }
                    }

                    HoverHandler {
                        blocking: false
                        onHoveredChanged: win.hovered = hovered
                    }

                    // Drag & Drop files directly onto the island pill or Shelf!
                    DropArea {
                        anchors.fill: parent
                        z: 50
                        onEntered: drag => {
                            if (drag.hasUrls) {
                                drag.accept(Qt.CopyAction);
                                win.dragHover = true;
                            }
                        }
                        onExited: win.dragHover = false
                        onDropped: drop => {
                            win.dragHover = false;
                            if (drop.hasUrls) {
                                win.addShelfUrls(drop.urls);
                                win.panelMode = "shelf";
                            }
                        }
                    }

                    // Background gesture handler:
                    // - Collapsed pill: click/drag/swipe/right-click/middle-click/wheel volume
                    // - Expanded player (OUTSIDE lyrics box): right-click menu, swipe up to collapse, wheel volume
                    MouseArea {
                        id: pillGestureArea

                        property point pressPos: Qt.point(0, 0)
                        property bool dragged: false

                        anchors.fill: parent
                        z: win.panelMode === "pill" ? 10 : 0
                        acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
                        cursorShape: win.panelMode === "pill" ? Qt.PointingHandCursor : Qt.ArrowCursor

                        onPressed: mouse => {
                            pressPos = Qt.point(mouse.x, mouse.y);
                            dragged = false;
                        }

                        onPositionChanged: mouse => {
                            if (!pressed)
                                return;
                            const dx = mouse.x - pressPos.x;
                            const dy = mouse.y - pressPos.y;
                            if (Math.abs(dx) > 12 || Math.abs(dy) > 12)
                                dragged = true;
                        }

                        onReleased: mouse => {
                            const dx = mouse.x - pressPos.x;
                            const dy = mouse.y - pressPos.y;

                            if (mouse.button === Qt.MiddleButton) {
                                win.panelMode = "pill";
                                win.tempHidden = true;
                                tempHideTimer.restart();
                                return;
                            }

                            if (mouse.button === Qt.RightButton) {
                                win.panelMode = (win.panelMode === "menu") ? "pill" : "menu";
                                return;
                            }

                            if (dragged) {
                                if (Math.abs(dx) > Math.abs(dy) && Math.abs(dx) > 36 && win.hasMedia) {
                                    if (dx < 0)
                                        win.player.next();
                                    else
                                        win.player.previous();
                                    return;
                                }
                                if (dy > 24 && win.panelMode === "pill") {
                                    win.panelMode = "player";
                                    return;
                                }
                                if (dy < -24 && win.panelMode !== "pill") {
                                    win.panelMode = "pill";
                                    return;
                                }
                            }

                            if (win.panelMode === "pill")
                                win.panelMode = "player";
                        }

                        onWheel: wheel => {
                            if (win.panelMode === "pill" || win.panelMode === "player") {
                                if (wheel.angleDelta.y > 0)
                                    Audio.incrementVolume(0.05);
                                else if (wheel.angleDelta.y < 0)
                                    Audio.decrementVolume(0.05);
                                if (win.panelMode === "pill") {
                                    win.volumeOsdVisible = true;
                                    volumeOsdTimer.restart();
                                }
                            }
                        }
                    }

                    // =========================================================
                    // 1. COLLAPSED PILL CONTENT (dynamically stretches to text)
                    // =========================================================
                    Item {
                        anchors.fill: parent
                        opacity: win.panelMode === "pill" ? 1 : 0
                        visible: opacity > 0.01

                        Behavior on opacity { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }

                        // Inline Volume OSD
                        RowLayout {
                            anchors.fill: parent
                            anchors.leftMargin: Math.round(14 * win.uiScale)
                            anchors.rightMargin: Math.round(14 * win.uiScale)
                            spacing: Math.round(10 * win.uiScale)
                            visible: win.volumeOsdVisible

                            MaterialIcon {
                                text: Audio.muted || Audio.volume <= 0.001 ? "volume_off" : (Audio.volume < 0.5 ? "volume_down" : "volume_up")
                                color: win.accentColor
                                fontStyle: Tokens.font.icon.small
                                fontScale: win.uiScale
                            }

                            Rectangle {
                                Layout.fillWidth: true
                                Layout.preferredHeight: Math.round(5 * win.uiScale)
                                radius: height / 2
                                color: Qt.rgba(1, 1, 1, 0.16)

                                Rectangle {
                                    width: Math.max(0, Math.min(parent.width, parent.width * Audio.volume))
                                    height: parent.height
                                    radius: height / 2
                                    color: Audio.muted ? Qt.rgba(1, 1, 1, 0.4) : win.accentColor
                                    Behavior on width { NumberAnimation { duration: 100; easing.type: Easing.OutCubic } }
                                }
                            }

                            StyledText {
                                text: Math.round(Audio.volume * 100) + "%"
                                color: "#ffffff"
                                font.pixelSize: Math.round(12 * win.uiScale)
                                font.weight: Font.DemiBold
                            }
                        }

                        // Normal Pill: [Mini Cover]  Lyric / Title / Clock  [Dot-Matrix EQ]
                        RowLayout {
                            anchors.fill: parent
                            anchors.leftMargin: Math.round(8 * win.uiScale)
                            anchors.rightMargin: Math.round(12 * win.uiScale)
                            spacing: Math.round(10 * win.uiScale)
                            visible: !win.volumeOsdVisible

                            StyledClippingRect {
                                visible: win.hasMedia && !root.cfg.bassCat
                                Layout.preferredWidth: Math.round(24 * win.uiScale)
                                Layout.preferredHeight: Layout.preferredWidth
                                radius: Math.round(7 * win.uiScale)
                                color: Qt.rgba(1, 1, 1, 0.08)

                                Image {
                                    anchors.fill: parent
                                    source: win.artUrl
                                    fillMode: Image.PreserveAspectCrop
                                    sourceSize: Qt.size(48, 48)
                                    asynchronous: true
                                    visible: status === Image.Ready
                                }

                                MaterialIcon {
                                    anchors.centerIn: parent
                                    visible: !win.artUrl
                                    text: "music_note"
                                    color: win.accentColor
                                    fontStyle: Tokens.font.icon.small
                                    fontScale: 0.75 * win.uiScale
                                }
                            }

                            BassCatMascot {
                                visible: root.cfg.bassCat
                                playing: win.isPlaying
                                accentColor: win.accentColor
                                uiScale: win.uiScale
                            }

                            ScrollingLyric {
                                id: pillLyricText

                                Layout.fillWidth: true
                                Layout.preferredHeight: Math.round(22 * win.uiScale)
                                color: "#ffffff"
                                pixelSize: Math.round(12.5 * win.uiScale)
                                fontWeight: Font.DemiBold
                                active: win.visible && win.panelMode === "pill" && !win.volumeOsdVisible
                                text: win.pillDisplayText
                            }

                            DotMatrixEqualizer {
                                visible: win.hasMedia
                                columns: 5
                                rows: 4
                                dotSize: Math.max(2.5, 3.0 * win.uiScale)
                                dotGap: Math.max(1.8, 2.0 * win.uiScale)
                                accentColor: win.accentColor
                                active: win.isPlaying
                            }
                        }
                    }

                    // =========================================================
                    // 2. EXPANDED PLAYER CARD (with standalone scrollable lyrics box)
                    // =========================================================
                    ColumnLayout {
                        anchors.fill: parent
                        anchors.leftMargin: Math.round(18 * win.uiScale)
                        anchors.rightMargin: Math.round(18 * win.uiScale)
                        anchors.topMargin: Math.round(16 * win.uiScale)
                        anchors.bottomMargin: Math.round(14 * win.uiScale)
                        spacing: Math.round(12 * win.uiScale)
                        opacity: win.panelMode === "player" ? 1 : 0
                        visible: opacity > 0.01

                        Behavior on opacity { NumberAnimation { duration: 220; easing.type: Easing.OutCubic } }

                        // Header: Album Art + Title/Artist + 8x6 Dot-Matrix EQ + Collapse
                        RowLayout {
                            Layout.fillWidth: true
                            spacing: Math.round(12 * win.uiScale)

                            StyledClippingRect {
                                visible: win.hasMedia
                                Layout.preferredWidth: Math.round(52 * win.uiScale)
                                Layout.preferredHeight: Layout.preferredWidth
                                radius: Math.round(14 * win.uiScale)
                                color: Qt.rgba(1, 1, 1, 0.08)

                                Image {
                                    anchors.fill: parent
                                    source: win.artUrl
                                    fillMode: Image.PreserveAspectCrop
                                    sourceSize: Qt.size(128, 128)
                                    asynchronous: true
                                    visible: status === Image.Ready
                                }

                                MaterialIcon {
                                    anchors.centerIn: parent
                                    visible: !win.artUrl
                                    text: "music_note"
                                    color: win.accentColor
                                    fontStyle: Tokens.font.icon.large
                                    fontScale: win.uiScale
                                }
                            }

                            ColumnLayout {
                                Layout.fillWidth: true
                                spacing: 2

                                StyledText {
                                    Layout.fillWidth: true
                                    elide: Text.ElideRight
                                    text: win.hasMedia ? (win.player.trackTitle || "") : Time.format("hh:mm")
                                    color: "#ffffff"
                                    font.pixelSize: Math.round((win.hasMedia ? 15.5 : 24) * win.uiScale)
                                    font.weight: Font.Bold
                                }

                                StyledText {
                                    Layout.fillWidth: true
                                    elide: Text.ElideRight
                                    text: win.hasMedia
                                        ? (win.player.trackArtist || qsTr("Unknown artist"))
                                        : (Time.format("dddd, d MMM") + (Weather.hasWeather ? (" · " + Weather.temp) : ""))
                                    color: Qt.rgba(1, 1, 1, 0.60)
                                    font.pixelSize: Math.round(12.5 * win.uiScale)
                                }
                            }

                            DotMatrixEqualizer {
                                visible: win.hasMedia
                                Layout.alignment: Qt.AlignVCenter
                                columns: 8
                                rows: 6
                                dotSize: Math.max(2.5, 3.0 * win.uiScale)
                                dotGap: Math.max(1.8, 2.3 * win.uiScale)
                                accentColor: win.accentColor
                                active: win.isPlaying
                            }

                            Rectangle {
                                visible: !win.hasMedia
                                Layout.preferredWidth: Math.round(32 * win.uiScale)
                                Layout.preferredHeight: Layout.preferredWidth
                                radius: Layout.preferredWidth / 2
                                color: closeIdleMa.containsMouse ? Qt.rgba(1, 1, 1, 0.16) : Qt.rgba(1, 1, 1, 0.08)

                                MaterialIcon {
                                    anchors.centerIn: parent
                                    text: "keyboard_arrow_up"
                                    color: Qt.rgba(1, 1, 1, 0.8)
                                    fontStyle: Tokens.font.icon.small
                                    fontScale: win.uiScale
                                }

                                MouseArea {
                                    id: closeIdleMa
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: win.panelMode = "pill"
                                }
                            }
                        }

                        // =====================================================
                        // STANDALONE INTERACTIVE LYRICS BOX (wheel scrolls lyrics,
                        // NEVER changes volume; click any line to seek directly!)
                        // =====================================================
                        Rectangle {
                            id: lyricsBox

                            visible: win.hasMedia && Lyrics.hasLyrics
                            Layout.fillWidth: true
                            Layout.fillHeight: true
                            Layout.minimumHeight: Math.round(126 * win.uiScale)
                            radius: Math.round(18 * win.uiScale)
                            color: Qt.rgba(1, 1, 1, 0.045)
                            border.width: 1
                            border.color: win.lyricsManualScroll
                                ? Qt.alpha(win.accentColor, 0.32)
                                : Qt.rgba(1, 1, 1, 0.07)
                            clip: true

                            Behavior on border.color { ColorAnimation { duration: 200 } }

                            // Smooth wheel scrolling strictly for lyrics (absorbs wheel so volume NEVER changes here!)
                            WheelHandler {
                                acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
                                onWheel: event => {
                                    event.accepted = true;
                                    win.lyricsManualScroll = true;
                                    manualScrollResetTimer.restart();
                                    const maxY = Math.max(0, inlineLyricsList.contentHeight - inlineLyricsList.height);
                                    const delta = -event.angleDelta.y * 0.55;
                                    lyricsScrollAnim.stop();
                                    lyricsScrollAnim.to = Math.max(0, Math.min(maxY, inlineLyricsList.contentY + delta));
                                    lyricsScrollAnim.start();
                                }
                            }

                            NumberAnimation {
                                id: lyricsScrollAnim
                                target: inlineLyricsList
                                property: "contentY"
                                duration: 180
                                easing.type: Easing.OutCubic
                            }

                            ListView {
                                id: inlineLyricsList

                                anchors.fill: parent
                                anchors.leftMargin: Math.round(14 * win.uiScale)
                                anchors.rightMargin: Math.round(14 * win.uiScale)
                                anchors.topMargin: Math.round(10 * win.uiScale)
                                anchors.bottomMargin: Math.round(10 * win.uiScale)
                                clip: true
                                interactive: true
                                boundsBehavior: Flickable.StopAtBounds
                                model: Lyrics.lyrics
                                spacing: Math.round(8 * win.uiScale)
                                currentIndex: Math.max(0, win.activeLyricIndex)
                                highlightRangeMode: win.lyricsManualScroll ? ListView.NoHighlightRange : ListView.StrictlyEnforceRange
                                preferredHighlightBegin: height * 0.34
                                preferredHighlightEnd: height * 0.66
                                highlightMoveDuration: 460
                                highlightMoveVelocity: -1

                                onMovementStarted: {
                                    win.lyricsManualScroll = true;
                                    manualScrollResetTimer.restart();
                                }

                                delegate: Item {
                                    id: lyricRow

                                    required property string modelData
                                    required property int index

                                    readonly property bool isCurrent: index === win.activeLyricIndex || (win.activeLyricIndex < 0 && index === 0)

                                    width: inlineLyricsList.width
                                    height: lyricLabel.implicitHeight + Math.round(6 * win.uiScale)

                                    Rectangle {
                                        anchors.fill: parent
                                        anchors.leftMargin: -Math.round(6 * win.uiScale)
                                        anchors.rightMargin: -Math.round(6 * win.uiScale)
                                        radius: Math.round(8 * win.uiScale)
                                        color: lyricRowMa.containsMouse ? Qt.rgba(1, 1, 1, 0.08) : "transparent"
                                        Behavior on color { ColorAnimation { duration: 140 } }
                                    }

                                    StyledText {
                                        id: lyricLabel

                                        anchors.left: parent.left
                                        anchors.right: parent.right
                                        anchors.verticalCenter: parent.verticalCenter
                                        wrapMode: Text.WordWrap
                                        text: lyricRow.modelData
                                        color: lyricRow.isCurrent ? "#ffffff" : Qt.rgba(1, 1, 1, 0.36)
                                        font.pixelSize: Math.round((lyricRow.isCurrent ? 14 : 12.5) * win.uiScale)
                                        font.weight: lyricRow.isCurrent ? Font.Bold : Font.Medium
                                        opacity: lyricRow.isCurrent ? 1.0 : (lyricRowMa.containsMouse ? 0.78 : 0.72)

                                        Behavior on color { ColorAnimation { duration: 300; easing.type: Easing.OutCubic } }
                                        Behavior on opacity { NumberAnimation { duration: 240; easing.type: Easing.OutCubic } }
                                    }

                                    MouseArea {
                                        id: lyricRowMa

                                        anchors.fill: parent
                                        hoverEnabled: true
                                        cursorShape: win.player && win.player.canSeek ? Qt.PointingHandCursor : Qt.ArrowCursor
                                        onClicked: {
                                            if (win.player && win.player.canSeek) {
                                                const t = Lyrics.timeForIndex(lyricRow.index);
                                                if (t >= 0) {
                                                    win.lyricsManualScroll = false;
                                                    win.player.position = t + Lyrics.offset + 0.01;
                                                    win.livePos = win.player.position;
                                                }
                                            }
                                        }
                                    }
                                }
                            }
                        }

                        // Segmented waveform scrubber (elapsed ... -remaining)
                        SegmentedScrubber {
                            visible: win.hasMedia
                            Layout.fillWidth: true
                            position: win.livePos
                            duration: win.player ? (win.player.length || 0) : 0
                            canSeek: Boolean(win.player && win.player.canSeek)
                            uiScale: win.uiScale
                            accentColor: win.accentColor
                            onSeekRequested: seconds => {
                                if (win.player && win.player.canSeek) {
                                    win.player.position = seconds;
                                    win.livePos = seconds;
                                }
                            }
                        }

                        // Bottom controls row: clearer pill buttons with hover states
                        RowLayout {
                            visible: win.hasMedia
                            Layout.fillWidth: true

                            // Left: Menu + Collapse
                            RowLayout {
                                spacing: Math.round(6 * win.uiScale)

                                Rectangle {
                                    Layout.preferredWidth: Math.round(34 * win.uiScale)
                                    Layout.preferredHeight: Layout.preferredWidth
                                    radius: Layout.preferredWidth / 2
                                    color: menuBtnMa.containsMouse ? Qt.rgba(1, 1, 1, 0.16) : Qt.rgba(1, 1, 1, 0.08)
                                    Behavior on color { ColorAnimation { duration: 150 } }

                                    MaterialIcon {
                                        anchors.centerIn: parent
                                        text: "tune"
                                        color: Qt.rgba(1, 1, 1, 0.78)
                                        fontStyle: Tokens.font.icon.small
                                        fontScale: win.uiScale
                                    }

                                    MouseArea {
                                        id: menuBtnMa
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: win.panelMode = "menu"
                                    }
                                }

                                Rectangle {
                                    Layout.preferredWidth: Math.round(34 * win.uiScale)
                                    Layout.preferredHeight: Layout.preferredWidth
                                    radius: Layout.preferredWidth / 2
                                    color: collapseBtnMa.containsMouse ? Qt.rgba(1, 1, 1, 0.16) : Qt.rgba(1, 1, 1, 0.08)
                                    Behavior on color { ColorAnimation { duration: 150 } }

                                    MaterialIcon {
                                        anchors.centerIn: parent
                                        text: "keyboard_arrow_up"
                                        color: Qt.rgba(1, 1, 1, 0.78)
                                        fontStyle: Tokens.font.icon.small
                                        fontScale: win.uiScale
                                    }

                                    MouseArea {
                                        id: collapseBtnMa
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: win.panelMode = "pill"
                                    }
                                }
                            }

                            Item { Layout.fillWidth: true }

                            // Center transport controls with comfortable hit targets & hover feedback
                            RowLayout {
                                spacing: Math.round(12 * win.uiScale)

                                Rectangle {
                                    Layout.preferredWidth: Math.round(38 * win.uiScale)
                                    Layout.preferredHeight: Layout.preferredWidth
                                    radius: Layout.preferredWidth / 2
                                    color: prevBtnMa.containsMouse ? Qt.rgba(1, 1, 1, 0.15) : "transparent"
                                    Behavior on color { ColorAnimation { duration: 140 } }

                                    MaterialIcon {
                                        anchors.centerIn: parent
                                        text: "fast_rewind"
                                        color: "#ffffff"
                                        fill: 1
                                        fontStyle: Tokens.font.icon.medium
                                        fontScale: 1.1 * win.uiScale
                                    }

                                    MouseArea {
                                        id: prevBtnMa
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: win.player?.previous()
                                    }
                                }

                                Rectangle {
                                    Layout.preferredWidth: Math.round(54 * win.uiScale)
                                    Layout.preferredHeight: Math.round(38 * win.uiScale)
                                    radius: Layout.preferredHeight / 2
                                    color: playBtnMa.containsMouse ? Qt.lighter(win.accentColor, 1.1) : win.accentColor
                                    Behavior on color { ColorAnimation { duration: 140 } }

                                    MaterialIcon {
                                        anchors.centerIn: parent
                                        text: win.isPlaying ? "pause" : "play_arrow"
                                        color: Colours.palette.m3onPrimary
                                        fill: 1
                                        fontStyle: Tokens.font.icon.medium
                                        fontScale: 1.15 * win.uiScale
                                    }

                                    MouseArea {
                                        id: playBtnMa
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: win.player?.togglePlaying()
                                    }
                                }

                                Rectangle {
                                    Layout.preferredWidth: Math.round(38 * win.uiScale)
                                    Layout.preferredHeight: Layout.preferredWidth
                                    radius: Layout.preferredWidth / 2
                                    color: nextBtnMa.containsMouse ? Qt.rgba(1, 1, 1, 0.15) : "transparent"
                                    Behavior on color { ColorAnimation { duration: 140 } }

                                    MaterialIcon {
                                        anchors.centerIn: parent
                                        text: "fast_forward"
                                        color: "#ffffff"
                                        fill: 1
                                        fontStyle: Tokens.font.icon.medium
                                        fontScale: 1.1 * win.uiScale
                                    }

                                    MouseArea {
                                        id: nextBtnMa
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: win.player?.next()
                                    }
                                }
                            }

                            Item { Layout.fillWidth: true }

                            // Right: Volume pill (click mutes, wheel adjusts volume)
                            Rectangle {
                                implicitWidth: volBadgeRow.implicitWidth + Math.round(16 * win.uiScale)
                                implicitHeight: Math.round(32 * win.uiScale)
                                radius: implicitHeight / 2
                                color: volBadgeMa.containsMouse ? Qt.rgba(1, 1, 1, 0.14) : Qt.rgba(1, 1, 1, 0.06)
                                Behavior on color { ColorAnimation { duration: 140 } }

                                RowLayout {
                                    id: volBadgeRow

                                    anchors.centerIn: parent
                                    spacing: Math.round(5 * win.uiScale)

                                    MaterialIcon {
                                        text: Audio.muted ? "volume_off" : "headphones"
                                        color: Audio.muted ? Colours.palette.m3error : Qt.rgba(1, 1, 1, 0.78)
                                        fontStyle: Tokens.font.icon.small
                                        fontScale: 0.9 * win.uiScale
                                    }

                                    StyledText {
                                        text: Math.round(Audio.volume * 100) + "%"
                                        color: Qt.rgba(1, 1, 1, 0.85)
                                        font.pixelSize: Math.round(12 * win.uiScale)
                                        font.weight: Font.DemiBold
                                    }
                                }

                                MouseArea {
                                    id: volBadgeMa

                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: {
                                        if (Audio.sink?.audio)
                                            Audio.sink.audio.muted = !Audio.sink.audio.muted;
                                    }
                                    onWheel: wheel => {
                                        if (wheel.angleDelta.y > 0)
                                            Audio.incrementVolume(0.05);
                                        else if (wheel.angleDelta.y < 0)
                                            Audio.decrementVolume(0.05);
                                    }
                                }
                            }
                        }

                        // Quick Actions when NO media is playing
                        RowLayout {
                            visible: !win.hasMedia
                            Layout.fillWidth: true
                            Layout.topMargin: Math.round(6 * win.uiScale)
                            spacing: Math.round(10 * win.uiScale)

                            Rectangle {
                                Layout.fillWidth: true
                                Layout.preferredHeight: Math.round(42 * win.uiScale)
                                radius: Math.round(14 * win.uiScale)
                                color: Qt.rgba(1, 1, 1, 0.08)

                                RowLayout {
                                    anchors.centerIn: parent
                                    spacing: 6
                                    MaterialIcon { text: "timer"; color: win.timerAccent; fontStyle: Tokens.font.icon.small; fontScale: win.uiScale }
                                    StyledText { text: qsTr("Timer"); color: "#ffffff"; font.pixelSize: Math.round(12.5 * win.uiScale); font.weight: Font.Medium }
                                }

                                MouseArea {
                                    anchors.fill: parent
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: win.panelMode = "timer"
                                }
                            }

                            Rectangle {
                                Layout.fillWidth: true
                                Layout.preferredHeight: Math.round(42 * win.uiScale)
                                radius: Math.round(14 * win.uiScale)
                                color: win.isRecording ? Qt.alpha(Colours.palette.m3error, 0.25) : Qt.rgba(1, 1, 1, 0.08)

                                RowLayout {
                                    anchors.centerIn: parent
                                    spacing: 6
                                    MaterialIcon { text: win.isRecording ? "stop_circle" : "screen_record"; color: win.isRecording ? Colours.palette.m3error : win.accentColor; fontStyle: Tokens.font.icon.small; fontScale: win.uiScale }
                                    StyledText { text: win.isRecording ? qsTr("Stop REC") : qsTr("Record"); color: "#ffffff"; font.pixelSize: Math.round(12.5 * win.uiScale); font.weight: Font.Medium }
                                }

                                MouseArea {
                                    anchors.fill: parent
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: {
                                        if (win.isRecording)
                                            Recorder.stop();
                                        else
                                            Recorder.start();
                                    }
                                }
                            }

                            Rectangle {
                                Layout.preferredWidth: Math.round(42 * win.uiScale)
                                Layout.preferredHeight: Math.round(42 * win.uiScale)
                                radius: Math.round(14 * win.uiScale)
                                color: Qt.rgba(1, 1, 1, 0.08)

                                MaterialIcon { anchors.centerIn: parent; text: "tune"; color: Qt.rgba(1, 1, 1, 0.75); fontStyle: Tokens.font.icon.small; fontScale: win.uiScale }

                                MouseArea {
                                    anchors.fill: parent
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: win.panelMode = "menu"
                                }
                            }
                        }
                    }

                    // =========================================================
                    // 3. CLEAN VERTICAL MENU (docs/menu.png inspired)
                    // =========================================================
                    ColumnLayout {
                        anchors.fill: parent
                        anchors.margins: Math.round(18 * win.uiScale)
                        spacing: Math.round(4 * win.uiScale)
                        opacity: win.panelMode === "menu" ? 1 : 0
                        visible: opacity > 0.01

                        Behavior on opacity { NumberAnimation { duration: 200; easing.type: Easing.OutCubic } }

                        RowLayout {
                            Layout.fillWidth: true
                            Layout.bottomMargin: Math.round(4 * win.uiScale)

                            StyledText {
                                Layout.fillWidth: true
                                text: "DYNAMIC ISLAND"
                                color: Qt.rgba(1, 1, 1, 0.45)
                                font.pixelSize: Math.round(10.5 * win.uiScale)
                                font.weight: Font.Bold
                                font.letterSpacing: 1.2
                            }

                            MaterialIcon {
                                text: "close"
                                color: Qt.rgba(1, 1, 1, 0.55)
                                fontStyle: Tokens.font.icon.small
                                fontScale: 0.9 * win.uiScale

                                MouseArea {
                                    anchors.fill: parent
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: win.panelMode = "pill"
                                }
                            }
                        }

                        // Menu Row: Audio Mixer
                        Rectangle {
                            Layout.fillWidth: true
                            Layout.preferredHeight: Math.round(38 * win.uiScale)
                            radius: Math.round(11 * win.uiScale)
                            color: mixerRowMa.containsMouse ? Qt.rgba(1, 1, 1, 0.09) : "transparent"

                            RowLayout {
                                anchors.fill: parent
                                anchors.leftMargin: Math.round(8 * win.uiScale)
                                anchors.rightMargin: Math.round(8 * win.uiScale)
                                spacing: Math.round(10 * win.uiScale)

                                MaterialIcon { text: "tune"; color: Qt.rgba(1, 1, 1, 0.78); fontStyle: Tokens.font.icon.small; fontScale: win.uiScale }
                                StyledText { Layout.fillWidth: true; text: qsTr("Audio Mixer"); color: "#ffffff"; font.pixelSize: Math.round(13 * win.uiScale); font.weight: Font.Medium }
                                StyledText { text: Math.round(Audio.volume * 100) + "%"; color: Qt.rgba(1, 1, 1, 0.55); font.pixelSize: Math.round(11.5 * win.uiScale) }
                                MaterialIcon { text: "chevron_right"; color: Qt.rgba(1, 1, 1, 0.35); fontStyle: Tokens.font.icon.small; fontScale: 0.9 * win.uiScale }
                            }

                            MouseArea {
                                id: mixerRowMa
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: win.panelMode = "mixer"
                            }
                        }

                        // Menu Row: Shelf
                        Rectangle {
                            Layout.fillWidth: true
                            Layout.preferredHeight: Math.round(38 * win.uiScale)
                            radius: Math.round(11 * win.uiScale)
                            color: shelfRowMa.containsMouse ? Qt.rgba(1, 1, 1, 0.09) : "transparent"

                            RowLayout {
                                anchors.fill: parent
                                anchors.leftMargin: Math.round(8 * win.uiScale)
                                anchors.rightMargin: Math.round(8 * win.uiScale)
                                spacing: Math.round(10 * win.uiScale)

                                MaterialIcon { text: "inbox"; color: win.hasShelf ? win.accentColor : Qt.rgba(1, 1, 1, 0.78); fontStyle: Tokens.font.icon.small; fontScale: win.uiScale }
                                StyledText { Layout.fillWidth: true; text: qsTr("Shelf"); color: "#ffffff"; font.pixelSize: Math.round(13 * win.uiScale); font.weight: Font.Medium }
                                StyledText { visible: win.hasShelf; text: String(win.shelfItems.length); color: win.accentColor; font.pixelSize: Math.round(12 * win.uiScale); font.weight: Font.Bold }
                                MaterialIcon { text: "chevron_right"; color: Qt.rgba(1, 1, 1, 0.35); fontStyle: Tokens.font.icon.small; fontScale: 0.9 * win.uiScale }
                            }

                            MouseArea {
                                id: shelfRowMa
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: win.panelMode = "shelf"
                            }
                        }

                        // Menu Row: Timer
                        Rectangle {
                            Layout.fillWidth: true
                            Layout.preferredHeight: Math.round(38 * win.uiScale)
                            radius: Math.round(11 * win.uiScale)
                            color: timerRowMa.containsMouse ? Qt.rgba(1, 1, 1, 0.09) : "transparent"

                            RowLayout {
                                anchors.fill: parent
                                anchors.leftMargin: Math.round(8 * win.uiScale)
                                anchors.rightMargin: Math.round(8 * win.uiScale)
                                spacing: Math.round(10 * win.uiScale)

                                MaterialIcon { text: "timer"; color: win.hasTimer ? win.timerAccent : Qt.rgba(1, 1, 1, 0.78); fontStyle: Tokens.font.icon.small; fontScale: win.uiScale }
                                StyledText { Layout.fillWidth: true; text: qsTr("Timer"); color: "#ffffff"; font.pixelSize: Math.round(13 * win.uiScale); font.weight: Font.Medium }
                                StyledText { visible: win.hasTimer; text: win.hasTimer ? Timers.formatted(win.activeTimer) : ""; color: win.timerAccent; font.pixelSize: Math.round(12 * win.uiScale); font.weight: Font.Bold }
                                MaterialIcon { text: "chevron_right"; color: Qt.rgba(1, 1, 1, 0.35); fontStyle: Tokens.font.icon.small; fontScale: 0.9 * win.uiScale }
                            }

                            MouseArea {
                                id: timerRowMa
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: win.panelMode = "timer"
                            }
                        }

                        // Menu Row: Screen Recorder
                        Rectangle {
                            Layout.fillWidth: true
                            Layout.preferredHeight: Math.round(38 * win.uiScale)
                            radius: Math.round(11 * win.uiScale)
                            color: recRowMa.containsMouse ? Qt.rgba(1, 1, 1, 0.09) : "transparent"

                            RowLayout {
                                anchors.fill: parent
                                anchors.leftMargin: Math.round(8 * win.uiScale)
                                anchors.rightMargin: Math.round(8 * win.uiScale)
                                spacing: Math.round(10 * win.uiScale)

                                MaterialIcon { text: win.isRecording ? "stop_circle" : "radio_button_checked"; color: win.isRecording ? Colours.palette.m3error : Qt.rgba(1, 1, 1, 0.78); fontStyle: Tokens.font.icon.small; fontScale: win.uiScale }
                                StyledText { Layout.fillWidth: true; text: win.isRecording ? qsTr("Stop recording") : qsTr("Screen recording"); color: "#ffffff"; font.pixelSize: Math.round(13 * win.uiScale); font.weight: Font.Medium }
                                MaterialIcon { text: "chevron_right"; color: Qt.rgba(1, 1, 1, 0.35); fontStyle: Tokens.font.icon.small; fontScale: 0.9 * win.uiScale }
                            }

                            MouseArea {
                                id: recRowMa
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    if (win.isRecording)
                                        Recorder.stop();
                                    else
                                        Recorder.start();
                                    win.panelMode = "pill";
                                }
                            }
                        }

                        // Menu Row: Weather (opens 5-hour forecast)
                        Rectangle {
                            visible: Weather.hasWeather
                            Layout.fillWidth: true
                            Layout.preferredHeight: Math.round(38 * win.uiScale)
                            radius: Math.round(11 * win.uiScale)
                            color: weatherRowMa.containsMouse ? Qt.rgba(1, 1, 1, 0.09) : "transparent"

                            RowLayout {
                                anchors.fill: parent
                                anchors.leftMargin: Math.round(8 * win.uiScale)
                                anchors.rightMargin: Math.round(8 * win.uiScale)
                                spacing: Math.round(10 * win.uiScale)

                                MaterialIcon { text: Weather.icon || "cloud"; color: win.accentColor; fontStyle: Tokens.font.icon.small; fontScale: win.uiScale }
                                StyledText { Layout.fillWidth: true; elide: Text.ElideRight; text: qsTr("Weather"); color: "#ffffff"; font.pixelSize: Math.round(13 * win.uiScale); font.weight: Font.Medium }
                                StyledText { text: Weather.temp || ""; color: Qt.rgba(1, 1, 1, 0.75); font.pixelSize: Math.round(12.5 * win.uiScale); font.weight: Font.Bold }
                                MaterialIcon { text: "chevron_right"; color: Qt.rgba(1, 1, 1, 0.35); fontStyle: Tokens.font.icon.small; fontScale: 0.9 * win.uiScale }
                            }

                            MouseArea {
                                id: weatherRowMa
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: win.panelMode = "weather"
                            }
                        }

                        // Menu Row: Secondary Monitor Dimmer (click cycles 0 -> 45 -> 70 -> 0%, wheel dials 0-85%)
                        Rectangle {
                            visible: Screens.screens.length > 1
                            Layout.fillWidth: true
                            Layout.preferredHeight: Math.round(38 * win.uiScale)
                            radius: Math.round(11 * win.uiScale)
                            color: dimRowMa.containsMouse ? Qt.rgba(1, 1, 1, 0.09) : "transparent"

                            RowLayout {
                                anchors.fill: parent
                                anchors.leftMargin: Math.round(8 * win.uiScale)
                                anchors.rightMargin: Math.round(8 * win.uiScale)
                                spacing: Math.round(10 * win.uiScale)

                                MaterialIcon {
                                    text: win.isDimmed ? "dark_mode" : "brightness_6"
                                    color: win.isDimmed ? win.accentColor : Qt.rgba(1, 1, 1, 0.78)
                                    fontStyle: Tokens.font.icon.small
                                    fontScale: win.uiScale
                                }
                                StyledText {
                                    Layout.fillWidth: true
                                    text: qsTr("Dim 2nd monitor")
                                    color: "#ffffff"
                                    font.pixelSize: Math.round(13 * win.uiScale)
                                    font.weight: Font.Medium
                                }
                                StyledText {
                                    text: win.isDimmed ? (Math.round(root.secondaryDimLevel * 100) + "%") : qsTr("Off")
                                    color: win.isDimmed ? win.accentColor : Qt.rgba(1, 1, 1, 0.5)
                                    font.pixelSize: Math.round(12 * win.uiScale)
                                    font.weight: Font.Bold
                                }
                            }

                            MouseArea {
                                id: dimRowMa
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    if (root.secondaryDimLevel < 0.1)
                                        root.secondaryDimLevel = 0.45;
                                    else if (root.secondaryDimLevel < 0.65)
                                        root.secondaryDimLevel = 0.72;
                                    else
                                        root.secondaryDimLevel = 0.0;
                                }
                                onWheel: wheel => {
                                    const step = wheel.angleDelta.y > 0 ? 0.05 : -0.05;
                                    root.secondaryDimLevel = Math.max(0.0, Math.min(0.85, Math.round((root.secondaryDimLevel + step) * 100) / 100));
                                }
                            }
                        }

                        // Menu Row: Settings
                        Rectangle {
                            Layout.fillWidth: true
                            Layout.preferredHeight: Math.round(38 * win.uiScale)
                            radius: Math.round(11 * win.uiScale)
                            color: setRowMa.containsMouse ? Qt.rgba(1, 1, 1, 0.09) : "transparent"

                            RowLayout {
                                anchors.fill: parent
                                anchors.leftMargin: Math.round(8 * win.uiScale)
                                anchors.rightMargin: Math.round(8 * win.uiScale)
                                spacing: Math.round(10 * win.uiScale)

                                MaterialIcon { text: "settings"; color: Qt.rgba(1, 1, 1, 0.78); fontStyle: Tokens.font.icon.small; fontScale: win.uiScale }
                                StyledText { Layout.fillWidth: true; text: qsTr("Settings"); color: "#ffffff"; font.pixelSize: Math.round(13 * win.uiScale); font.weight: Font.Medium }
                                MaterialIcon { text: "chevron_right"; color: Qt.rgba(1, 1, 1, 0.35); fontStyle: Tokens.font.icon.small; fontScale: 0.9 * win.uiScale }
                            }

                            MouseArea {
                                id: setRowMa
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    win.panelMode = "pill";
                                    WindowFactory.create(null, { initialPageIdx: "desktop", initialSubPage: "forkSettings" });
                                }
                            }
                        }

                        // Menu Row: Hide for 5s
                        Rectangle {
                            Layout.fillWidth: true
                            Layout.preferredHeight: Math.round(38 * win.uiScale)
                            radius: Math.round(11 * win.uiScale)
                            color: hideRowMa.containsMouse ? Qt.alpha(Colours.palette.m3error, 0.14) : "transparent"

                            RowLayout {
                                anchors.fill: parent
                                anchors.leftMargin: Math.round(8 * win.uiScale)
                                anchors.rightMargin: Math.round(8 * win.uiScale)
                                spacing: Math.round(10 * win.uiScale)

                                MaterialIcon { text: "visibility_off"; color: Colours.palette.m3error; fontStyle: Tokens.font.icon.small; fontScale: win.uiScale }
                                StyledText { Layout.fillWidth: true; text: qsTr("Hide for 5 sec"); color: Colours.palette.m3error; font.pixelSize: Math.round(13 * win.uiScale); font.weight: Font.Medium }
                            }

                            MouseArea {
                                id: hideRowMa
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    win.panelMode = "pill";
                                    win.tempHidden = true;
                                    tempHideTimer.restart();
                                }
                            }
                        }
                    }

                    // =========================================================
                    // 4. TIMER SUB-PANEL (1-99 min wheel + active controls)
                    // =========================================================
                    ColumnLayout {
                        anchors.fill: parent
                        anchors.margins: Math.round(18 * win.uiScale)
                        spacing: Math.round(12 * win.uiScale)
                        opacity: win.panelMode === "timer" ? 1 : 0
                        visible: opacity > 0.01

                        Behavior on opacity { NumberAnimation { duration: 200; easing.type: Easing.OutCubic } }

                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 8

                            Rectangle {
                                Layout.preferredWidth: Math.round(28 * win.uiScale)
                                Layout.preferredHeight: Layout.preferredWidth
                                radius: Layout.preferredWidth / 2
                                color: Qt.rgba(1, 1, 1, 0.09)

                                MaterialIcon { anchors.centerIn: parent; text: "arrow_back"; color: "#ffffff"; fontStyle: Tokens.font.icon.small; fontScale: 0.9 * win.uiScale }
                                MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: win.panelMode = "menu" }
                            }

                            StyledText {
                                Layout.fillWidth: true
                                text: qsTr("Timer")
                                color: "#ffffff"
                                font.pixelSize: Math.round(14 * win.uiScale)
                                font.weight: Font.Bold
                            }

                            MaterialIcon {
                                text: "close"
                                color: Qt.rgba(1, 1, 1, 0.55)
                                fontStyle: Tokens.font.icon.small
                                fontScale: 0.9 * win.uiScale

                                MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: win.panelMode = "pill" }
                            }
                        }

                        RowLayout {
                            visible: win.hasTimer
                            Layout.fillWidth: true
                            spacing: Math.round(12 * win.uiScale)

                            StyledText {
                                Layout.fillWidth: true
                                text: win.hasTimer ? Timers.formatted(win.activeTimer) : ""
                                color: win.timerAccent
                                font.pixelSize: Math.round(30 * win.uiScale)
                                font.weight: Font.Bold
                            }

                            Rectangle {
                                Layout.preferredWidth: Math.round(42 * win.uiScale)
                                Layout.preferredHeight: Layout.preferredWidth
                                radius: Layout.preferredWidth / 2
                                color: Qt.alpha(win.timerAccent, 0.22)

                                MaterialIcon {
                                    anchors.centerIn: parent
                                    text: win.activeTimer?.paused ? "play_arrow" : "pause"
                                    color: win.timerAccent
                                    fill: 1
                                    fontStyle: Tokens.font.icon.medium
                                    fontScale: win.uiScale
                                }

                                MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: if (win.activeTimer) Timers.toggle(win.activeTimer.id) }
                            }

                            Rectangle {
                                Layout.preferredWidth: Math.round(42 * win.uiScale)
                                Layout.preferredHeight: Layout.preferredWidth
                                radius: Layout.preferredWidth / 2
                                color: Qt.alpha(Colours.palette.m3error, 0.22)

                                MaterialIcon {
                                    anchors.centerIn: parent
                                    text: "close"
                                    color: Colours.palette.m3error
                                    fontStyle: Tokens.font.icon.medium
                                    fontScale: win.uiScale
                                }

                                MouseArea {
                                    anchors.fill: parent
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: {
                                        if (win.activeTimer)
                                            Timers.cancel(win.activeTimer.id);
                                    }
                                }
                            }
                        }

                        Rectangle {
                            visible: !win.hasTimer
                            Layout.fillWidth: true
                            Layout.preferredHeight: Math.round(54 * win.uiScale)
                            radius: Math.round(16 * win.uiScale)
                            color: Qt.rgba(1, 1, 1, 0.07)

                            MouseArea {
                                anchors.fill: parent
                                acceptedButtons: Qt.NoButton
                                onWheel: wheel => {
                                    const step = wheel.angleDelta.y > 0 ? 1 : -1;
                                    win.quickTimerMinutes = Math.max(1, Math.min(99, win.quickTimerMinutes + step));
                                }
                            }

                            RowLayout {
                                anchors.fill: parent
                                anchors.leftMargin: Math.round(14 * win.uiScale)
                                anchors.rightMargin: Math.round(10 * win.uiScale)
                                spacing: 8

                                StyledText {
                                    Layout.fillWidth: true
                                    text: qsTr("%1 min").arg(win.quickTimerMinutes)
                                    color: "#ffffff"
                                    font.pixelSize: Math.round(18 * win.uiScale)
                                    font.weight: Font.Bold
                                }

                                Rectangle {
                                    Layout.preferredWidth: Math.round(30 * win.uiScale)
                                    Layout.preferredHeight: Layout.preferredWidth
                                    radius: Layout.preferredWidth / 2
                                    color: Qt.rgba(1, 1, 1, 0.12)
                                    StyledText { anchors.centerIn: parent; text: "−"; color: "#ffffff"; font.weight: Font.Bold }
                                    MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: win.quickTimerMinutes = Math.max(1, win.quickTimerMinutes - 1) }
                                }

                                Rectangle {
                                    Layout.preferredWidth: Math.round(30 * win.uiScale)
                                    Layout.preferredHeight: Layout.preferredWidth
                                    radius: Layout.preferredWidth / 2
                                    color: Qt.rgba(1, 1, 1, 0.12)
                                    StyledText { anchors.centerIn: parent; text: "+"; color: "#ffffff"; font.weight: Font.Bold }
                                    MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: win.quickTimerMinutes = Math.min(99, win.quickTimerMinutes + 1) }
                                }

                                Rectangle {
                                    Layout.preferredHeight: Math.round(32 * win.uiScale)
                                    implicitWidth: startLbl.implicitWidth + Math.round(22 * win.uiScale)
                                    radius: Layout.preferredHeight / 2
                                    color: win.timerAccent

                                    StyledText {
                                        id: startLbl
                                        anchors.centerIn: parent
                                        text: qsTr("Start")
                                        color: "#000000"
                                        font.pixelSize: Math.round(12 * win.uiScale)
                                        font.weight: Font.Bold
                                    }

                                    MouseArea {
                                        anchors.fill: parent
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: {
                                            Timers.start(win.quickTimerMinutes * 60, qsTr("Island timer"));
                                            win.panelMode = "pill";
                                        }
                                    }
                                }
                            }
                        }

                        StyledText {
                            visible: !win.hasTimer
                            Layout.fillWidth: true
                            horizontalAlignment: Text.AlignHCenter
                            text: qsTr("Scroll wheel to adjust 1–99 min")
                            color: Qt.rgba(1, 1, 1, 0.42)
                            font.pixelSize: Math.round(11 * win.uiScale)
                        }
                    }

                    // =========================================================
                    // 5. PER-APP AUDIO MIXER PANEL
                    // =========================================================
                    MixerPanel {
                        anchors.fill: parent
                        anchors.margins: Math.round(16 * win.uiScale)
                        opacity: win.panelMode === "mixer" ? 1 : 0
                        visible: opacity > 0.01
                        uiScale: win.uiScale
                        accentColor: win.accentColor
                        onBackRequested: win.panelMode = "menu"
                        onCloseRequested: win.panelMode = "pill"

                        Behavior on opacity { NumberAnimation { duration: 200; easing.type: Easing.OutCubic } }
                    }

                    // =========================================================
                    // 6. FILE DROP SHELF PANEL
                    // =========================================================
                    ShelfPanel {
                        anchors.fill: parent
                        anchors.margins: Math.round(16 * win.uiScale)
                        opacity: win.panelMode === "shelf" ? 1 : 0
                        visible: opacity > 0.01
                        uiScale: win.uiScale
                        accentColor: win.accentColor
                        items: win.shelfItems
                        onBackRequested: win.panelMode = "menu"
                        onCloseRequested: win.panelMode = "pill"
                        onRemoveItemRequested: idx => win.removeShelfItem(idx)
                        onClearRequested: win.shelfItems = []
                        onAddFilesRequested: shelfFileDialog.open()

                        Behavior on opacity { NumberAnimation { duration: 200; easing.type: Easing.OutCubic } }
                    }

                    // =========================================================
                    // 7. 5-HOUR WEATHER FORECAST PANEL
                    // =========================================================
                    WeatherPanel {
                        anchors.fill: parent
                        anchors.margins: Math.round(16 * win.uiScale)
                        opacity: win.panelMode === "weather" ? 1 : 0
                        visible: opacity > 0.01
                        uiScale: win.uiScale
                        accentColor: win.accentColor
                        onBackRequested: win.panelMode = "menu"
                        onCloseRequested: win.panelMode = "pill"

                        Behavior on opacity { NumberAnimation { duration: 200; easing.type: Easing.OutCubic } }
                    }

                    // =========================================================
                    // 8. LIVE ISLAND NOTIFICATION BANNER
                    // =========================================================
                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: Math.round(16 * win.uiScale)
                        anchors.rightMargin: Math.round(14 * win.uiScale)
                        anchors.topMargin: Math.round(12 * win.uiScale)
                        anchors.bottomMargin: Math.round(12 * win.uiScale)
                        spacing: Math.round(12 * win.uiScale)
                        opacity: win.panelMode === "notif" ? 1 : 0
                        visible: opacity > 0.01

                        Behavior on opacity { NumberAnimation { duration: 200; easing.type: Easing.OutCubic } }

                        StyledClippingRect {
                            Layout.preferredWidth: Math.round(44 * win.uiScale)
                            Layout.preferredHeight: Layout.preferredWidth
                            Layout.alignment: Qt.AlignVCenter
                            radius: Math.round(14 * win.uiScale)
                            color: Qt.alpha(win.accentColor, 0.20)

                            Image {
                                anchors.fill: parent
                                visible: Boolean(win.activeNotif && win.activeNotif.image)
                                source: (win.activeNotif && win.activeNotif.image) ? win.activeNotif.image : ""
                                fillMode: Image.PreserveAspectCrop
                                sourceSize: Qt.size(96, 96)
                                asynchronous: true
                            }

                            MaterialIcon {
                                anchors.centerIn: parent
                                visible: !(win.activeNotif && win.activeNotif.image)
                                text: (win.activeNotif && win.activeNotif.icon) ? win.activeNotif.icon : "notifications"
                                color: win.accentColor
                                fontStyle: Tokens.font.icon.medium
                                fontScale: win.uiScale
                            }
                        }

                        ColumnLayout {
                            Layout.fillWidth: true
                            Layout.alignment: Qt.AlignVCenter
                            spacing: 2

                            StyledText {
                                Layout.fillWidth: true
                                elide: Text.ElideRight
                                text: win.activeNotif ? win.activeNotif.appName.toUpperCase() : ""
                                color: win.accentColor
                                font.pixelSize: Math.round(10 * win.uiScale)
                                font.weight: Font.Bold
                                font.letterSpacing: 1.0
                            }

                            StyledText {
                                Layout.fillWidth: true
                                elide: Text.ElideRight
                                text: win.activeNotif ? win.activeNotif.summary : ""
                                color: "#ffffff"
                                font.pixelSize: Math.round(13.5 * win.uiScale)
                                font.weight: Font.Bold
                            }

                            StyledText {
                                Layout.fillWidth: true
                                visible: Boolean(win.activeNotif && win.activeNotif.body)
                                maximumLineCount: 2
                                wrapMode: Text.WordWrap
                                elide: Text.ElideRight
                                text: win.activeNotif ? win.activeNotif.body : ""
                                color: Qt.rgba(1, 1, 1, 0.72)
                                font.pixelSize: Math.round(11.5 * win.uiScale)
                            }
                        }

                        Rectangle {
                            Layout.preferredWidth: Math.round(28 * win.uiScale)
                            Layout.preferredHeight: Layout.preferredWidth
                            Layout.alignment: Qt.AlignTop
                            radius: Layout.preferredWidth / 2
                            color: notifCloseMa.containsMouse ? Qt.rgba(1, 1, 1, 0.16) : Qt.rgba(1, 1, 1, 0.08)

                            MaterialIcon {
                                anchors.centerIn: parent
                                text: "close"
                                color: Qt.rgba(1, 1, 1, 0.72)
                                fontStyle: Tokens.font.icon.small
                                fontScale: 0.85 * win.uiScale
                            }

                            MouseArea {
                                id: notifCloseMa
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    notifDismissTimer.stop();
                                    win.panelMode = "pill";
                                }
                            }
                        }
                    }

                    // ---------------------------------------------------------
                    // MODE 8: QR SCANNER RESULT CARD
                    // ---------------------------------------------------------
                    ColumnLayout {
                        anchors.fill: parent
                        anchors.leftMargin: Math.round(16 * win.uiScale)
                        anchors.rightMargin: Math.round(14 * win.uiScale)
                        anchors.topMargin: Math.round(12 * win.uiScale)
                        anchors.bottomMargin: Math.round(12 * win.uiScale)
                        spacing: Math.round(10 * win.uiScale)
                        opacity: win.panelMode === "qr" ? 1 : 0
                        visible: opacity > 0.01

                        Behavior on opacity { NumberAnimation { duration: 200; easing.type: Easing.OutCubic } }

                        RowLayout {
                            Layout.fillWidth: true
                            spacing: Math.round(12 * win.uiScale)

                            Rectangle {
                                Layout.preferredWidth: Math.round(42 * win.uiScale)
                                Layout.preferredHeight: Layout.preferredWidth
                                radius: Math.round(14 * win.uiScale)
                                color: (win.activeQr && win.activeQr.found)
                                    ? Qt.alpha(win.accentColor, 0.20)
                                    : Qt.rgba(1.0, 0.62, 0.04, 0.22)

                                MaterialIcon {
                                    anchors.centerIn: parent
                                    text: {
                                        if (!win.activeQr || !win.activeQr.found)
                                            return "qr_code_2";
                                        if (win.activeQr.kind === "url")
                                            return "link";
                                        if (win.activeQr.kind === "wifi")
                                            return "wifi";
                                        return "qr_code_scanner";
                                    }
                                    color: (win.activeQr && win.activeQr.found) ? win.accentColor : "#ff9f0a"
                                    fontStyle: Tokens.font.icon.medium
                                    fontScale: win.uiScale
                                }
                            }

                            ColumnLayout {
                                Layout.fillWidth: true
                                spacing: 2

                                StyledText {
                                    Layout.fillWidth: true
                                    elide: Text.ElideRight
                                    text: win.activeQr ? win.activeQr.badge.toUpperCase() : "QR"
                                    color: (win.activeQr && win.activeQr.found) ? win.accentColor : "#ff9f0a"
                                    font.pixelSize: Math.round(10 * win.uiScale)
                                    font.weight: Font.Bold
                                    font.letterSpacing: 1.0
                                }

                                StyledText {
                                    Layout.fillWidth: true
                                    elide: Text.ElideRight
                                    text: win.activeQr ? win.activeQr.title : ""
                                    color: "#ffffff"
                                    font.pixelSize: Math.round(13.5 * win.uiScale)
                                    font.weight: Font.Bold
                                }

                                StyledText {
                                    Layout.fillWidth: true
                                    elide: Text.ElideRight
                                    text: win.activeQr ? win.activeQr.subtitle : ""
                                    color: Qt.rgba(1, 1, 1, 0.66)
                                    font.pixelSize: Math.round(11 * win.uiScale)
                                }
                            }

                            Rectangle {
                                Layout.preferredWidth: Math.round(28 * win.uiScale)
                                Layout.preferredHeight: Layout.preferredWidth
                                Layout.alignment: Qt.AlignTop
                                radius: Layout.preferredWidth / 2
                                color: qrCloseMa.containsMouse ? Qt.rgba(1, 1, 1, 0.16) : Qt.rgba(1, 1, 1, 0.08)

                                MaterialIcon {
                                    anchors.centerIn: parent
                                    text: "close"
                                    color: Qt.rgba(1, 1, 1, 0.72)
                                    fontStyle: Tokens.font.icon.small
                                    fontScale: 0.85 * win.uiScale
                                }

                                MouseArea {
                                    id: qrCloseMa
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: {
                                        qrDismissTimer.stop();
                                        win.panelMode = "pill";
                                    }
                                }
                            }
                        }

                        RowLayout {
                            Layout.fillWidth: true
                            spacing: Math.round(8 * win.uiScale)

                            // Open URL button (only when QR contains a link)
                            Rectangle {
                                visible: Boolean(win.activeQr && win.activeQr.openUrl)
                                Layout.fillWidth: true
                                Layout.preferredHeight: Math.round(32 * win.uiScale)
                                radius: Math.round(12 * win.uiScale)
                                color: qrOpenMa.containsMouse ? Qt.lighter(win.accentColor, 1.1) : win.accentColor

                                RowLayout {
                                    anchors.centerIn: parent
                                    spacing: 6

                                    MaterialIcon {
                                        text: "open_in_new"
                                        color: "#0b0d12"
                                        fontStyle: Tokens.font.icon.small
                                        fontScale: 0.85 * win.uiScale
                                    }

                                    StyledText {
                                        text: qsTr("Открыть")
                                        color: "#0b0d12"
                                        font.pixelSize: Math.round(12 * win.uiScale)
                                        font.weight: Font.Bold
                                    }
                                }

                                MouseArea {
                                    id: qrOpenMa
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: {
                                        if (win.activeQr?.openUrl)
                                            Quickshell.execDetached(["xdg-open", win.activeQr.openUrl]);
                                        qrDismissTimer.stop();
                                        win.panelMode = "pill";
                                    }
                                }
                            }

                            // Copy button (when found)
                            Rectangle {
                                visible: Boolean(win.activeQr && win.activeQr.found && win.activeQr.copyValue)
                                Layout.fillWidth: true
                                Layout.preferredHeight: Math.round(32 * win.uiScale)
                                radius: Math.round(12 * win.uiScale)
                                color: qrCopyMa.containsMouse ? Qt.rgba(1, 1, 1, 0.18) : Qt.rgba(1, 1, 1, 0.10)

                                RowLayout {
                                    anchors.centerIn: parent
                                    spacing: 6

                                    MaterialIcon {
                                        text: "content_copy"
                                        color: "#ffffff"
                                        fontStyle: Tokens.font.icon.small
                                        fontScale: 0.85 * win.uiScale
                                    }

                                    StyledText {
                                        text: (win.activeQr && win.activeQr.kind === "wifi") ? qsTr("Копировать пароль") : qsTr("Копировать")
                                        color: "#ffffff"
                                        font.pixelSize: Math.round(12 * win.uiScale)
                                        font.weight: Font.DemiBold
                                    }
                                }

                                MouseArea {
                                    id: qrCopyMa
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: {
                                        if (win.activeQr?.copyValue)
                                            Quickshell.execDetached(["wl-copy", win.activeQr.copyValue]);
                                        qrDismissTimer.stop();
                                        win.panelMode = "pill";
                                    }
                                }
                            }

                            // Retry scan button
                            Rectangle {
                                Layout.fillWidth: !(win.activeQr && win.activeQr.found)
                                Layout.preferredWidth: Math.round(92 * win.uiScale)
                                Layout.preferredHeight: Math.round(32 * win.uiScale)
                                radius: Math.round(12 * win.uiScale)
                                color: qrRetryMa.containsMouse ? Qt.rgba(1, 1, 1, 0.18) : Qt.rgba(1, 1, 1, 0.10)

                                RowLayout {
                                    anchors.centerIn: parent
                                    spacing: 5

                                    MaterialIcon {
                                        text: "qr_code_scanner"
                                        color: "#ffffff"
                                        fontStyle: Tokens.font.icon.small
                                        fontScale: 0.85 * win.uiScale
                                    }

                                    StyledText {
                                        text: qsTr("Ещё раз")
                                        color: "#ffffff"
                                        font.pixelSize: Math.round(12 * win.uiScale)
                                        font.weight: Font.DemiBold
                                    }
                                }

                                MouseArea {
                                    id: qrRetryMa
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: {
                                        qrDismissTimer.stop();
                                        win.panelMode = "pill";
                                        root.regionSelector?.qr();
                                    }
                                }
                            }
                        }
                    }

                    // ---------------------------------------------------------
                    // MODE 9: STEAM DOWNLOAD PROGRESS CARD
                    // ---------------------------------------------------------
                    ColumnLayout {
                        anchors.fill: parent
                        anchors.leftMargin: Math.round(16 * win.uiScale)
                        anchors.rightMargin: Math.round(14 * win.uiScale)
                        anchors.topMargin: Math.round(12 * win.uiScale)
                        anchors.bottomMargin: Math.round(12 * win.uiScale)
                        spacing: Math.round(8 * win.uiScale)
                        opacity: win.panelMode === "steam" ? 1 : 0
                        visible: opacity > 0.01

                        Behavior on opacity { NumberAnimation { duration: 200; easing.type: Easing.OutCubic } }

                        RowLayout {
                            Layout.fillWidth: true
                            spacing: Math.round(10 * win.uiScale)

                            Rectangle {
                                Layout.preferredWidth: Math.round(38 * win.uiScale)
                                Layout.preferredHeight: Layout.preferredWidth
                                radius: Math.round(12 * win.uiScale)
                                color: Qt.alpha(win.accentColor, 0.20)

                                MaterialIcon {
                                    anchors.centerIn: parent
                                    text: "sports_esports"
                                    color: win.accentColor
                                    fontStyle: Tokens.font.icon.medium
                                    fontScale: 0.95 * win.uiScale
                                }
                            }

                            ColumnLayout {
                                Layout.fillWidth: true
                                spacing: 2

                                StyledText {
                                    Layout.fillWidth: true
                                    elide: Text.ElideRight
                                    text: qsTr("STEAM · ЗАГРУЗКА")
                                    color: win.accentColor
                                    font.pixelSize: Math.round(10 * win.uiScale)
                                    font.weight: Font.Bold
                                    font.letterSpacing: 0.9
                                }

                                StyledText {
                                    Layout.fillWidth: true
                                    elide: Text.ElideRight
                                    text: win.steamDownload.name || "Steam"
                                    color: "#ffffff"
                                    font.pixelSize: Math.round(13.5 * win.uiScale)
                                    font.weight: Font.Bold
                                }
                            }

                            StyledText {
                                text: (win.steamDownload.percent ?? 0).toFixed(1) + "%"
                                color: win.accentColor
                                font.pixelSize: Math.round(16 * win.uiScale)
                                font.weight: Font.Bold
                            }
                        }

                        // Progress bar
                        Rectangle {
                            Layout.fillWidth: true
                            Layout.preferredHeight: Math.round(7 * win.uiScale)
                            radius: height / 2
                            color: Qt.rgba(1, 1, 1, 0.12)

                            Rectangle {
                                width: parent.width * Math.max(0, Math.min(1, (win.steamDownload.percent ?? 0) / 100.0))
                                height: parent.height
                                radius: height / 2
                                color: win.accentColor
                                Behavior on width { NumberAnimation { duration: 400; easing.type: Easing.OutCubic } }
                            }
                        }

                        RowLayout {
                            Layout.fillWidth: true

                            StyledText {
                                Layout.fillWidth: true
                                text: Units.formatBytes(win.steamDownload.downloaded || 0, false) + " / " + Units.formatBytes(win.steamDownload.total || 0, false)
                                color: Qt.rgba(1, 1, 1, 0.70)
                                font.pixelSize: Math.round(11 * win.uiScale)
                            }

                            StyledText {
                                text: {
                                    const spd = win.downloadBps > 50000 ? Units.formatBytes(win.downloadBps, true) : "";
                                    const eta = win.formatSteamEta();
                                    if (spd && eta)
                                        return spd + "  ·  ~" + eta;
                                    return spd || eta;
                                }
                                color: Qt.rgba(1, 1, 1, 0.85)
                                font.pixelSize: Math.round(11 * win.uiScale)
                                font.weight: Font.DemiBold
                            }
                        }
                    }
                }

                // =============================================================
                // SEPARATE FLOATING SIDE BUBBLE (Timer / REC)
                // =============================================================
                Rectangle {
                    id: sideBubble

                    visible: win.showSideBubble
                    anchors.verticalCenter: islandPill.verticalCenter
                    anchors.left: islandPill.right
                    anchors.leftMargin: Math.round(8 * win.uiScale)
                    height: Math.round(38 * win.uiScale)
                    width: sideBubbleRow.implicitWidth + Math.round(22 * win.uiScale)
                    radius: height / 2
                    color: win.obsidianBg
                    border.width: 1
                    border.color: win.isRecording
                        ? Qt.alpha(Colours.palette.m3error, 0.45)
                        : Qt.alpha(win.timerAccent, 0.45)

                    RowLayout {
                        id: sideBubbleRow

                        anchors.centerIn: parent
                        spacing: Math.round(8 * win.uiScale)

                        RowLayout {
                            visible: win.hasTimer
                            spacing: Math.round(6 * win.uiScale)

                            Rectangle {
                                Layout.preferredWidth: Math.round(14 * win.uiScale)
                                Layout.preferredHeight: Layout.preferredWidth
                                radius: Layout.preferredWidth / 2
                                color: "transparent"
                                border.width: Math.max(2, Math.round(2.5 * win.uiScale))
                                border.color: win.timerAccent
                            }

                            StyledText {
                                text: win.hasTimer ? Timers.formatted(win.activeTimer) : ""
                                color: win.timerAccent
                                font.pixelSize: Math.round(12.5 * win.uiScale)
                                font.weight: Font.Bold
                            }
                        }

                        RowLayout {
                            visible: win.isRecording
                            spacing: Math.round(5 * win.uiScale)

                            Rectangle {
                                Layout.preferredWidth: Math.round(8 * win.uiScale)
                                Layout.preferredHeight: Layout.preferredWidth
                                radius: Layout.preferredWidth / 2
                                color: Colours.palette.m3error
                            }

                            StyledText {
                                text: "REC"
                                color: Colours.palette.m3error
                                font.pixelSize: Math.round(11.5 * win.uiScale)
                                font.weight: Font.Bold
                            }
                        }

                        // Shelf file count badge (like docs/bubbles.png: [inbox] 5)
                        RowLayout {
                            visible: win.hasShelf
                            spacing: Math.round(4 * win.uiScale)

                            MaterialIcon {
                                text: "inbox"
                                color: "#ffffff"
                                fontStyle: Tokens.font.icon.small
                                fontScale: 0.85 * win.uiScale
                            }

                            StyledText {
                                text: String(win.shelfItems.length)
                                color: "#ffffff"
                                font.pixelSize: Math.round(12 * win.uiScale)
                                font.weight: Font.Bold
                            }
                        }

                        // Active Steam game download badge (shows game name + %)
                        RowLayout {
                            visible: win.hasSteamDownload
                            spacing: Math.round(4 * win.uiScale)

                            MaterialIcon {
                                text: "downloading"
                                color: win.accentColor
                                fontStyle: Tokens.font.icon.small
                                fontScale: 0.85 * win.uiScale
                            }

                            StyledText {
                                Layout.maximumWidth: Math.round(115 * win.uiScale)
                                elide: Text.ElideRight
                                text: win.steamDownload.name || "Steam"
                                color: "#ffffff"
                                font.pixelSize: Math.round(11 * win.uiScale)
                                font.weight: Font.Medium
                            }

                            StyledText {
                                text: Math.round(win.steamDownload.percent ?? 0) + "%"
                                color: win.accentColor
                                font.pixelSize: Math.round(11.5 * win.uiScale)
                                font.weight: Font.Bold
                            }
                        }

                        // Generic download speed badge (only when Steam download isn't already showing)
                        RowLayout {
                            visible: win.downloadActive && !win.hasSteamDownload
                            spacing: Math.round(3 * win.uiScale)

                            MaterialIcon {
                                text: "downloading"
                                color: win.accentColor
                                fontStyle: Tokens.font.icon.small
                                fontScale: 0.85 * win.uiScale
                            }

                            StyledText {
                                text: Units.formatBytes(win.downloadBps, true)
                                color: win.accentColor
                                font.pixelSize: Math.round(11.5 * win.uiScale)
                                font.weight: Font.Bold
                            }
                        }

                        // Secondary monitor dim indicator
                        RowLayout {
                            visible: win.isDimmed
                            spacing: Math.round(3 * win.uiScale)

                            MaterialIcon {
                                text: "dark_mode"
                                color: Qt.rgba(1, 1, 1, 0.82)
                                fontStyle: Tokens.font.icon.small
                                fontScale: 0.8 * win.uiScale
                            }

                            StyledText {
                                text: Math.round(root.secondaryDimLevel * 100) + "%"
                                color: Qt.rgba(1, 1, 1, 0.78)
                                font.pixelSize: Math.round(11 * win.uiScale)
                                font.weight: Font.DemiBold
                            }
                        }
                    }

                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            if (win.hasSteamDownload)
                                win.panelMode = "steam";
                            else if (win.hasTimer)
                                win.panelMode = "timer";
                            else if (win.hasShelf)
                                win.panelMode = "shelf";
                            else if (win.isDimmed)
                                root.secondaryDimLevel = 0.0;
                            else if (win.isRecording)
                                win.panelMode = "menu";
                        }
                    }
                }
            }
        }
    }
}
