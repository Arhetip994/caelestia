pragma ComponentBehavior: Bound

import QtQuick
import Caelestia.Config
import qs.services

Item {
    id: root

    property int columns: 5
    property int rows: 4
    property real dotSize: 3.5
    property real dotGap: 2.5
    property color accentColor: Colours.palette.m3primary
    property bool active: false

    // Subtle fallback phase when playing but Cava hasn't emitted non-zero samples yet
    property real phase: 0

    implicitWidth: Math.round(columns * dotSize + Math.max(0, columns - 1) * dotGap)
    implicitHeight: Math.round(rows * dotSize + Math.max(0, rows - 1) * dotGap)

    Timer {
        interval: 90
        repeat: true
        running: root.visible && root.active
        onTriggered: root.phase += 0.45
    }

    function levelForColumn(col: int): real {
        if (!root.active)
            return 0.08;
        const vals = Audio.cava?.values;
        if (vals && vals.length > 0) {
            const idx = Math.min(vals.length - 1, Math.floor((col + 0.5) * vals.length / Math.max(1, root.columns)));
            const v = Number(vals[idx]) || 0;
            if (v > 0.01)
                return Math.max(0.15, Math.min(1.0, v * 1.15));
        }
        // Smooth organic fallback wave if Cava is silent/unavailable
        const wave = 0.5 + 0.42 * Math.sin(root.phase + col * 1.15) * Math.cos(root.phase * 0.55 + col * 0.7);
        return Math.max(0.15, Math.min(0.95, wave));
    }

    Row {
        anchors.centerIn: parent
        spacing: root.dotGap

        Repeater {
            model: root.columns

            delegate: Column {
                id: colItem

                required property int index

                readonly property real level: root.levelForColumn(index)
                readonly property real litRows: level * root.rows

                spacing: root.dotGap

                Repeater {
                    model: root.rows

                    delegate: Rectangle {
                        required property int index

                        // Row 0 is top, row (rows - 1) is bottom
                        readonly property int fromBottom: root.rows - 1 - index
                        readonly property bool lit: fromBottom < Math.ceil(colItem.litRows)
                        readonly property real intensity: lit
                            ? Math.max(0.45, Math.min(1.0, colItem.litRows - fromBottom))
                            : 0.0

                        width: root.dotSize
                        height: root.dotSize
                        radius: width / 2
                        color: lit
                            ? Qt.rgba(root.accentColor.r, root.accentColor.g, root.accentColor.b, 0.35 + 0.65 * intensity)
                            : Qt.rgba(1, 1, 1, 0.14)

                        Behavior on color {
                            ColorAnimation { duration: 75 }
                        }
                    }
                }
            }
        }
    }
}
