pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Caelestia
import Caelestia.Config
import qs.services
import qs.modules.nexus.common

PageBase {
    id: root

    readonly property var displays: Screens.screens.map(screen => screen.name)

    title: qsTr("Fork Settings")
    isSubPage: true

    ColumnLayout {
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.top: parent.top
        width: root.cappedWidth
        spacing: Tokens.spacing.extraSmall / 2
        enabled: DesktopLayout.loaded

        SectionHeader {
            first: true
            text: qsTr("Desktop icons")
        }

        ToggleRow {
            first: true
            Layout.fillWidth: true
            text: qsTr("Compact rows")
            subtext: qsTr("Turn off to use the original Caelestia grid spacing on all displays")
            checked: DesktopLayout.compactRows
            onToggled: DesktopLayout.setCompactRows(checked)
        }

        ToggleRow {
            Layout.fillWidth: true
            text: qsTr("Round icon corners")
            checked: DesktopLayout.roundIcons
            onToggled: DesktopLayout.setRoundIcons(checked)
        }

        ToggleRow {
            Layout.fillWidth: true
            last: true
            text: qsTr("Show file thumbnails")
            checked: DesktopLayout.showPreviews
            onToggled: DesktopLayout.setShowPreviews(checked)
        }

        RowButton {
            Layout.fillWidth: true
            Layout.topMargin: Tokens.spacing.extraSmall / 2
            icon: "delete_sweep"
            text: qsTr("Remove all desktop areas")
            subtext: qsTr("Desktop icons will stay in place")
            enabled: Object.keys(DesktopLayout.fences).length > 0
            onClicked: clearAreasDialog.open()
        }

        NexusDialog {
            id: clearAreasDialog

            title: qsTr("Remove all desktop areas?")
            message: qsTr("This removes area frames from every display. Desktop icons stay in place.")
            confirmText: qsTr("Remove areas")
            destructive: true
            onConfirmed: DesktopLayout.setFences({})
        }

        SectionHeader {
            text: qsTr("Icon spacing")
        }

        SliderRow {
            first: true
            label: qsTr("Extra horizontal spacing")
            subtext: qsTr("Added to the current grid spacing")
            valueLabel: DesktopLayout.extraHorizontalSpacing + " px"
            value: DesktopLayout.extraHorizontalSpacing / 64
            onMoved: value => DesktopLayout.setExtraHorizontalSpacing(Math.round(value * 64))
        }

        SliderRow {
            last: true
            label: qsTr("Extra vertical spacing")
            subtext: qsTr("Added below each desktop row")
            valueLabel: DesktopLayout.extraVerticalSpacing + " px"
            value: DesktopLayout.extraVerticalSpacing / 64
            onMoved: value => DesktopLayout.setExtraVerticalSpacing(Math.round(value * 64))
        }

        SectionHeader {
            text: qsTr("Display for new desktop items")
        }

        RowButton {
            first: true
            last: root.displays.length === 0
            icon: "monitor"
            text: qsTr("First available display")
            subtext: DesktopLayout.preferredScreen && !root.displays.includes(DesktopLayout.preferredScreen)
                ? qsTr("Used until %1 reconnects").arg(DesktopLayout.preferredScreen)
                : qsTr("Existing items keep their display assignments")
            trailingIcon: DesktopLayout.preferredScreen === "" ? "check" : ""
            onClicked: DesktopLayout.setPreferredScreen("")
        }

        Repeater {
            model: root.displays
            delegate: RowButton {
                required property string modelData
                required property int index

                last: index === root.displays.length - 1
                icon: "monitor"
                text: modelData
                trailingIcon: DesktopLayout.preferredScreen === modelData ? "check" : ""
                onClicked: DesktopLayout.setPreferredScreen(modelData)
            }
        }

        SectionHeader {
            text: qsTr("Dynamic Island")
        }

        ToggleRow {
            first: true
            text: qsTr("Enable Dynamic Island")
            subtext: qsTr("Floating pill at the top edge with music, karaoke lyrics, timer, volume and recorder")
            checked: GlobalConfig.island.enabled
            onToggled: {
                GlobalConfig.island.enabled = checked;
                GlobalConfig.save();
            }
        }

        ToggleRow {
            text: qsTr("Show lyrics in collapsed pill")
            subtext: qsTr("Display the current synced lyric line inside the compact island while playing")
            enabled: GlobalConfig.island.enabled
            checked: GlobalConfig.island.showLyricsInPill
            onToggled: {
                GlobalConfig.island.showLyricsInPill = checked;
                GlobalConfig.save();
            }
        }

        ToggleRow {
            text: qsTr("Adaptive color from album cover")
            subtext: qsTr("Tint the island border, equalizer and scrubber to match the playing track")
            enabled: GlobalConfig.island.enabled
            checked: GlobalConfig.island.adaptiveColor
            onToggled: {
                GlobalConfig.island.adaptiveColor = checked;
                GlobalConfig.save();
            }
        }

        ToggleRow {
            text: qsTr("Bass Cat mascot")
            subtext: qsTr("Animated cat in the collapsed pill that nods to the beat and sleeps on pause")
            enabled: GlobalConfig.island.enabled
            checked: GlobalConfig.island.bassCat
            onToggled: {
                GlobalConfig.island.bassCat = checked;
                GlobalConfig.save();
            }
        }

        StepperRow {
            label: qsTr("Auto-collapse delay (sec)")
            subtext: qsTr("Collapse expanded island after pointer leaves (0 = disabled)")
            enabled: GlobalConfig.island.enabled
            reset: ({ node: GlobalConfig.island, setting: "autoCollapseSeconds" })
            value: GlobalConfig.island.autoCollapseSeconds
            from: 0
            to: 30
            stepSize: 1
            onMoved: v => {
                GlobalConfig.island.autoCollapseSeconds = Math.round(v);
                GlobalConfig.save();
            }
        }

        StepperRow {
            label: qsTr("Top offset")
            subtext: qsTr("Distance in pixels from the top edge of the monitor")
            enabled: GlobalConfig.island.enabled
            reset: ({ node: GlobalConfig.island, setting: "topMargin" })
            value: GlobalConfig.island.topMargin
            from: 0
            to: 80
            stepSize: 2
            onMoved: v => {
                GlobalConfig.island.topMargin = Math.round(v);
                GlobalConfig.save();
            }
        }

        StepperRow {
            label: qsTr("Island scale")
            subtext: qsTr("Size multiplier for the Dynamic Island")
            enabled: GlobalConfig.island.enabled
            reset: ({ node: GlobalConfig.island, setting: "scale" })
            value: GlobalConfig.island.scale
            from: 0.75
            to: 1.4
            stepSize: 0.05
            onMoved: v => {
                GlobalConfig.island.scale = Math.round(v * 100) / 100;
                GlobalConfig.save();
            }
        }

        ToggleRow {
            text: qsTr("Hide in fullscreen")
            subtext: qsTr("Automatically hide the island when a fullscreen window is active on its monitor")
            enabled: GlobalConfig.island.enabled
            checked: GlobalConfig.island.hideInFullscreen
            onToggled: {
                GlobalConfig.island.hideInFullscreen = checked;
                GlobalConfig.save();
            }
        }

        ToggleRow {
            last: true
            text: qsTr("Hide in Game Mode")
            subtext: qsTr("Hide the island automatically while Game Mode is active")
            enabled: GlobalConfig.island.enabled
            checked: GlobalConfig.island.hideInGameMode
            onToggled: {
                GlobalConfig.island.hideInGameMode = checked;
                GlobalConfig.save();
            }
        }

        SectionHeader {
            text: qsTr("Dynamic Island monitor")
        }

        RowButton {
            first: true
            last: root.displays.length === 0
            icon: "monitor"
            text: qsTr("Follow active monitor")
            trailingIcon: (!GlobalConfig.island.screen || GlobalConfig.island.screen === "active") ? "check" : ""
            onClicked: {
                GlobalConfig.island.screen = "active";
                GlobalConfig.save();
            }
        }

        Repeater {
            model: root.displays
            delegate: RowButton {
                required property string modelData
                required property int index

                last: index === root.displays.length - 1
                icon: "monitor"
                text: modelData
                trailingIcon: GlobalConfig.island.screen === modelData ? "check" : ""
                onClicked: {
                    GlobalConfig.island.screen = modelData;
                    GlobalConfig.save();
                }
            }
        }

        RowButton {
            Layout.topMargin: Tokens.spacing.medium
            first: true
            last: true
            icon: "restart_alt"
            text: qsTr("Restore fork defaults")
            subtext: qsTr("Use compact rows, rounded icons, thumbnails and DP-3 when available")
            onClicked: {
                DesktopLayout.setCompactRows(true);
                DesktopLayout.setExtraHorizontalSpacing(0);
                DesktopLayout.setExtraVerticalSpacing(0);
                DesktopLayout.setRoundIcons(true);
                DesktopLayout.setShowPreviews(true);
                DesktopLayout.setPreferredScreen("DP-3");
            }
        }
    }
}
