pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Caelestia.Config
import qs.components
import qs.components.containers
import qs.components.misc
import qs.services
import qs.utils
import qs.modules.nexus

// Native Material 3 Expressive Radial Menu (Kando / Fly-Pie style) with
// nested submenus, animated wheel gliding, breadcrumb trail lines, and JSON config.
// Zero idle RAM: the overlay StyledWindow is only instantiated while open.
Scope {
    id: root

    property var regionSelector: null
    property bool open: false
    property ShellScreen targetScreen: null
    property var pendingNode: null
    property string pendingScreenName: ""
    property bool skwdPaused: false

    Timer {
        id: actionTimer

        interval: 120
        repeat: false
        onTriggered: {
            const node = root.pendingNode;
            const scrName = root.pendingScreenName;
            root.pendingNode = null;
            if (!node)
                return;

            if (node.type === "command" && node.command) {
                Quickshell.execDetached(["sh", "-c", String(node.command)]);
                return;
            }
            if (node.type === "url" && node.url) {
                Quickshell.execDetached(["xdg-open", String(node.url)]);
                return;
            }

            const act = node.action || "";
            if (act === "screenshot") {
                root.regionSelector?.screenshot();
            } else if (act === "qr") {
                root.regionSelector?.qr();
            } else if (act === "ocr") {
                root.regionSelector?.ocr();
            } else if (act === "search") {
                root.regionSelector?.search();
            } else if (act === "record") {
                if (Recorder.running)
                    Recorder.stop();
                else
                    Recorder.start();
            } else if (act === "recordGif") {
                if (Recorder.running)
                    Recorder.stop();
                else
                    Recorder.startGif();
            } else if (act === "gamemode") {
                GameMode.enabled = !GameMode.enabled;
            } else if (act === "mediaPlayPause") {
                Players.active?.togglePlaying();
            } else if (act === "mediaNext") {
                Players.active?.next();
            } else if (act === "mediaPrev") {
                Players.active?.previous();
            } else if (act === "audioCycle") {
                Audio.cycleNextAudioOutput();
            } else if (act === "audioMute") {
                if (Audio.sink?.audio)
                    Audio.sink.audio.muted = !Audio.sink.audio.muted;
            } else if (act === "wallRandom") {
                if (Wallpapers.hasSkwd && scrName)
                    Quickshell.execDetached(["skwd-helm", "random", "-o", scrName]);
                else
                    Wallpapers.random();
            } else if (act === "wallNext") {
                if (Wallpapers.hasSkwd && scrName)
                    Quickshell.execDetached(["skwd-helm", "next", "-o", scrName]);
                else
                    Wallpapers.random();
            } else if (act === "wallPrev") {
                if (Wallpapers.hasSkwd && scrName)
                    Quickshell.execDetached(["skwd-helm", "prev", "-o", scrName]);
                else
                    Wallpapers.random();
            } else if (act === "wallPicker") {
                if (Wallpapers.hasSkwd && scrName)
                    Quickshell.execDetached(["python3", Quickshell.shellPath("scripts/skwd_pick_for_monitor.py"), scrName]);
                else
                    WindowFactory.create(null, { initialPageIdx: "appearance", initialSubPage: "wallpapers" });
            } else if (act === "wallPauseToggle") {
                if (Wallpapers.hasSkwd) {
                    root.skwdPaused = !root.skwdPaused;
                    Quickshell.execDetached(["skwd-helm", root.skwdPaused ? "pause" : "resume"]);
                } else {
                    GlobalConfig.background.videoWallpaperPaused = !GlobalConfig.background.videoWallpaperPaused;
                }
            } else if (act === "timer10") {
                if (Timers.activeTimer)
                    Timers.cancel(Timers.activeTimer.id);
                else
                    Timers.start(600, qsTr("Quick timer"));
            } else if (act === "openNexus") {
                WindowFactory.create(null, {});
            } else if (act === "lock") {
                Audio.playLock();
                Quickshell.execDetached(["loginctl", "lock-session"]);
            }
        }
    }

    function dispatchNode(node: var, scrName: string): void {
        root.closeMenu();
        root.pendingNode = node;
        root.pendingScreenName = scrName;
        actionTimer.restart();
    }

    function openMenu(): void {
        const screens = Screens.screens || [];
        if (screens.length === 0)
            return;
        const curName = Kwin.cursorOutputName() || Screens.activeScreen?.name || screens[0].name;
        targetScreen = screens.find(s => s.name === curName) ?? Screens.activeScreen ?? screens[0];
        open = true;
    }

    function closeMenu(): void {
        open = false;
    }

    function toggleMenu(): void {
        if (open)
            closeMenu();
        else
            openMenu();
    }

    // qmllint disable unresolved-type
    CustomShortcut {
        // qmllint enable unresolved-type
        name: "radialMenu"
        description: qsTr("Open radial quick menu at cursor")
        onPressed: root.toggleMenu()
    }

    IpcHandler {
        function open(): void { root.openMenu(); }
        function close(): void { root.closeMenu(); }
        function toggle(): void { root.toggleMenu(); }

        target: "radial"
    }

    Loader {
        id: overlayLoader

        active: root.open && root.targetScreen !== null

        sourceComponent: Component {
            StyledWindow {
                id: win

                readonly property real ringRadius: RadialMenuStore.ringRadius
                readonly property real deadZoneRadius: 36
                readonly property color obsidianBg: Qt.rgba(0.03, 0.035, 0.045, 0.93)
                readonly property color accent: Colours.palette.m3primary

                property real centerX: width > 0 ? width / 2 : 960
                property real centerY: height > 0 ? height / 2 : 540
                property bool anchorLocked: false
                property bool readyForKeys: false
                property real cursorAngle: -Math.PI / 2
                property real cursorDist: 0
                property int activeIndex: -1
                property real openProgress: 0
                property real submenuPop: 1.0

                // Stack of { title, icon, items, x, y } for Kando-style nested submenus
                property var navStack: []
                readonly property bool inSubmenu: navStack.length > 0
                readonly property var currentItems: {
                    if (navStack.length > 0)
                        return navStack[navStack.length - 1].items || [];
                    return RadialMenuStore.items || [];
                }
                readonly property string currentTitle: {
                    if (navStack.length > 0)
                        return navStack[navStack.length - 1].title || "";
                    return "";
                }

                function isNodeHighlighted(node: var): bool {
                    if (!node || node.type !== "action")
                        return false;
                    if (node.action === "gamemode")
                        return GameMode.enabled;
                    if (node.action === "record" || node.action === "recordGif")
                        return Recorder.running;
                    if (node.action === "timer10")
                        return Timers.activeTimer !== null;
                    if (node.action === "audioMute")
                        return Audio.muted;
                    return false;
                }

                function subtitleFor(node: var): string {
                    if (!node)
                        return "";
                    if (node.type === "submenu")
                        return qsTr("%1 items").arg((node.items || []).length);
                    if (node.type === "action") {
                        if (node.action === "gamemode")
                            return GameMode.enabled ? qsTr("Active") : qsTr("Off");
                        if (node.action === "audioCycle")
                            return Audio.sink ? Audio.getNodeDisplayName(Audio.sink) : "";
                        if (node.action === "timer10")
                            return Timers.activeTimer ? Timers.formatted(Timers.activeTimer) : qsTr("10 min");
                        if (node.action === "record")
                            return Recorder.running ? qsTr("Stop recording") : qsTr("Start recording");
                    }
                    return node.sub || "";
                }

                function enterSubmenu(node: var, idx: int): void {
                    const count = currentItems.length;
                    const angle = -Math.PI / 2 + idx * (Math.PI * 2 / Math.max(1, count));
                    const shiftDist = ringRadius * 1.15;
                    const pad = ringRadius + 78;
                    const prevX = centerX;
                    const prevY = centerY;
                    const nextX = Math.max(pad, Math.min(width - pad, prevX + Math.cos(angle) * shiftDist));
                    const nextY = Math.max(pad, Math.min(height - pad, prevY + Math.sin(angle) * shiftDist));

                    const nextStack = navStack.slice();
                    nextStack.push({
                        title: node.label || "",
                        icon: node.icon || "folder",
                        items: node.items || [],
                        parentX: prevX,
                        parentY: prevY
                    });
                    navStack = nextStack;
                    centerX = nextX;
                    centerY = nextY;
                    activeIndex = -1;
                    submenuPopAnim.restart();
                    ringCanvas.requestPaint();
                    trailCanvas.requestPaint();
                }

                function goBack(): void {
                    if (navStack.length === 0) {
                        root.closeMenu();
                        return;
                    }
                    const nextStack = navStack.slice();
                    const popped = nextStack.pop();
                    navStack = nextStack;
                    centerX = popped.parentX;
                    centerY = popped.parentY;
                    activeIndex = -1;
                    submenuPopAnim.restart();
                    ringCanvas.requestPaint();
                    trailCanvas.requestPaint();
                }

                function triggerItem(idx: int): void {
                    const list = currentItems;
                    if (idx < 0 || idx >= list.length) {
                        goBack();
                        return;
                    }
                    const node = list[idx];
                    if (node.type === "submenu" && Array.isArray(node.items) && node.items.length > 0) {
                        enterSubmenu(node, idx);
                        return;
                    }
                    root.dispatchNode(node, win.screen?.name ?? "");
                }

                function updateSelection(mx: real, my: real): void {
                    if (!anchorLocked && width > 0 && height > 0) {
                        const pad = ringRadius + 78;
                        centerX = Math.max(pad, Math.min(width - pad, mx));
                        centerY = Math.max(pad, Math.min(height - pad, my));
                        anchorLocked = true;
                        activeIndex = -1;
                        cursorDist = 0;
                        ringCanvas.requestPaint();
                        trailCanvas.requestPaint();
                        return;
                    }
                    const dx = mx - centerX;
                    const dy = my - centerY;
                    cursorDist = Math.hypot(dx, dy);
                    if (cursorDist < deadZoneRadius) {
                        if (activeIndex !== -1) {
                            activeIndex = -1;
                            ringCanvas.requestPaint();
                        }
                        return;
                    }
                    const count = currentItems.length;
                    if (count === 0)
                        return;
                    let angle = Math.atan2(dy, dx) + Math.PI / 2;
                    if (angle < 0)
                        angle += Math.PI * 2;
                    cursorAngle = angle;
                    const sector = (Math.PI * 2) / count;
                    const idx = Math.floor(((angle + sector / 2) % (Math.PI * 2)) / sector);
                    if (idx !== activeIndex) {
                        activeIndex = idx;
                        ringCanvas.requestPaint();
                    }
                }

                onWidthChanged: {
                    if (!anchorLocked && width > 0)
                        centerX = width / 2;
                }
                onHeightChanged: {
                    if (!anchorLocked && height > 0)
                        centerY = height / 2;
                }
                onCenterXChanged: trailCanvas.requestPaint()
                onCenterYChanged: trailCanvas.requestPaint()

                Behavior on centerX {
                    enabled: win.anchorLocked
                    NumberAnimation { duration: 240; easing.type: Easing.OutQuint }
                }
                Behavior on centerY {
                    enabled: win.anchorLocked
                    NumberAnimation { duration: 240; easing.type: Easing.OutQuint }
                }

                screen: root.targetScreen
                Config.screen: root.targetScreen.name
                Tokens.screen: root.targetScreen.name
                name: "radial-menu"
                WlrLayershell.namespace: "caelestia-radial"
                WlrLayershell.layer: WlrLayer.Overlay
                WlrLayershell.exclusionMode: ExclusionMode.Ignore
                WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive
                anchors.top: true
                anchors.bottom: true
                anchors.left: true
                anchors.right: true
                color: "transparent"
                surfaceFormat.opaque: false

                Component.onCompleted: {
                    openAnim.start();
                    keySink.forceActiveFocus();
                    keyGuardTimer.start();
                    ringCanvas.requestPaint();
                    trailCanvas.requestPaint();
                }

                Timer {
                    id: keyGuardTimer
                    interval: 180
                    repeat: false
                    onTriggered: win.readyForKeys = true
                }

                NumberAnimation {
                    id: openAnim
                    target: win
                    property: "openProgress"
                    from: 0
                    to: 1
                    duration: 210
                    easing.type: Easing.OutBack
                    easing.overshoot: 0.7
                }

                NumberAnimation {
                    id: submenuPopAnim
                    target: win
                    property: "submenuPop"
                    from: 0.84
                    to: 1.0
                    duration: 200
                    easing.type: Easing.OutBack
                    easing.overshoot: 0.8
                }

                // Subtle backdrop scrim
                Rectangle {
                    anchors.fill: parent
                    color: Qt.rgba(0, 0, 0, 0.26 * Math.min(1, win.openProgress))
                }

                // Full-screen Kando breadcrumb trail connecting parent centers to current wheel
                Canvas {
                    id: trailCanvas

                    anchors.fill: parent
                    antialiasing: true

                    onPaint: {
                        const ctx = getContext("2d");
                        ctx.clearRect(0, 0, width, height);
                        if (win.navStack.length === 0)
                            return;

                        // Draw connecting glowing trail lines
                        ctx.strokeStyle = Qt.alpha(win.accent, 0.65).toString();
                        ctx.lineWidth = 3;
                        ctx.lineCap = "round";
                        ctx.beginPath();
                        ctx.moveTo(win.navStack[0].parentX, win.navStack[0].parentY);
                        for (let i = 1; i < win.navStack.length; i++)
                            ctx.lineTo(win.navStack[i].parentX, win.navStack[i].parentY);
                        ctx.lineTo(win.centerX, win.centerY);
                        ctx.stroke();

                        // Draw parent breadcrumb dots
                        for (let i = 0; i < win.navStack.length; i++) {
                            const px = win.navStack[i].parentX;
                            const py = win.navStack[i].parentY;

                            ctx.beginPath();
                            ctx.arc(px, py, 14, 0, Math.PI * 2);
                            ctx.fillStyle = "rgba(8, 10, 14, 0.92)";
                            ctx.fill();
                            ctx.lineWidth = 2;
                            ctx.strokeStyle = win.accent.toString();
                            ctx.stroke();

                            ctx.beginPath();
                            ctx.arc(px, py, 5, 0, Math.PI * 2);
                            ctx.fillStyle = win.accent.toString();
                            ctx.fill();
                        }
                    }
                }

                Item {
                    id: keySink
                    anchors.fill: parent
                    focus: true

                    Keys.onEscapePressed: root.closeMenu()
                    Keys.onPressed: event => {
                        if (!win.readyForKeys)
                            return;
                        if (event.key === Qt.Key_Backspace) {
                            win.goBack();
                            event.accepted = true;
                            return;
                        }
                        if ((event.key === Qt.Key_Return || event.key === Qt.Key_Enter) && win.activeIndex >= 0) {
                            win.triggerItem(win.activeIndex);
                            event.accepted = true;
                            return;
                        }
                        if (event.key >= Qt.Key_1 && event.key <= Qt.Key_9) {
                            const idx = event.key - Qt.Key_1;
                            if (idx < win.currentItems.length)
                                win.triggerItem(idx);
                            event.accepted = true;
                        }
                    }
                }

                // Full-screen pointer tracker (marking-menu style)
                MouseArea {
                    anchors.fill: parent
                    hoverEnabled: true
                    acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton

                    onEntered: win.updateSelection(mouseX, mouseY)
                    onPositionChanged: mouse => win.updateSelection(mouse.x, mouse.y)
                    onPressed: mouse => {
                        if (mouse.button === Qt.RightButton || mouse.button === Qt.MiddleButton) {
                            win.goBack();
                            return;
                        }
                        win.updateSelection(mouse.x, mouse.y);
                        if (win.activeIndex >= 0)
                            win.triggerItem(win.activeIndex);
                        else
                            win.goBack();
                    }
                }

                // Radial wheel container
                Item {
                    id: wheel

                    readonly property real wheelSize: (win.ringRadius + 72) * 2
                    x: Math.round(win.centerX - wheelSize / 2)
                    y: Math.round(win.centerY - wheelSize / 2)
                    width: wheelSize
                    height: wheelSize
                    scale: (0.72 + 0.28 * win.openProgress) * win.submenuPop
                    opacity: Math.min(1, win.openProgress * 1.4)

                    Canvas {
                        id: ringCanvas

                        anchors.fill: parent
                        antialiasing: true
                        onWidthChanged: requestPaint()
                        onHeightChanged: requestPaint()
                        Component.onCompleted: requestPaint()

                        onPaint: {
                            const ctx = getContext("2d");
                            ctx.clearRect(0, 0, width, height);

                            const cx = width / 2;
                            const cy = height / 2;
                            const outerR = win.ringRadius + 40;
                            const innerR = win.deadZoneRadius + 4;

                            // Obsidian ring track
                            ctx.beginPath();
                            ctx.arc(cx, cy, outerR, 0, Math.PI * 2);
                            ctx.arc(cx, cy, innerR, 0, Math.PI * 2, true);
                            ctx.fillStyle = "rgba(7, 9, 12, 0.88)";
                            ctx.fill();

                            // Subtle outer rim
                            ctx.beginPath();
                            ctx.arc(cx, cy, outerR, 0, Math.PI * 2);
                            ctx.strokeStyle = Qt.alpha(win.accent, 0.32).toString();
                            ctx.lineWidth = 1.2;
                            ctx.stroke();

                            // Active glowing sector wedge
                            const count = win.currentItems.length;
                            if (win.activeIndex >= 0 && count > 0) {
                                const sector = (Math.PI * 2) / count;
                                const startAngle = -Math.PI / 2 + win.activeIndex * sector - sector / 2;
                                const endAngle = startAngle + sector;

                                ctx.beginPath();
                                ctx.arc(cx, cy, outerR - 1, startAngle, endAngle);
                                ctx.arc(cx, cy, innerR + 1, endAngle, startAngle, true);
                                ctx.closePath();
                                ctx.fillStyle = Qt.alpha(win.accent, 0.22).toString();
                                ctx.fill();

                                ctx.beginPath();
                                ctx.arc(cx, cy, outerR - 1, startAngle, endAngle);
                                ctx.strokeStyle = win.accent.toString();
                                ctx.lineWidth = 2.6;
                                ctx.stroke();
                            }
                        }
                    }

                    // Center hub: Back button inside submenu, Cancel at root, or Active item preview
                    Rectangle {
                        anchors.centerIn: parent
                        width: win.deadZoneRadius * 2 + 12
                        height: width
                        radius: width / 2
                        color: win.obsidianBg
                        border.width: 1.5
                        border.color: win.activeIndex >= 0 ? win.accent : Qt.alpha(win.accent, 0.38)

                        Behavior on border.color { ColorAnimation { duration: 120 } }

                        ColumnLayout {
                            anchors.centerIn: parent
                            width: parent.width - 14
                            spacing: 1

                            MaterialIcon {
                                Layout.alignment: Qt.AlignHCenter
                                text: {
                                    if (win.activeIndex >= 0 && win.activeIndex < win.currentItems.length)
                                        return win.currentItems[win.activeIndex].icon || "circle";
                                    return win.inSubmenu ? "arrow_back" : "close";
                                }
                                color: win.activeIndex >= 0 ? win.accent : Qt.rgba(1, 1, 1, 0.65)
                                fontStyle: Tokens.font.icon.medium
                                fontScale: 0.95
                            }

                            StyledText {
                                Layout.fillWidth: true
                                horizontalAlignment: Text.AlignHCenter
                                elide: Text.ElideRight
                                text: {
                                    if (win.activeIndex >= 0 && win.activeIndex < win.currentItems.length)
                                        return win.currentItems[win.activeIndex].label || "";
                                    return win.inSubmenu ? qsTr("Back") : qsTr("Cancel");
                                }
                                color: "#ffffff"
                                font.pixelSize: 10
                                font.weight: Font.Bold
                            }
                        }
                    }

                    // Radial action & submenu nodes
                    Repeater {
                        model: win.currentItems

                        delegate: Item {
                            id: nodeItem

                            required property var modelData
                            required property int index

                            readonly property int totalCount: Math.max(1, win.currentItems.length)
                            readonly property real angle: -Math.PI / 2 + index * (Math.PI * 2 / totalCount)
                            readonly property bool isActive: index === win.activeIndex
                            readonly property bool isSubmenu: modelData.type === "submenu"
                            readonly property bool isOn: win.isNodeHighlighted(modelData)
                            readonly property real nodeRadius: win.ringRadius - 6

                            width: 72
                            height: 56
                            x: Math.round(wheel.width / 2 + Math.cos(angle) * nodeRadius - width / 2)
                            y: Math.round(wheel.height / 2 + Math.sin(angle) * nodeRadius - height / 2)
                            scale: isActive ? 1.13 : 1.0

                            Behavior on scale { NumberAnimation { duration: 140; easing.type: Easing.OutCubic } }

                            ColumnLayout {
                                anchors.centerIn: parent
                                width: parent.width
                                spacing: 2

                                Item {
                                    Layout.alignment: Qt.AlignHCenter
                                    width: 36
                                    height: 36

                                    Rectangle {
                                        anchors.centerIn: parent
                                        width: 34
                                        height: 34
                                        radius: 17
                                        color: nodeItem.isActive
                                            ? win.accent
                                            : (nodeItem.isOn ? Qt.alpha(win.accent, 0.26) : Qt.rgba(1, 1, 1, 0.08))
                                        border.width: nodeItem.isSubmenu && !nodeItem.isActive ? 1.2 : 0
                                        border.color: Qt.alpha(win.accent, 0.55)

                                        Behavior on color { ColorAnimation { duration: 120 } }

                                        MaterialIcon {
                                            anchors.centerIn: parent
                                            text: nodeItem.modelData.icon || "circle"
                                            color: nodeItem.isActive
                                                ? Colours.palette.m3onPrimary
                                                : (nodeItem.isOn ? win.accent : "#ffffff")
                                            fontStyle: Tokens.font.icon.small
                                            fontScale: 1.0
                                        }
                                    }

                                    // Tiny submenu badge dot at bottom-right of submenu icon
                                    Rectangle {
                                        visible: nodeItem.isSubmenu
                                        anchors.right: parent.right
                                        anchors.bottom: parent.bottom
                                        width: 9
                                        height: 9
                                        radius: 4.5
                                        color: nodeItem.isActive ? "#ffffff" : win.accent
                                        border.width: 1.5
                                        border.color: "#07090c"
                                    }
                                }

                                StyledText {
                                    Layout.fillWidth: true
                                    horizontalAlignment: Text.AlignHCenter
                                    elide: Text.ElideRight
                                    text: nodeItem.modelData.label || ""
                                    color: nodeItem.isActive ? "#ffffff" : Qt.rgba(1, 1, 1, 0.80)
                                    font.pixelSize: 11
                                    font.weight: nodeItem.isActive ? Font.Bold : Font.Medium
                                }
                            }
                        }
                    }

                    // Floating subtitle pill below the wheel
                    Rectangle {
                        readonly property string subText: (win.activeIndex >= 0 && win.activeIndex < win.currentItems.length)
                            ? win.subtitleFor(win.currentItems[win.activeIndex])
                            : (win.inSubmenu ? win.currentTitle : "")

                        visible: subText.length > 0
                        anchors.top: parent.bottom
                        anchors.topMargin: -14
                        anchors.horizontalCenter: parent.horizontalCenter
                        implicitWidth: subPillText.implicitWidth + 24
                        implicitHeight: 26
                        radius: 13
                        color: win.obsidianBg
                        border.width: 1
                        border.color: Qt.alpha(win.accent, 0.38)

                        StyledText {
                            id: subPillText
                            anchors.centerIn: parent
                            text: parent.subText
                            color: Qt.rgba(1, 1, 1, 0.88)
                            font.pixelSize: 11
                            font.weight: Font.Medium
                        }
                    }
                }
            }
        }
    }
}
