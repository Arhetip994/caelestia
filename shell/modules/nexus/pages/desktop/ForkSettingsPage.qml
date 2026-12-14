pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Caelestia
import Caelestia.Config
import qs.services
import qs.modules.nexus.common

PageBase {
    id: root

    title: qsTr("Fork Settings")
    isSubPage: true

    readonly property var displays: Screens.screens.map(screen => screen.name)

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
                DesktopLayout.setRoundIcons(true);
                DesktopLayout.setShowPreviews(true);
                DesktopLayout.setPreferredScreen("DP-3");
            }
        }
    }
}
