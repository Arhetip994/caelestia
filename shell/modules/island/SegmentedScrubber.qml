pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Caelestia.Config
import qs.components
import qs.services

RowLayout {
    id: root

    property real position: 0
    property real duration: 0
    property bool canSeek: false
    property real uiScale: 1.0
    property color accentColor: Colours.palette.m3primary

    signal seekRequested(seconds: real)

    readonly property real progress: duration > 0 ? Math.max(0, Math.min(1, position / duration)) : 0

    // Deterministic Morse/waveform-like segment weights inspired by mihailkotovski/DynamicIsland
    readonly property var segmentWeights: [
        1.4, 0.7, 0.7, 1.8, 0.7, 1.3, 0.7, 0.7,
        2.1, 0.7, 1.1, 0.7, 0.7, 1.6, 0.7, 0.7,
        2.3, 0.7, 1.2, 0.7, 1.5, 0.7, 0.7, 1.4
    ]

    function formatTime(sec: real): string {
        const s = Math.max(0, Math.floor(sec));
        const m = Math.floor(s / 60);
        const r = s % 60;
        return m + ":" + (r < 10 ? "0" + r : "" + r);
    }

    spacing: Math.round(10 * uiScale)

    StyledText {
        text: root.formatTime(root.position)
        color: Qt.rgba(1, 1, 1, 0.62)
        font.pixelSize: Math.round(11 * root.uiScale)
        font.weight: Font.Medium
    }

    Item {
        id: trackArea

        Layout.fillWidth: true
        Layout.preferredHeight: Math.round(18 * root.uiScale)

        RowLayout {
            anchors.fill: parent
            spacing: Math.max(2, Math.round(3 * root.uiScale))

            Repeater {
                model: root.segmentWeights

                delegate: Rectangle {
                    required property real modelData
                    required property int index

                    readonly property real segStart: index / root.segmentWeights.length
                    readonly property real segEnd: (index + 1) / root.segmentWeights.length
                    readonly property bool isPlayed: root.progress >= segEnd
                    readonly property bool isHead: root.progress >= segStart && root.progress < segEnd

                    Layout.fillWidth: true
                    Layout.preferredWidth: modelData * 10
                    Layout.preferredHeight: Math.round((isHead ? 6 : 4) * root.uiScale)
                    Layout.alignment: Qt.AlignVCenter
                    radius: height / 2
                    color: isHead
                        ? root.accentColor
                        : (isPlayed ? Qt.rgba(1, 1, 1, 0.88) : Qt.rgba(1, 1, 1, 0.20))

                    Behavior on color { ColorAnimation { duration: 120 } }
                    Behavior on Layout.preferredHeight { NumberAnimation { duration: 120 } }
                }
            }
        }

        MouseArea {
            anchors.fill: parent
            cursorShape: root.canSeek ? Qt.PointingHandCursor : Qt.ArrowCursor

            function seekAt(mx: real): void {
                if (!root.canSeek || root.duration <= 0)
                    return;
                const frac = Math.max(0, Math.min(1, mx / Math.max(1, width)));
                root.seekRequested(frac * root.duration);
            }

            onPressed: mouse => seekAt(mouse.x)
            onPositionChanged: mouse => {
                if (pressed)
                    seekAt(mouse.x);
            }
        }
    }

    StyledText {
        text: root.duration > 0 ? ("-" + root.formatTime(Math.max(0, root.duration - root.position))) : "0:00"
        color: Qt.rgba(1, 1, 1, 0.62)
        font.pixelSize: Math.round(11 * root.uiScale)
        font.weight: Font.Medium
    }
}
