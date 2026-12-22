pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Quickshell.Services.Pipewire
import Caelestia.Config
import qs.components
import qs.services

ColumnLayout {
    id: root

    property real uiScale: 1.0
    property color accentColor: Colours.palette.m3primary

    signal backRequested()
    signal closeRequested()

    spacing: Math.round(10 * uiScale)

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
            text: qsTr("Audio Mixer")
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

    // 1-click Audio Output switcher chips (Headphones / Speakers / Monitor)
    ListView {
        visible: Audio.sinks.length > 1
        Layout.fillWidth: true
        Layout.preferredHeight: Math.round(32 * root.uiScale)
        orientation: ListView.Horizontal
        spacing: Math.round(6 * root.uiScale)
        clip: true
        boundsBehavior: Flickable.StopAtBounds
        model: Audio.sinks

        delegate: Rectangle {
            id: sinkChip

            required property PwNode modelData

            readonly property bool isCurrent: modelData === Audio.sink
            readonly property string label: Audio.getNodeDisplayName(modelData)

            height: Math.round(30 * root.uiScale)
            width: Math.min(Math.round(165 * root.uiScale), chipRow.implicitWidth + Math.round(18 * root.uiScale))
            radius: height / 2
            color: isCurrent
                ? root.accentColor
                : (chipMa.containsMouse ? Qt.rgba(1, 1, 1, 0.14) : Qt.rgba(1, 1, 1, 0.07))

            Behavior on color { ColorAnimation { duration: 140 } }

            RowLayout {
                id: chipRow

                anchors.centerIn: parent
                width: Math.min(implicitWidth, sinkChip.width - Math.round(14 * root.uiScale))
                spacing: Math.round(5 * root.uiScale)

                MaterialIcon {
                    text: /head|ear|buds|arctis|hyperx|logitech|razer/i.test(sinkChip.label) ? "headphones" : "speaker"
                    color: sinkChip.isCurrent ? Colours.palette.m3onPrimary : Qt.rgba(1, 1, 1, 0.78)
                    fontStyle: Tokens.font.icon.small
                    fontScale: 0.8 * root.uiScale
                }

                StyledText {
                    Layout.fillWidth: true
                    elide: Text.ElideRight
                    text: sinkChip.label
                    color: sinkChip.isCurrent ? Colours.palette.m3onPrimary : "#ffffff"
                    font.pixelSize: Math.round(11 * root.uiScale)
                    font.weight: sinkChip.isCurrent ? Font.Bold : Font.Medium
                }
            }

            MouseArea {
                id: chipMa

                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: Audio.setAudioSink(sinkChip.modelData)
            }
        }
    }

    // Master Volume row
    Rectangle {
        Layout.fillWidth: true
        Layout.preferredHeight: Math.round(44 * root.uiScale)
        radius: Math.round(14 * root.uiScale)
        color: Qt.rgba(1, 1, 1, 0.06)

        RowLayout {
            anchors.fill: parent
            anchors.leftMargin: Math.round(10 * root.uiScale)
            anchors.rightMargin: Math.round(12 * root.uiScale)
            spacing: Math.round(10 * root.uiScale)

            Rectangle {
                Layout.preferredWidth: Math.round(28 * root.uiScale)
                Layout.preferredHeight: Layout.preferredWidth
                radius: Layout.preferredWidth / 2
                color: Audio.muted ? Qt.alpha(Colours.palette.m3error, 0.22) : Qt.alpha(root.accentColor, 0.18)

                MaterialIcon {
                    anchors.centerIn: parent
                    text: Audio.muted || Audio.volume <= 0.001 ? "volume_off" : "volume_up"
                    color: Audio.muted ? Colours.palette.m3error : root.accentColor
                    fontStyle: Tokens.font.icon.small
                    fontScale: 0.9 * root.uiScale
                }

                MouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    onClicked: {
                        if (Audio.sink?.audio)
                            Audio.sink.audio.muted = !Audio.sink.audio.muted;
                    }
                }
            }

            ColumnLayout {
                Layout.fillWidth: true
                spacing: 4

                RowLayout {
                    Layout.fillWidth: true

                    StyledText {
                        Layout.fillWidth: true
                        elide: Text.ElideRight
                        text: qsTr("Master")
                        color: "#ffffff"
                        font.pixelSize: Math.round(12 * root.uiScale)
                        font.weight: Font.DemiBold
                    }

                    StyledText {
                        text: Math.round(Audio.volume * 100) + "%"
                        color: Qt.rgba(1, 1, 1, 0.72)
                        font.pixelSize: Math.round(11 * root.uiScale)
                        font.weight: Font.Bold
                    }
                }

                Item {
                    Layout.fillWidth: true
                    Layout.preferredHeight: Math.round(10 * root.uiScale)

                    Rectangle {
                        anchors.verticalCenter: parent.verticalCenter
                        width: parent.width
                        height: Math.round(5 * root.uiScale)
                        radius: height / 2
                        color: Qt.rgba(1, 1, 1, 0.16)

                        Rectangle {
                            width: Math.max(0, Math.min(parent.width, parent.width * Audio.volume))
                            height: parent.height
                            radius: height / 2
                            color: Audio.muted ? Qt.rgba(1, 1, 1, 0.35) : root.accentColor
                        }
                    }

                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor

                        function applyX(mx: real): void {
                            Audio.setVolume(Math.max(0, Math.min(1, mx / Math.max(1, width))));
                        }

                        onPressed: mouse => applyX(mouse.x)
                        onPositionChanged: mouse => { if (pressed) applyX(mouse.x); }
                        onWheel: wheel => {
                            if (wheel.angleDelta.y > 0)
                                Audio.incrementVolume(0.05);
                            else if (wheel.angleDelta.y < 0)
                                Audio.decrementVolume(0.05);
                        }
                    }
                }
            }
        }
    }

    // Per-app audio streams
    Item {
        Layout.fillWidth: true
        Layout.fillHeight: true
        clip: true

        ListView {
            id: streamsList

            anchors.fill: parent
            clip: true
            boundsBehavior: Flickable.StopAtBounds
            spacing: Math.round(6 * root.uiScale)
            model: Audio.appStreams

            delegate: Rectangle {
                id: appRow

                required property PwNode modelData

                readonly property var nodeAudio: modelData?.audio ?? null
                readonly property real vol: nodeAudio ? Math.max(0, Math.min(1, nodeAudio.volume)) : 0
                readonly property bool isMuted: Boolean(nodeAudio?.muted)
                readonly property string appName: {
                    const p = modelData?.properties;
                    return (p && (p["application.name"] || p["node.description"] || p["node.name"])) || modelData?.description || modelData?.name || qsTr("App");
                }

                width: streamsList.width
                height: Math.round(44 * root.uiScale)
                radius: Math.round(13 * root.uiScale)
                color: Qt.rgba(1, 1, 1, 0.045)

                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: Math.round(10 * root.uiScale)
                    anchors.rightMargin: Math.round(12 * root.uiScale)
                    spacing: Math.round(10 * root.uiScale)

                    Rectangle {
                        Layout.preferredWidth: Math.round(28 * root.uiScale)
                        Layout.preferredHeight: Layout.preferredWidth
                        radius: Layout.preferredWidth / 2
                        color: appRow.isMuted ? Qt.alpha(Colours.palette.m3error, 0.22) : Qt.rgba(1, 1, 1, 0.09)

                        MaterialIcon {
                            anchors.centerIn: parent
                            text: appRow.isMuted ? "volume_off" : "music_note"
                            color: appRow.isMuted ? Colours.palette.m3error : Qt.rgba(1, 1, 1, 0.85)
                            fontStyle: Tokens.font.icon.small
                            fontScale: 0.85 * root.uiScale
                        }

                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                if (appRow.nodeAudio)
                                    appRow.nodeAudio.muted = !appRow.nodeAudio.muted;
                            }
                        }
                    }

                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: 4

                        RowLayout {
                            Layout.fillWidth: true

                            StyledText {
                                Layout.fillWidth: true
                                elide: Text.ElideRight
                                text: appRow.appName
                                color: "#ffffff"
                                font.pixelSize: Math.round(12 * root.uiScale)
                                font.weight: Font.Medium
                            }

                            StyledText {
                                text: Math.round(appRow.vol * 100) + "%"
                                color: Qt.rgba(1, 1, 1, 0.65)
                                font.pixelSize: Math.round(11 * root.uiScale)
                                font.weight: Font.DemiBold
                            }
                        }

                        Item {
                            Layout.fillWidth: true
                            Layout.preferredHeight: Math.round(10 * root.uiScale)

                            Rectangle {
                                anchors.verticalCenter: parent.verticalCenter
                                width: parent.width
                                height: Math.round(4.5 * root.uiScale)
                                radius: height / 2
                                color: Qt.rgba(1, 1, 1, 0.14)

                                Rectangle {
                                    width: Math.max(0, Math.min(parent.width, parent.width * appRow.vol))
                                    height: parent.height
                                    radius: height / 2
                                    color: appRow.isMuted ? Qt.rgba(1, 1, 1, 0.3) : "#ffffff"
                                }
                            }

                            MouseArea {
                                anchors.fill: parent
                                cursorShape: Qt.PointingHandCursor

                                function applyX(mx: real): void {
                                    if (appRow.nodeAudio)
                                        appRow.nodeAudio.volume = Math.max(0, Math.min(1, mx / Math.max(1, width)));
                                }

                                onPressed: mouse => applyX(mouse.x)
                                onPositionChanged: mouse => { if (pressed) applyX(mouse.x); }
                                onWheel: wheel => {
                                    if (!appRow.nodeAudio)
                                        return;
                                    const step = wheel.angleDelta.y > 0 ? 0.05 : -0.05;
                                    appRow.nodeAudio.volume = Math.max(0, Math.min(1, appRow.nodeAudio.volume + step));
                                }
                            }
                        }
                    }
                }
            }
        }

        StyledText {
            anchors.centerIn: parent
            visible: Audio.appStreams.length === 0
            text: qsTr("No active app streams")
            color: Qt.rgba(1, 1, 1, 0.45)
            font.pixelSize: Math.round(12 * root.uiScale)
        }
    }
}
