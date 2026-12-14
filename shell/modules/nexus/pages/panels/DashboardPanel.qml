pragma ComponentBehavior: Bound

import QtQuick
import "../../../dashboard/CardLayout.js" as Cards
import QtQuick.Layouts
import Quickshell
import M3Shapes
import Caelestia.Config
import qs.components
import qs.components.controls
import qs.services
import qs.utils
import qs.modules.nexus.common

PageBase {
    id: root

    readonly property var cards: Config.dashboard.cards
    readonly property var layoutState: Cards.read(cards)
    readonly property var preview: Cards.arrange(cards, Tokens.sizes.dashboard, Tokens.spacing.medium)
    readonly property var cardNames: ({weather: qsTr("Weather card"), profile: qsTr("Profile card"), clock: qsTr("Clock card"), calendar: qsTr("Calendar card"), resources: qsTr("System resources card"), media: qsTr("Player card")})
    property string selection: ""
    readonly property string selectedCard: preview.boxes[selection] ? selection : Object.keys(preview.boxes)[0]

    function resizeCard(axis: string, value: int): void {
        const state = Cards.read(cards);
        state[axis][selectedCard] = value;
        GlobalConfig.dashboard.cards.customLayout = JSON.stringify(state);
    }

    function swapCards(first: int, second: int): void {
        const state = Cards.read(cards);
        const key = state.order[first];
        state.order[first] = state.order[second];
        state.order[second] = key;
        GlobalConfig.dashboard.cards.customLayout = JSON.stringify(state);
    }
    readonly property int visibleCards: [cards.profile, cards.weather, cards.clock, cards.calendar, cards.resources, cards.media].filter(Boolean).length

    readonly property list<MenuItem> dashboardShapeItems: [
        MenuItem {
            property int value: MaterialShape.Circle

            text: qsTr("Circle")
        },
        MenuItem {
            property int value: MaterialShape.Square

            text: qsTr("Square")
        },
        MenuItem {
            property int value: MaterialShape.Pill

            text: qsTr("Pill")
        },
        MenuItem {
            property int value: MaterialShape.Diamond

            text: qsTr("Diamond")
        },
        MenuItem {
            property int value: MaterialShape.ClamShell

            text: qsTr("Clam Shell")
        },
        MenuItem {
            property int value: MaterialShape.Pentagon

            text: qsTr("Pentagon")
        },
        MenuItem {
            property int value: MaterialShape.Gem

            text: qsTr("Gem")
        },
        MenuItem {
            property int value: MaterialShape.Cookie4Sided

            text: qsTr("Cookie 4-Sided")
        },
        MenuItem {
            property int value: MaterialShape.Cookie6Sided

            text: qsTr("Cookie 6-Sided")
        },
        MenuItem {
            property int value: MaterialShape.Cookie7Sided

            text: qsTr("Cookie 7-Sided")
        },
        MenuItem {
            property int value: MaterialShape.Cookie9Sided

            text: qsTr("Cookie 9-Sided")
        },
        MenuItem {
            property int value: MaterialShape.Cookie12Sided

            text: qsTr("Cookie 12-Sided")
        }
    ]

    title: qsTr("Dashboard")
    isSubPage: true

    ColumnLayout {
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.top: parent.top
        width: root.cappedWidth
        spacing: Tokens.spacing.extraSmall / 2

        SectionHeader {
            first: true
            text: qsTr("General")
        }

        ToggleRow {
            first: true
            text: qsTr("Enabled")
            reset: ({ node: GlobalConfig.dashboard, setting: "enabled" })
            checked: Config.dashboard.enabled
            onToggled: GlobalConfig.dashboard.enabled = checked
        }

        ToggleRow {
            Layout.fillWidth: true
            text: qsTr("Show on hover")
            subtext: qsTr("Reveal when the cursor reaches the screen edge")
            reset: ({ node: GlobalConfig.dashboard, setting: "showOnHover" })
            checked: Config.dashboard.showOnHover
            onToggled: GlobalConfig.dashboard.showOnHover = checked
        }

        SelectRow {
            Layout.fillWidth: true
            label: qsTr("Dashboard profile picture shape")
            subtext: qsTr("Choose the shape of the profile picture on the dashboard")
            fallbackIcon: "person"
            fallbackText: qsTr("Pill")
            active: {
                for (let i = 0; i < dashboardShapeItems.length; i++) {
                    if (dashboardShapeItems[i].value === GlobalConfig.dashboard.profilePicShape)
                        return dashboardShapeItems[i];
                }
                return dashboardShapeItems[0];
            }
            menuItems: dashboardShapeItems
            onSelected: item => {
                GlobalConfig.dashboard.profilePicShape = item.value
            }
        }
        ToggleRow {
            Layout.fillWidth: true
            last: true
            text: qsTr("Show clock seconds")
            subtext: qsTr("Display seconds below the clock in the dashboard")
            reset: ({ node: GlobalConfig.dashboard, setting: "showClockSeconds" })
            checked: Config.dashboard.showClockSeconds
            onToggled: GlobalConfig.dashboard.showClockSeconds = checked
        }
        SectionHeader {
            text: qsTr("Dashboard cards")
        }

        StyledText {
            Layout.fillWidth: true
            text: qsTr("Drag cards to swap them. Drag the player to either side. Select a card to resize it.")
            wrapMode: Text.WordWrap
            font: Tokens.font.body.small
        }

        Item {
            id: canvas
            Layout.fillWidth: true
            Layout.topMargin: Tokens.spacing.medium
            Layout.bottomMargin: Tokens.spacing.medium
            implicitHeight: root.preview.height * ratio
            readonly property real ratio: Math.min(width / root.preview.width, 280 / root.preview.height)
            readonly property real leftEdge: (width - root.preview.width * ratio) / 2
            property string targetKey: ""

            Repeater {
                model: ["weather", "profile", "clock", "calendar", "resources", "media"]
                delegate: Rectangle {
                    id: tile
                    required property string modelData
                    readonly property var box: root.preview.boxes[modelData]
                    readonly property bool selected: root.selectedCard === modelData
                    visible: !!box
                    x: canvas.leftEdge + (box?.x ?? 0) * canvas.ratio
                    y: (box?.y ?? 0) * canvas.ratio
                    width: (box?.w ?? 0) * canvas.ratio
                    height: (box?.h ?? 0) * canvas.ratio
                    radius: Tokens.rounding.medium
                    color: selected ? Colours.palette.m3primaryContainer : Colours.palette.m3surfaceContainerHighest
                    border.width: canvas.targetKey === modelData || selected ? 2 : 0
                    border.color: Colours.palette.m3primary
                    transform: Translate { x: pointer.dx; y: pointer.dy }
                    z: pointer.pressed ? 2 : 0
                    opacity: pointer.pressed ? 0.8 : 1

                    Column {
                        anchors.centerIn: parent
                        width: parent.width - 4
                        MaterialIcon {
                            anchors.horizontalCenter: parent.horizontalCenter
                            text: ({weather: "cloud", profile: "person", clock: "schedule", calendar: "calendar_month", resources: "memory", media: "music_note"})[tile.modelData]
                            color: tile.selected ? Colours.palette.m3onPrimaryContainer : Colours.palette.m3onSurface
                        }
                        StyledText {
                            width: parent.width
                            visible: width >= 85 && tile.height >= 56
                            text: root.cardNames[tile.modelData]
                            horizontalAlignment: Text.AlignHCenter
                            elide: Text.ElideRight
                            font: Tokens.font.label.small
                            color: tile.selected ? Colours.palette.m3onPrimaryContainer : Colours.palette.m3onSurface
                        }
                    }

                    MouseArea {
                        id: pointer
                        anchors.fill: parent
                        preventStealing: true
                        cursorShape: pressed ? Qt.ClosedHandCursor : Qt.OpenHandCursor
                        property point start
                        property real dx: 0
                        property real dy: 0
                        function clearDrag(): void {
                            dx = dy = 0;
                            canvas.targetKey = "";
                        }
                        onPressed: mouse => {
                            start = mapToItem(canvas, mouse.x, mouse.y);
                            root.selection = tile.modelData;
                        }
                        onPositionChanged: mouse => {
                            if (!pressed) return;
                            const p = mapToItem(canvas, mouse.x, mouse.y);
                            dx = p.x - start.x;
                            dy = p.y - start.y;
                            canvas.targetKey = Object.keys(root.preview.boxes).find(k => {
                                const b = root.preview.boxes[k];
                                const x = (p.x - canvas.leftEdge) / canvas.ratio;
                                const y = p.y / canvas.ratio;
                                return k !== tile.modelData && k !== "media" && x >= b.x && x <= b.x + b.w && y >= b.y && y <= b.y + b.h;
                            }) ?? "";
                        }
                        onCanceled: clearDrag()
                        onReleased: mouse => {
                            const p = mapToItem(canvas, mouse.x, mouse.y);
                            if (canvas.contains(p) && Math.hypot(dx, dy) > 5) {
                                if (tile.modelData === "media")
                                    GlobalConfig.dashboard.cards.mediaLeft = p.x < canvas.width / 2;
                                else if (canvas.targetKey)
                                    root.swapCards(root.layoutState.order.indexOf(tile.modelData), root.layoutState.order.indexOf(canvas.targetKey));
                            }
                            clearDrag();
                        }
                    }
                }
            }
        }

        SectionHeader { text: root.cardNames[root.selectedCard] }
        StepperRow {
            first: true
            label: qsTr("Relative width (%)")
            from: 75
            to: 150
            stepSize: 5
            value: 100 + root.layoutState.sizes[root.selectedCard]
            enabled: root.selectedCard === "media" || Object.values(root.preview.boxes).filter(b => b !== root.preview.boxes.media && b.y === root.preview.boxes[root.selectedCard].y).length > 1
            onMoved: v => root.resizeCard("sizes", v - 100)
        }
        StepperRow {
            last: true
            label: qsTr("Extra height (px)")
            from: 0
            to: 100
            stepSize: 5
            value: root.layoutState.heights[root.selectedCard]
            onMoved: v => root.resizeCard("heights", v)
        }

        SectionHeader { text: qsTr("Visible cards") }

        ToggleRow {
            first: true
            text: qsTr("Profile card")
            checked: root.cards.profile
            enabled: !checked || root.visibleCards > 1
            onToggled: GlobalConfig.dashboard.cards.profile = checked
        }
        ToggleRow {
            text: qsTr("Weather card")
            checked: root.cards.weather
            enabled: !checked || root.visibleCards > 1
            onToggled: GlobalConfig.dashboard.cards.weather = checked
        }
        ToggleRow {
            text: qsTr("Clock card")
            checked: root.cards.clock
            enabled: !checked || root.visibleCards > 1
            onToggled: GlobalConfig.dashboard.cards.clock = checked
        }
        ToggleRow {
            text: qsTr("Calendar card")
            checked: root.cards.calendar
            enabled: !checked || root.visibleCards > 1
            onToggled: GlobalConfig.dashboard.cards.calendar = checked
        }
        ToggleRow {
            text: qsTr("System resources card")
            checked: root.cards.resources
            enabled: !checked || root.visibleCards > 1
            onToggled: GlobalConfig.dashboard.cards.resources = checked
        }
        ToggleRow {
            last: true
            text: qsTr("Player card")
            checked: root.cards.media
            enabled: !checked || root.visibleCards > 1
            onToggled: GlobalConfig.dashboard.cards.media = checked
        }

        SectionHeader {
            text: qsTr("Card layout")
        }

        ToggleRow {
            first: true
            text: qsTr("Player on the left")
            checked: root.cards.mediaLeft
            enabled: root.cards.media && root.visibleCards > 1
            onToggled: GlobalConfig.dashboard.cards.mediaLeft = checked
        }
        RowButton {
            text: qsTr("Reverse the top row")
            icon: "swap_horiz"
            disabled: !root.layoutState.order.slice(0, 2).every(k => root.cards[k])
            onClicked: root.swapCards(0, 1)
        }
        RowButton {
            text: qsTr("Reverse the bottom row")
            icon: "swap_horiz"
            disabled: root.layoutState.order.slice(2).filter(k => root.cards[k]).length < 2
            onClicked: root.swapCards(2, 4)
        }
        StepperRow {
            label: qsTr("Extra card area width (px)")
            value: root.cards.extraWidth
            from: 0
            to: 100
            stepSize: 10
            onMoved: v => GlobalConfig.dashboard.cards.extraWidth = v
        }
        RowButton {
            last: true
            text: qsTr("Restore default cards and layout")
            icon: "restart_alt"
            onClicked: GlobalConfig.dashboard.resetOption("cards")
        }

        SectionHeader {
            text: qsTr("Tabs")
        }

        ToggleRow {
            first: true
            text: qsTr("Dashboard")
            reset: ({ node: GlobalConfig.dashboard, setting: "showDashboard" })
            checked: Config.dashboard.showDashboard
            onToggled: GlobalConfig.dashboard.showDashboard = checked
        }

        ToggleRow {
            text: qsTr("Media")
            reset: ({ node: GlobalConfig.dashboard, setting: "showMedia" })
            checked: Config.dashboard.showMedia
            onToggled: GlobalConfig.dashboard.showMedia = checked
        }

        ToggleRow {
            text: qsTr("Performance")
            reset: ({ node: GlobalConfig.dashboard, setting: "showPerformance" })
            checked: Config.dashboard.showPerformance
            onToggled: GlobalConfig.dashboard.showPerformance = checked
        }

        ToggleRow {
            Layout.fillWidth: true
            text: qsTr("Weather")
            reset: ({ node: GlobalConfig.dashboard, setting: "showWeather" })
            checked: Config.dashboard.showWeather
            onToggled: GlobalConfig.dashboard.showWeather = checked
        }

        ToggleRow {
            Layout.fillWidth: true
            text: qsTr("Notes")
            reset: ({ node: GlobalConfig.dashboard, setting: "showNotes" })
            checked: Config.dashboard.showNotes
            onToggled: GlobalConfig.dashboard.showNotes = checked
        }

        ToggleRow {
            Layout.fillWidth: true
            text: qsTr("Terminal")
            reset: ({ node: GlobalConfig.dashboard, setting: "showTerminal" })
            checked: Config.dashboard.showTerminal
            onToggled: GlobalConfig.dashboard.showTerminal = checked
        }

        ToggleRow {
            Layout.fillWidth: true
            text: qsTr("Recolor media GIF")
            subtext: qsTr("Apply system theme colors to the media GIF")
            reset: ({ node: GlobalConfig.dashboard, setting: "colorizeMediaGif" })
            checked: Config.dashboard.colorizeMediaGif
            onToggled: GlobalConfig.dashboard.colorizeMediaGif = checked
        }

        ToggleRow {
            Layout.fillWidth: true
            text: qsTr("Use material shapes")
            subtext: qsTr("Replace the media GIF with audio-reactive material shapes")
            reset: ({ node: GlobalConfig.dashboard, setting: "useMediaShapes" })
            checked: Config.dashboard.useMediaShapes
            onToggled: GlobalConfig.dashboard.useMediaShapes = checked
        }

        ToggleRow {
            Layout.fillWidth: true
            text: qsTr("Ambient color mode")
            subtext: Colours.light ? qsTr("Ambient glow is unavailable in light mode") : qsTr("Ambient light glow in media tab")
            reset: ({ node: GlobalConfig.dashboard, setting: "ambientColor" })
            checked: Config.dashboard.ambientColor
            enabled: !Colours.light
            onToggled: GlobalConfig.dashboard.ambientColor = checked
        }

        StepperRow {
            last: true
            label: qsTr("Ambient glow opacity")
            reset: ({ node: GlobalConfig.dashboard, setting: "ambientOpacity" })
            value: Config.dashboard.ambientOpacity
            from: 0
            to: 1
            stepSize: 0.05
            enabled: Config.dashboard.ambientColor && !Colours.light
            opacity: enabled ? 1 : 0.5
            onMoved: v => GlobalConfig.dashboard.ambientOpacity = v
        }

        ToggleRow {
            Layout.fillWidth: true
            last: true
            text: qsTr("Welcome splash")
            visible: false
            subtext: qsTr("Show a welcome message on the dashboard")
            reset: ({ node: GlobalConfig.dashboard, setting: "showHyprlandSplash" })
            checked: Config.dashboard.showHyprlandSplash
            onToggled: GlobalConfig.dashboard.showHyprlandSplash = checked
        }

        SectionHeader {
            text: qsTr("Performance widgets")
        }

        ToggleRow {
            first: true
            text: qsTr("Battery")
            reset: ({ node: GlobalConfig.dashboard.performance, setting: "showBattery" })
            checked: Config.dashboard.performance.showBattery
            onToggled: GlobalConfig.dashboard.performance.showBattery = checked
        }

        ToggleRow {
            text: qsTr("GPU")
            reset: ({ node: GlobalConfig.dashboard.performance, setting: "showGpu" })
            checked: Config.dashboard.performance.showGpu
            onToggled: GlobalConfig.dashboard.performance.showGpu = checked
        }

        ToggleRow {
            text: qsTr("CPU")
            reset: ({ node: GlobalConfig.dashboard.performance, setting: "showCpu" })
            checked: Config.dashboard.performance.showCpu
            onToggled: GlobalConfig.dashboard.performance.showCpu = checked
        }

        ToggleRow {
            text: qsTr("Memory")
            reset: ({ node: GlobalConfig.dashboard.performance, setting: "showMemory" })
            checked: Config.dashboard.performance.showMemory
            onToggled: GlobalConfig.dashboard.performance.showMemory = checked
        }

        ToggleRow {
            text: qsTr("Storage")
            reset: ({ node: GlobalConfig.dashboard.performance, setting: "showStorage" })
            checked: Config.dashboard.performance.showStorage
            onToggled: GlobalConfig.dashboard.performance.showStorage = checked
        }

        ToggleRow {
            last: true
            text: qsTr("Network")
            reset: ({ node: GlobalConfig.dashboard.performance, setting: "showNetwork" })
            checked: Config.dashboard.performance.showNetwork
            onToggled: GlobalConfig.dashboard.performance.showNetwork = checked
        }

        SectionHeader {
            text: qsTr("Behavior")
        }

        StepperRow {
            first: true
            label: qsTr("Hover trigger depth")
            subtext: qsTr("Distance in from the screen edge that opens the dashboard")
            reset: ({ node: GlobalConfig.dashboard, setting: "hoverThickness" })
            value: Config.dashboard.hoverThickness
            from: 1
            to: 100
            stepSize: 1
            onMoved: v => GlobalConfig.dashboard.hoverThickness = v
        }

        StepperRow {
            label: qsTr("Hover trigger width")
            subtext: qsTr("How much of the top edge opens the dashboard, as a percentage of its width")
            reset: ({ node: GlobalConfig.dashboard, setting: "hoverWidth" })
            value: Config.dashboard.hoverWidth
            from: 10
            to: 100
            stepSize: 5
            onMoved: v => GlobalConfig.dashboard.hoverWidth = v
        }

        StepperRow {
            last: true
            label: qsTr("Drag threshold")
            subtext: qsTr("Pixels dragged before the dashboard opens")
            reset: ({ node: GlobalConfig.dashboard, setting: "dragThreshold" })
            value: Config.dashboard.dragThreshold
            from: 0
            to: 200
            stepSize: 5
            onMoved: v => GlobalConfig.dashboard.dragThreshold = v
        }

        SectionHeader {
            text: qsTr("Refresh")
        }

        StepperRow {
            first: true
            label: qsTr("Media refresh")
            subtext: qsTr("How often the media position updates (ms)")
            reset: ({ node: GlobalConfig.dashboard, setting: "mediaUpdateInterval" })
            value: GlobalConfig.dashboard.mediaUpdateInterval
            from: 100
            to: 2000
            stepSize: 50
            onMoved: v => GlobalConfig.dashboard.mediaUpdateInterval = v
        }

        StepperRow {
            last: true
            label: qsTr("System stats refresh")
            subtext: qsTr("CPU, memory and GPU update interval (seconds)")
            reset: ({ node: GlobalConfig.dashboard, setting: "resourceUpdateInterval" })
            value: GlobalConfig.dashboard.resourceUpdateInterval / 1000
            from: 0.5
            to: 10
            stepSize: 0.5
            onMoved: v => GlobalConfig.dashboard.resourceUpdateInterval = Math.round(v * 1000)
        }
    }
}
