pragma ComponentBehavior: Bound

import QtQuick
import qs.components

// Smoothly cross-fades on text change, exposes exact content width for dynamic pill sizing,
// and gently scrolls horizontally only if a line exceeds the pill's maximum width.
Item {
    id: root

    property string text: ""
    property color color: "#ffffff"
    property real pixelSize: 12.5
    property int fontWeight: Font.DemiBold
    property bool active: true

    property string _shownText: ""

    readonly property real desiredWidth: Math.ceil(measureTarget.advanceWidth)

    clip: true
    implicitHeight: Math.max(16, measureShown.height)

    onTextChanged: {
        if (text === _shownText)
            return;
        if (_shownText === "") {
            _shownText = text;
            slideInAnim.restart();
            return;
        }
        swapAnim.restart();
    }

    Component.onCompleted: _shownText = text

    TextMetrics {
        id: measureTarget
        text: root.text
        font.pixelSize: root.pixelSize
        font.weight: root.fontWeight
    }

    TextMetrics {
        id: measureShown
        text: root._shownText
        font.pixelSize: root.pixelSize
        font.weight: root.fontWeight
    }

    readonly property bool overflows: label.implicitWidth > root.width + 3
    readonly property real travelDistance: Math.max(0, label.implicitWidth - root.width + 14)

    SequentialAnimation {
        id: swapAnim

        ParallelAnimation {
            NumberAnimation { target: labelWrap; property: "opacity"; to: 0; duration: 150; easing.type: Easing.InOutQuad }
            NumberAnimation { target: labelWrap; property: "y"; to: -4; duration: 150; easing.type: Easing.InOutQuad }
        }
        ScriptAction {
            script: {
                marqueeAnim.stop();
                label.x = 0;
                root._shownText = root.text;
                labelWrap.y = 5;
            }
        }
        ParallelAnimation {
            NumberAnimation { target: labelWrap; property: "opacity"; to: 1; duration: 280; easing.type: Easing.OutQuint }
            NumberAnimation { target: labelWrap; property: "y"; to: 0; duration: 280; easing.type: Easing.OutQuint }
        }
        ScriptAction {
            script: {
                if (root.active && root.overflows)
                    marqueeAnim.restart();
            }
        }
    }

    ParallelAnimation {
        id: slideInAnim

        NumberAnimation { target: labelWrap; property: "opacity"; from: 0; to: 1; duration: 280; easing.type: Easing.OutQuint }
        NumberAnimation { target: labelWrap; property: "y"; from: 5; to: 0; duration: 280; easing.type: Easing.OutQuint }
    }

    SequentialAnimation {
        id: marqueeAnim

        running: root.visible && root.active && root.overflows && !swapAnim.running
        loops: Animation.Infinite

        PauseAnimation { duration: 700 }
        NumberAnimation {
            target: label
            property: "x"
            from: 0
            to: -root.travelDistance
            duration: Math.max(2000, Math.round(root.travelDistance * 24))
            easing.type: Easing.InOutSine
        }
        PauseAnimation { duration: 900 }
        NumberAnimation {
            target: label
            property: "x"
            to: 0
            duration: 650
            easing.type: Easing.OutCubic
        }
    }

    onOverflowsChanged: {
        if (!overflows) {
            marqueeAnim.stop();
            label.x = 0;
        }
    }

    Item {
        id: labelWrap

        width: parent.width
        height: parent.height
        y: 0

        StyledText {
            id: label

            anchors.verticalCenter: parent.verticalCenter
            width: root.overflows ? implicitWidth : parent.width
            horizontalAlignment: root.overflows ? Text.AlignLeft : Text.AlignHCenter
            text: root._shownText
            color: root.color
            font.pixelSize: root.pixelSize
            font.weight: root.fontWeight
        }
    }
}
