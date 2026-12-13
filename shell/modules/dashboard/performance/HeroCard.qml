pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import M3Shapes
import Caelestia.Config
import qs.components
import qs.components.controls
import qs.services

StyledRect {
    id: root

    required property string icon
    required property string label
    required property string subLabel
    required property color accent
    required property real usage
    required property real temperature
    property real cardWidth: Tokens.sizes.dashboard.perfHeroCardWidth
    property bool showTopProcesses: false
    property var topProcesses: []

    property int usageBand: 0

    readonly property real coreHeight: Math.max(tempProg.implicitHeight + detailsRow.implicitHeight + Tokens.spacing.large, usageShape.implicitHeight + usageLabel.implicitHeight) + Tokens.padding.large * 2

    function bandFor(usage: real): int {
        const thresholds = [0.4, 0.8];
        let band = 0;
        while (band < thresholds.length && usage >= thresholds[band])
            ++band;
        return band;
    }

    onUsageChanged: {
        if (isNaN(root.usage))
            return;
        if (bandFor(root.usage) === root.usageBand) {
            usageBandTimer.stop();
            return;
        }
        usageBandTimer.restart();
    }

    color: Colours.tPalette.m3surfaceContainer
    radius: Tokens.rounding.extraLarge

    implicitWidth: root.cardWidth
    implicitHeight: coreHeight + (showTopProcesses ? processList.height + Tokens.spacing.small : 0)

    Timer {
        id: usageBandTimer

        interval: 2500
        onTriggered: root.usageBand = root.bandFor(root.usage)
    }

    CircularProgress {
        id: tempProg

        anchors.left: parent.left
        anchors.top: parent.top
        anchors.margins: Tokens.padding.large

        fgColour: root.accent

        spacing: Tokens.spacing.extraSmall
        strokeWidth: Tokens.padding.extraSmall
        implicitSize: Math.max(icon.implicitWidth, icon.implicitHeight) + Tokens.padding.medium * 2
        value: root.usage

        Behavior on clampedVal {
            Anim {}
        }

        MaterialIcon {
            id: icon

            anchors.centerIn: parent
            text: root.icon
            color: root.accent
            fontStyle: Tokens.font.icon.medium
        }
    }

    ColumnLayout {
        anchors.left: tempProg.right
        anchors.right: usageShape.left
        anchors.verticalCenter: tempProg.verticalCenter
        anchors.margins: Tokens.spacing.large
        spacing: Tokens.spacing.extraSmall

        StyledText {
            text: root.label
            font: Tokens.font.title.medium
            color: root.accent
        }

        StyledText {
            Layout.fillWidth: true
            text: root.subLabel
            font: Tokens.font.body.small
            color: Colours.palette.m3onSurfaceVariant
            elide: Text.ElideRight
        }
    }

    ColumnLayout {
        id: detailsRow

        anchors.left: parent.left
        anchors.bottom: root.showTopProcesses ? processList.top : parent.bottom
        anchors.margins: Tokens.padding.largeIncreased
        anchors.bottomMargin: root.showTopProcesses ? Tokens.spacing.medium : Tokens.padding.largeIncreased
        spacing: Tokens.spacing.extraSmall

        RowLayout {
            Layout.leftMargin: -Tokens.padding.extraSmall
            spacing: Tokens.spacing.extraSmall

            MaterialIcon {
                Layout.topMargin: Math.round(fontInfo.pointSize * 0.08)
                text: root.temperature > 90 ? "thermometer_alert" : "thermometer"
                color: root.temperature > 90 ? Colours.palette.m3error : root.accent
                fontStyle: Tokens.font.icon.medium
                fill: 1
            }

            StyledText {
                text: Units.formatSensorTemp(root.temperature)
                font: Tokens.font.body.builders.medium.build()
            }
        }

        StyledProgressBar {
            value: root.temperature / 100
            implicitHeight: Tokens.padding.small
            fgColour: root.accent
            indeterminate: isNaN(root.usage) || isNaN(root.temperature)
        }
    }

    MaterialShape {
        id: usageShape

        anchors.right: parent.right
        anchors.bottom: root.showTopProcesses ? processList.top : parent.bottom
        anchors.margins: Tokens.padding.medium
        anchors.bottomMargin: root.showTopProcesses ? Tokens.spacing.small : Tokens.padding.medium

        implicitSize: Tokens.sizes.dashboard.perfUsageShapeSize
        color: Colours.palette.m3secondaryContainer
        shape: {
            if (root.usage >= 0.8)
                return MaterialShape.SoftBurst;
            if (root.usage >= 0.4)
                return MaterialShape.Sunny;
            return MaterialShape.Cookie4Sided;
        }

        Behavior on color {
            CAnim {}
        }

        StyledText {
            id: usageLabel

            anchors.bottom: parent.top
            anchors.horizontalCenter: parent.horizontalCenter

            text: qsTr("Usage")
            color: Colours.palette.m3onSurfaceVariant
            font: Tokens.font.body.small
        }

        StyledText {
            anchors.centerIn: parent
            text: isNaN(root.usage) ? "...%" : Math.round(root.usage * 100) + "%"
            color: root.accent
            font: Tokens.font.headline.builders.small.width(50).build()
        }
    }

    ColumnLayout {
        id: processList

        anchors.left: parent.left
        anchors.right: parent.right
        anchors.bottom: parent.bottom
        anchors.leftMargin: Tokens.padding.large
        anchors.rightMargin: Tokens.padding.large
        anchors.bottomMargin: Tokens.padding.large
        spacing: Tokens.spacing.extraSmall
        visible: root.showTopProcesses
        height: heading.implicitHeight * 6 + spacing * 5

        StyledText {
            id: heading
            text: qsTr("Топ-5 по ЦП · 100% = 1 ядро")
            font: Tokens.font.body.small
            color: Colours.palette.m3onSurfaceVariant
        }

        StyledText {
            visible: !root.topProcesses.length
            Layout.fillHeight: true
            verticalAlignment: Text.AlignTop
            text: qsTr("Идёт замер…")
            font: Tokens.font.body.small
            color: Colours.palette.m3onSurfaceVariant
        }

        Repeater {
            model: root.topProcesses

            RowLayout {
                id: processRow
                required property var modelData

                Layout.fillWidth: true
                Layout.preferredWidth: 1
                spacing: Tokens.spacing.small

                StyledText {
                    Layout.fillWidth: true
                    text: `${processRow.modelData.name} · ${processRow.modelData.pid}`
                    font: Tokens.font.body.small
                    color: Colours.palette.m3onSurface
                    elide: Text.ElideRight
                }

                StyledText {
                    text: processRow.modelData.cpu.toFixed(1) + "%"
                    font: Tokens.font.body.small
                    color: root.accent
                }
            }
        }
    }
}
