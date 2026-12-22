pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Caelestia.Config
import Caelestia.Services
import qs.components
import qs.services

ColumnLayout {
    id: root

    property real uiScale: 1.0
    property color accentColor: Colours.palette.m3primary

    signal backRequested()
    signal closeRequested()

    readonly property var nextHours: {
        const list = Weather.hourlyForecast;
        if (!list || list.length === 0)
            return [];
        return list.slice(0, 5);
    }

    spacing: Math.round(12 * uiScale)

    // Header
    RowLayout {
        Layout.fillWidth: true
        spacing: 8

        Rectangle {
            Layout.preferredWidth: Math.round(28 * root.uiScale)
            Layout.preferredHeight: Layout.preferredWidth
            radius: Layout.preferredWidth / 2
            color: backMa.containsMouse ? Qt.rgba(1, 1, 1, 0.16) : Qt.rgba(1, 1, 1, 0.08)

            MaterialIcon {
                anchors.centerIn: parent
                text: "arrow_back"
                color: "#ffffff"
                fontStyle: Tokens.font.icon.small
                fontScale: 0.9 * root.uiScale
            }

            MouseArea {
                id: backMa
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: root.backRequested()
            }
        }

        StyledText {
            Layout.fillWidth: true
            elide: Text.ElideRight
            text: Weather.city || qsTr("Weather")
            color: "#ffffff"
            font.pixelSize: Math.round(14 * root.uiScale)
            font.weight: Font.Bold
        }

        MaterialIcon {
            text: "close"
            color: Qt.rgba(1, 1, 1, 0.55)
            fontStyle: Tokens.font.icon.small
            fontScale: 0.9 * root.uiScale

            MouseArea {
                anchors.fill: parent
                cursorShape: Qt.PointingHandCursor
                onClicked: root.closeRequested()
            }
        }
    }

    // Current weather hero
    RowLayout {
        Layout.fillWidth: true
        spacing: Math.round(12 * root.uiScale)

        MaterialIcon {
            text: Weather.icon || "cloud"
            color: root.accentColor
            fontStyle: Tokens.font.icon.large
            fontScale: 1.45 * root.uiScale
        }

        ColumnLayout {
            Layout.fillWidth: true
            spacing: 2

            RowLayout {
                spacing: Math.round(8 * root.uiScale)

                StyledText {
                    text: Weather.temp || "--"
                    color: "#ffffff"
                    font.pixelSize: Math.round(26 * root.uiScale)
                    font.weight: Font.Bold
                }

                StyledText {
                    text: Weather.feelsLike ? qsTr("Feels %1").arg(Weather.feelsLike) : ""
                    color: Qt.rgba(1, 1, 1, 0.52)
                    font.pixelSize: Math.round(11.5 * root.uiScale)
                }
            }

            StyledText {
                Layout.fillWidth: true
                elide: Text.ElideRight
                text: Weather.description || ""
                color: Qt.rgba(1, 1, 1, 0.72)
                font.pixelSize: Math.round(12 * root.uiScale)
            }
        }

        ColumnLayout {
            spacing: 2

            StyledText {
                Layout.alignment: Qt.AlignRight
                text: Weather.humidity + "%"
                color: Qt.rgba(1, 1, 1, 0.75)
                font.pixelSize: Math.round(11.5 * root.uiScale)
                font.weight: Font.Medium
            }

            StyledText {
                Layout.alignment: Qt.AlignRight
                text: Math.round(Weather.windSpeed) + " km/h"
                color: Qt.rgba(1, 1, 1, 0.55)
                font.pixelSize: Math.round(11 * root.uiScale)
            }
        }
    }

    // 5-hour forecast strip
    RowLayout {
        visible: root.nextHours.length > 0
        Layout.fillWidth: true
        spacing: Math.round(6 * root.uiScale)

        Repeater {
            model: root.nextHours

            delegate: Rectangle {
                required property var modelData

                Layout.fillWidth: true
                Layout.preferredHeight: Math.round(74 * root.uiScale)
                radius: Math.round(14 * root.uiScale)
                color: Qt.rgba(1, 1, 1, 0.055)

                ColumnLayout {
                    anchors.centerIn: parent
                    spacing: Math.round(3 * root.uiScale)

                    StyledText {
                        Layout.alignment: Qt.AlignHCenter
                        text: {
                            const h = Number(modelData.hour) || 0;
                            return (h < 10 ? "0" + h : "" + h) + ":00";
                        }
                        color: Qt.rgba(1, 1, 1, 0.55)
                        font.pixelSize: Math.round(10.5 * root.uiScale)
                    }

                    MaterialIcon {
                        Layout.alignment: Qt.AlignHCenter
                        text: modelData.icon || "cloud"
                        color: root.accentColor
                        fontStyle: Tokens.font.icon.small
                        fontScale: 0.95 * root.uiScale
                    }

                    StyledText {
                        Layout.alignment: Qt.AlignHCenter
                        text: (Number(modelData.tempC) > 0 ? "+" : "") + modelData.tempC + "°"
                        color: "#ffffff"
                        font.pixelSize: Math.round(12 * root.uiScale)
                        font.weight: Font.Bold
                    }
                }
            }
        }
    }
}
