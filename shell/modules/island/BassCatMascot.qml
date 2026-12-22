pragma ComponentBehavior: Bound

import QtQuick
import Caelestia.Config
import qs.services

// Minimalist animated "Bass Cat" mascot inspired by mihailkotovski/DynamicIsland:
// nods to the bass when music is playing and curls up with sleeping eyes when paused.
Item {
    id: root

    property bool playing: false
    property color accentColor: Colours.palette.m3primary
    property real uiScale: 1.0

    property real beatPhase: 0
    property real zzzPhase: 0

    readonly property real bassLevel: {
        if (!playing)
            return 0;
        const vals = Audio.cava?.values;
        if (vals && vals.length >= 2) {
            const b = ((Number(vals[0]) || 0) + (Number(vals[1]) || 0)) * 0.5;
            if (b > 0.02)
                return Math.min(1.0, b * 1.4);
        }
        return 0.45 + 0.45 * Math.abs(Math.sin(beatPhase));
    }

    implicitWidth: Math.round(30 * uiScale)
    implicitHeight: Math.round(24 * uiScale)

    Timer {
        interval: 85
        repeat: true
        running: root.visible && root.playing
        onTriggered: {
            root.beatPhase += 0.42;
            catCanvas.requestPaint();
        }
    }

    Timer {
        interval: 260
        repeat: true
        running: root.visible && !root.playing
        onTriggered: {
            root.zzzPhase = (root.zzzPhase + 0.18) % 1.0;
            catCanvas.requestPaint();
        }
    }

    onPlayingChanged: catCanvas.requestPaint()
    onAccentColorChanged: catCanvas.requestPaint()

    Canvas {
        id: catCanvas

        anchors.fill: parent
        antialiasing: true

        onPaint: {
            const ctx = getContext("2d");
            const w = width;
            const h = height;
            ctx.clearRect(0, 0, w, h);

            const s = root.uiScale;
            const bobY = root.playing ? Math.round(root.bassLevel * 2.4 * s) : Math.round(1.2 * s);
            const cx = w * 0.46;
            const cy = h * 0.56 + bobY;
            const rx = 8.5 * s;
            const ry = 7.2 * s;

            // Headphone band (accent)
            ctx.strokeStyle = root.accentColor.toString();
            ctx.lineWidth = Math.max(1.4, 1.8 * s);
            ctx.beginPath();
            ctx.arc(cx, cy - 1.0 * s, rx + 2.0 * s, Math.PI * 1.08, Math.PI * 1.92);
            ctx.stroke();

            // Left & right pointy cat ears
            ctx.fillStyle = "#e8ecef";
            ctx.beginPath();
            ctx.moveTo(cx - rx * 0.82, cy - ry * 0.35);
            ctx.lineTo(cx - rx * 0.65, cy - ry * 1.38);
            ctx.lineTo(cx - rx * 0.12, cy - ry * 0.82);
            ctx.closePath();
            ctx.fill();

            ctx.beginPath();
            ctx.moveTo(cx + rx * 0.82, cy - ry * 0.35);
            ctx.lineTo(cx + rx * 0.65, cy - ry * 1.38);
            ctx.lineTo(cx + rx * 0.12, cy - ry * 0.82);
            ctx.closePath();
            ctx.fill();

            // Cat head
            ctx.beginPath();
            ctx.ellipse(cx - rx, cy - ry, rx * 2, ry * 2);
            ctx.fill();

            // Headphone earcups (accent)
            ctx.fillStyle = root.accentColor.toString();
            ctx.beginPath();
            ctx.roundedRect(cx - rx - 2.6 * s, cy - 3.2 * s, 3.0 * s, 6.4 * s, 1.5 * s, 1.5 * s);
            ctx.fill();
            ctx.beginPath();
            ctx.roundedRect(cx + rx - 0.4 * s, cy - 3.2 * s, 3.0 * s, 6.4 * s, 1.5 * s, 1.5 * s);
            ctx.fill();

            // Eyes
            ctx.fillStyle = "#0b0d12";
            ctx.strokeStyle = "#0b0d12";
            ctx.lineWidth = Math.max(1.2, 1.4 * s);
            if (root.playing) {
                // Happy bright eyes
                ctx.beginPath();
                ctx.arc(cx - 3.1 * s, cy - 0.5 * s, 1.45 * s, 0, Math.PI * 2);
                ctx.arc(cx + 3.1 * s, cy - 0.5 * s, 1.45 * s, 0, Math.PI * 2);
                ctx.fill();
            } else {
                // Sleeping closed eyes
                ctx.beginPath();
                ctx.arc(cx - 3.1 * s, cy - 0.2 * s, 1.9 * s, 0.15 * Math.PI, 0.85 * Math.PI);
                ctx.stroke();
                ctx.beginPath();
                ctx.arc(cx + 3.1 * s, cy - 0.2 * s, 1.9 * s, 0.15 * Math.PI, 0.85 * Math.PI);
                ctx.stroke();

                // Tiny floating 'z'
                ctx.fillStyle = Qt.alpha(root.accentColor, 0.9 - root.zzzPhase * 0.6).toString();
                ctx.font = "bold " + Math.max(7, Math.round(8 * s)) + "px sans-serif";
                ctx.fillText("z", cx + rx + 2.2 * s, cy - 2.0 * s - root.zzzPhase * 6.0 * s);
            }

            // Tiny nose
            ctx.fillStyle = root.accentColor.toString();
            ctx.beginPath();
            ctx.arc(cx, cy + 1.8 * s, 1.0 * s, 0, Math.PI * 2);
            ctx.fill();
        }
    }
}
