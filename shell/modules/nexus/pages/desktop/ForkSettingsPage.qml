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
