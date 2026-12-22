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

// Native Material 3 Expressive Radial Quick Menu (Kando / Fly-Pie inspired).
// Zero idle RAM: the overlay StyledWindow is only instantiated while open.
Scope {
    id: root

    property var regionSelector: null
    property bool open: false
    property ShellScreen targetScreen: null
    property string pendingAction: ""
    property string pendingScreenName: ""

    Timer {
        id: actionTimer

        interval: 120
        repeat: false
        onTriggered: {
            const act = root.pendingAction;
            const scrName = root.pendingScreenName;
            root.pendingAction = "";
            if (act === "screenshot") {
                root.regionSelector?.screenshot();
            } else if (act === "ocr") {
                root.regionSelector?.ocr();
            } else if (act === "record") {
                if (Recorder.running)
                    Recorder.stop();
                else
                    Recorder.start();
            } else if (act === "gamemode") {
                GameMode.enabled = !GameMode.enabled;
            } else if (act === "wallpaper") {
                if (Wallpapers.hasSkwd && scrName)
                    Quickshell.execDetached(["skwd-helm", "random", "-o", scrName]);
                else
                    Wallpapers.random();
            } else if (act === "audio") {
                Audio.cycleNextAudioOutput();
            } else if (act === "timer") {
                if (Timers.activeTimer)
                    Timers.cancel(Timers.activeTimer.id);
                else
                    Timers.start(600, qsTr("Quick timer"));
            } else if (act === "lock") {
                Audio.playLock();
                Quickshell.execDetached(["loginctl", "lock-session"]);
            }
        }
    }

    function dispatchAction(act: string, scrName: string): void {
        root.closeMenu();
        root.pendingAction = act;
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

                readonly property real ringRadius: 122
                readonly property real deadZoneRadius: 34
                readonly property color obsidianBg: Qt.rgba(0.03, 0.035, 0.045, 0.92)
                readonly property color accent: Colours.palette.m3primary

                property real centerX: width > 0 ? width / 2 : 960
                property real centerY: height > 0 ? height / 2 : 540
                property bool anchorLocked: false
                property bool readyForKeys: false
                property real cursorAngle: -Math.PI / 2
                property real cursorDist: 0
                property int activeIndex: -1
                property real openProgress: 0

                onWidthChanged: {
                    if (!anchorLocked && width > 0)
                        centerX = width / 2;
                }
                onHeightChanged: {
                    if (!anchorLocked && height > 0)
                        centerY = height / 2;
                }

                readonly property var actions: [
                    {
                        id: "screenshot",
                        icon: "screenshot_region",
                        label: qsTr("Screenshot"),
                        sub: qsTr("Area snip"),
                        accent: false
                    },
                    {
                        id: "ocr",
                        icon: "document_scanner",
                        label: qsTr("OCR Text"),
                        sub: qsTr("Extract text"),
                        accent: false
                    },
                    {
                        id: "record",
                        icon: Recorder.running ? "stop_circle" : "screen_record",
                        label: Recorder.running ? qsTr("Stop REC") : qsTr("Record"),
                        sub: Recorder.running ? qsTr("Recording active") : qsTr("Screen video"),
                        accent: Recorder.running
                    },
                    {
                        id: "gamemode",
                        icon: "sports_esports",
                        label: qsTr("Game Mode"),
                        sub: GameMode.enabled ? qsTr("Active") : qsTr("Off"),
                        accent: GameMode.enabled
                    },
                    {
                        id: "wallpaper",
                        icon: "wallpaper",
                        label: qsTr("Next Wall"),
                        sub: win.screen ? win.screen.name : "",
                        accent: false
                    },
                    {
                        id: "audio",
                        icon: "headphones",
                        label: qsTr("Switch Audio"),
                        sub: Audio.sink ? Audio.getNodeDisplayName(Audio.sink) : "",
                        accent: false
                    },
                    {
                        id: "timer",
                        icon: "timer",
                        label: Timers.activeTimer ? qsTr("Stop Timer") : qsTr("Timer 10m"),
                        sub: Timers.activeTimer ? Timers.formatted(Timers.activeTimer) : qsTr("Quick countdown"),
                        accent: Timers.activeTimer !== null
                    },
                    {
                        id: "lock",
                        icon: "lock",
                        label: qsTr("Lock"),
                        sub: qsTr("Lock screen"),
                        accent: false
                    }
                ]

                function triggerAction(idx: int): void {
                    if (idx < 0 || idx >= actions.length) {
                        root.closeMenu();
                        return;
                    }
                    root.dispatchAction(actions[idx].id, win.screen?.name ?? "");
                }

                function updateSelection(mx: real, my: real): void {
                    if (!anchorLocked && width > 0 && height > 0) {
                        const pad = ringRadius + 76;
                        centerX = Math.max(pad, Math.min(width - pad, mx));
                        centerY = Math.max(pad, Math.min(height - pad, my));
                        anchorLocked = true;
                        activeIndex = -1;
                        cursorDist = 0;
                        ringCanvas.requestPaint();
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
                    // Angle 0 at top (-PI/2), clockwise
                    let angle = Math.atan2(dy, dx) + Math.PI / 2;
                    if (angle < 0)
                        angle += Math.PI * 2;
                    cursorAngle = angle;
                    const count = actions.length;
                    const sector = (Math.PI * 2) / count;
                    const idx = Math.floor(((angle + sector / 2) % (Math.PI * 2)) / sector);
                    if (idx !== activeIndex) {
                        activeIndex = idx;
                        ringCanvas.requestPaint();
                    }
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
                    easing.overshoot: 0.75
                }

                // Subtle backdrop scrim
                Rectangle {
                    anchors.fill: parent
                    color: Qt.rgba(0, 0, 0, 0.24 * Math.min(1, win.openProgress))
                }

                Item {
                    id: keySink
                    anchors.fill: parent
                    focus: true

                    Keys.onEscapePressed: root.closeMenu()
                    Keys.onReturnPressed: {
                        if (win.readyForKeys && win.activeIndex >= 0)
                            win.triggerAction(win.activeIndex);
                    }
                    Keys.onEnterPressed: {
                        if (win.readyForKeys && win.activeIndex >= 0)
                            win.triggerAction(win.activeIndex);
                    }
                    Keys.onPressed: event => {
                        if (!win.readyForKeys)
                            return;
                        if (event.key >= Qt.Key_1 && event.key <= Qt.Key_8) {
                            win.triggerAction(event.key - Qt.Key_1);
                            event.accepted = true;
                        }
                    }
                }

                // Full-screen pointer tracker (marking-menu style: works at any distance!)
                MouseArea {
                    anchors.fill: parent
                    hoverEnabled: true
                    acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton

                    onEntered: win.updateSelection(mouseX, mouseY)
                    onPositionChanged: mouse => win.updateSelection(mouse.x, mouse.y)
                    onPressed: mouse => {
                        if (mouse.button === Qt.RightButton || mouse.button === Qt.MiddleButton) {
                            root.closeMenu();
                            return;
                        }
                        win.updateSelection(mouse.x, mouse.y);
                        if (win.activeIndex >= 0)
                            win.triggerAction(win.activeIndex);
                        else
                            root.closeMenu();
                    }
                }

                // Radial wheel container anchored at cursor
                Item {
                    id: wheel

                    readonly property real wheelSize: (win.ringRadius + 70) * 2
                    x: Math.round(win.centerX - wheelSize / 2)
                    y: Math.round(win.centerY - wheelSize / 2)
                    width: wheelSize
                    height: wheelSize
                    scale: 0.72 + 0.28 * win.openProgress
                    opacity: Math.min(1, win.openProgress * 1.4)

                    // Outer ring + glowing directional wedge on Canvas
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
                            const outerR = win.ringRadius + 38;
                            const innerR = win.deadZoneRadius + 4;

                            // Obsidian ring track
                            ctx.beginPath();
                            ctx.arc(cx, cy, outerR, 0, Math.PI * 2);
                            ctx.arc(cx, cy, innerR, 0, Math.PI * 2, true);
                            ctx.fillStyle = "rgba(7, 9, 12, 0.86)";
                            ctx.fill();

                            // Subtle outer rim
                            ctx.beginPath();
                            ctx.arc(cx, cy, outerR, 0, Math.PI * 2);
                            ctx.strokeStyle = Qt.alpha(win.accent, 0.30).toString();
                            ctx.lineWidth = 1.2;
                            ctx.stroke();

                            // Active glowing sector wedge
                            if (win.activeIndex >= 0) {
                                const count = win.actions.length;
                                const sector = (Math.PI * 2) / count;
                                const startAngle = -Math.PI / 2 + win.activeIndex * sector - sector / 2;
                                const endAngle = startAngle + sector;

                                ctx.beginPath();
                                ctx.arc(cx, cy, outerR - 1, startAngle, endAngle);
                                ctx.arc(cx, cy, innerR + 1, endAngle, startAngle, true);
                                ctx.closePath();
                                ctx.fillStyle = Qt.alpha(win.accent, 0.22).toString();
                                ctx.fill();

                                // Bright outer arc highlight
                                ctx.beginPath();
                                ctx.arc(cx, cy, outerR - 1, startAngle, endAngle);
                                ctx.strokeStyle = win.accent.toString();
                                ctx.lineWidth = 2.5;
                                ctx.stroke();
                            }
                        }
                    }

                    // Center hub showing active action label + subtitle (or cancel icon)
                    Rectangle {
                        anchors.centerIn: parent
                        width: win.deadZoneRadius * 2 + 12
                        height: width
                        radius: width / 2
                        color: win.obsidianBg
                        border.width: 1.5
                        border.color: win.activeIndex >= 0 ? win.accent : Qt.alpha(win.accent, 0.35)

                        Behavior on border.color { ColorAnimation { duration: 120 } }

                        ColumnLayout {
                            anchors.centerIn: parent
                            width: parent.width - 14
                            spacing: 1

                            MaterialIcon {
                                Layout.alignment: Qt.AlignHCenter
                                text: win.activeIndex >= 0 ? win.actions[win.activeIndex].icon : "close"
                                color: win.activeIndex >= 0 ? win.accent : Qt.rgba(1, 1, 1, 0.55)
                                fontStyle: Tokens.font.icon.medium
                                fontScale: 0.95
                            }

                            StyledText {
                                Layout.fillWidth: true
                                horizontalAlignment: Text.AlignHCenter
                                elide: Text.ElideRight
                                text: win.activeIndex >= 0 ? win.actions[win.activeIndex].label : qsTr("Cancel")
                                color: "#ffffff"
                                font.pixelSize: 10
                                font.weight: Font.Bold
                            }
                        }
                    }

                    // 8 radial action nodes
                    Repeater {
                        model: win.actions

                        delegate: Item {
                            id: nodeItem

                            required property var modelData
                            required property int index

                            readonly property real angle: -Math.PI / 2 + index * (Math.PI * 2 / win.actions.length)
                            readonly property bool isActive: index === win.activeIndex
                            readonly property real nodeRadius: win.ringRadius - 6

                            width: 68
                            height: 54
                            x: Math.round(wheel.width / 2 + Math.cos(angle) * nodeRadius - width / 2)
                            y: Math.round(wheel.height / 2 + Math.sin(angle) * nodeRadius - height / 2)
                            scale: isActive ? 1.12 : 1.0

                            Behavior on scale { NumberAnimation { duration: 140; easing.type: Easing.OutCubic } }

                            ColumnLayout {
                                anchors.centerIn: parent
                                width: parent.width
                                spacing: 2

                                Rectangle {
                                    Layout.alignment: Qt.AlignHCenter
                                    width: 34
                                    height: 34
                                    radius: 17
                                    color: nodeItem.isActive
                                        ? win.accent
                                        : (nodeItem.modelData.accent ? Qt.alpha(win.accent, 0.24) : Qt.rgba(1, 1, 1, 0.08))

                                    Behavior on color { ColorAnimation { duration: 120 } }

                                    MaterialIcon {
                                        anchors.centerIn: parent
                                        text: nodeItem.modelData.icon
                                        color: nodeItem.isActive
                                            ? Colours.palette.m3onPrimary
                                            : (nodeItem.modelData.accent ? win.accent : "#ffffff")
                                        fontStyle: Tokens.font.icon.small
                                        fontScale: 1.0
                                    }
                                }

                                StyledText {
                                    Layout.fillWidth: true
                                    horizontalAlignment: Text.AlignHCenter
                                    elide: Text.ElideRight
                                    text: nodeItem.modelData.label
                                    color: nodeItem.isActive ? "#ffffff" : Qt.rgba(1, 1, 1, 0.78)
                                    font.pixelSize: 11
                                    font.weight: nodeItem.isActive ? Font.Bold : Font.Medium
                                }
                            }
                        }
                    }

                    // Floating subtitle pill below the wheel when an action is highlighted
                    Rectangle {
                        visible: win.activeIndex >= 0 && win.actions[win.activeIndex].sub.length > 0
                        anchors.top: parent.bottom
                        anchors.topMargin: -16
                        anchors.horizontalCenter: parent.horizontalCenter
                        implicitWidth: subPillText.implicitWidth + 24
                        implicitHeight: 26
                        radius: 13
                        color: win.obsidianBg
                        border.width: 1
                        border.color: Qt.alpha(win.accent, 0.35)

                        StyledText {
                            id: subPillText
                            anchors.centerIn: parent
                            text: win.activeIndex >= 0 ? win.actions[win.activeIndex].sub : ""
                            color: Qt.rgba(1, 1, 1, 0.85)
                            font.pixelSize: 11
                            font.weight: Font.Medium
                        }
                    }
                }
            }
        }
    }
}
