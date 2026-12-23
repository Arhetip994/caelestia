pragma ComponentBehavior: Bound

import QtQuick
import Caelestia.Config
import qs.services

// Animated vector renderer for the 4 Desktop Companion models:
// "gemini" (Gemini Sparkle Star), "antigravity" (Levitating Orbital Emblem),
// "cat" (Cyber Cat with headphones), and "orb" (Plasma AI Core).
Item {
    id: root

    property string modelId: "antigravity"
    property string mood: "normal" // "normal" | "happy" | "love" | "excited" | "thinking" | "surprised" | "curious" | "sleepy" | "music" | "grumpy" | "listening" | "focus"
    property bool playing: false
    property bool walking: false
    property real facingDir: 0.0 // -1 left, 0 center, +1 right
    property real audioLevel: 0.0
    property real cpuLevel: 0.1
    property bool hovered: false
    property bool happy: false
    property bool thinking: false
    property real lookX: 0.0 // -1..1
    property real lookY: 0.0 // -1..1
    property color accentColor: Colours.palette.m3primary
    property real uiScale: 1.0

    readonly property string effectiveMood: {
        if (mood === "listening")
            return "listening";
        if (thinking || mood === "thinking")
            return "thinking";
        if (mood === "love" || mood === "excited" || mood === "surprised" || mood === "curious" || mood === "grumpy" || mood === "focus")
            return mood;
        if (happy || happyBurst > 0.35 || mood === "happy")
            return "happy";
        if (mood === "sleepy" && !hovered && !playing && !walking)
            return "sleepy";
        if (playing || mood === "music")
            return "music";
        return "normal";
    }

    property real phase: 0.0
    property real blinkAmt: 0.0
    property real happyBurst: 0.0

    implicitWidth: Math.round(74 * uiScale)
    implicitHeight: Math.round(74 * uiScale)

    // Smooth animation loop: 25 FPS when active/walking/hovered/playing, ~10 FPS when calm idle, ~7 FPS when sleepy
    Timer {
        interval: (root.effectiveMood === "sleepy")
            ? 145
            : ((root.walking || root.playing || root.hovered || root.happy || root.thinking || root.mood !== "normal" || root.cpuLevel > 0.45) ? 40 : 95)
        repeat: true
        running: root.visible
        onTriggered: {
            const speed = (root.effectiveMood === "sleepy")
                ? 0.045
                : (0.075 + (root.walking ? 0.14 : 0) + (root.cpuLevel * 0.12) + (root.playing ? 0.06 : 0) + (root.effectiveMood === "thinking" || root.effectiveMood === "excited" ? 0.15 : 0));
            root.phase = (root.phase + speed) % (Math.PI * 200);
            if (root.happyBurst > 0)
                root.happyBurst = Math.max(0, root.happyBurst - 0.045);
            avatarCanvas.requestPaint();
        }
    }

    // Natural periodic eye blinking
    Timer {
        id: blinkTrigger
        interval: 3400 + Math.round(Math.random() * 2600)
        repeat: true
        running: root.visible && !root.happy
        onTriggered: {
            blinkAnim.restart();
            interval = 3000 + Math.round(Math.random() * 3200);
        }
    }

    SequentialAnimation {
        id: blinkAnim
        NumberAnimation { target: root; property: "blinkAmt"; to: 1.0; duration: 85; easing.type: Easing.InQuad }
        NumberAnimation { target: root; property: "blinkAmt"; to: 0.0; duration: 110; easing.type: Easing.OutQuad }
    }

    function triggerJoy(): void {
        happyBurst = 1.0;
        avatarCanvas.requestPaint();
    }

    onModelIdChanged: avatarCanvas.requestPaint()
    onMoodChanged: avatarCanvas.requestPaint()
    onAccentColorChanged: avatarCanvas.requestPaint()
    onHappyChanged: {
        if (happy)
            happyBurst = 1.0;
        avatarCanvas.requestPaint();
    }

    Canvas {
        id: avatarCanvas

        anchors.fill: parent
        antialiasing: true

        onPaint: {
            const ctx = getContext("2d");
            const w = width;
            const h = height;
            ctx.clearRect(0, 0, w, h);

            const s = root.uiScale;
            const cx = w * 0.5;
            const walkHop = root.walking ? Math.abs(Math.sin(root.phase * 2.2)) * 5.2 * s : 0;
            const excitedHop = (root.effectiveMood === "excited") ? Math.abs(Math.sin(root.phase * 2.5)) * 6.5 * s : 0;
            const floatY = Math.sin(root.phase * 1.1) * 2.8 * s - (root.happyBurst * 5.0 * s) - walkHop - excitedHop;
            const bassKick = root.playing ? (root.audioLevel * 3.2 * s) : 0;
            const cy = h * 0.52 + floatY;

            // Soft ground shadow
            ctx.save();
            const shadowRx = Math.max(8 * s, (17 - Math.abs(floatY) * 0.45) * s);
            const shadowRy = 4.2 * s;
            ctx.fillStyle = "rgba(0, 0, 0, 0.28)";
            ctx.beginPath();
            ctx.ellipse(cx - shadowRx, h - 9.5 * s, shadowRx * 2, shadowRy * 2);
            ctx.fill();
            ctx.restore();

            // Subtle body walk/curious tilt
            ctx.save();
            const bodyTilt = root.walking
                ? Math.sin(root.phase * 2.2) * 0.11 + root.facingDir * 0.06
                : (root.effectiveMood === "curious" ? 0.14 : 0);
            if (Math.abs(bodyTilt) > 0.001) {
                ctx.translate(cx, cy);
                ctx.rotate(bodyTilt);
                ctx.translate(-cx, -cy);
            }

            if (root.modelId === "gemini") {
                drawGeminiStar(ctx, cx, cy, s, bassKick);
            } else if (root.modelId === "antigravity") {
                drawAntigravity(ctx, cx, cy, s, bassKick);
            } else if (root.modelId === "cat") {
                drawCyberCat(ctx, cx, cy, s, bassKick);
            } else {
                drawPlasmaOrb(ctx, cx, cy, s, bassKick);
            }
            ctx.restore();

            // Emotion overlays & floating particles
            const em = root.effectiveMood;
            if (em === "sleepy") {
                ctx.save();
                const zt = (root.phase * 0.35) % 1.0;
                const zx = cx + 14 * s + zt * 6 * s;
                const zy = cy - 14 * s - zt * 11 * s;
                const za = Math.sin(zt * Math.PI) * 0.85;
                ctx.fillStyle = `rgba(226, 232, 240, ${za.toFixed(2)})`;
                ctx.font = `bold ${Math.round(10 * s)}px sans-serif`;
                ctx.fillText("z", zx, zy);
                ctx.font = `bold ${Math.round(8 * s)}px sans-serif`;
                ctx.fillText("z", zx - 5 * s, zy + 5 * s);
                ctx.restore();
            } else if (em === "love") {
                ctx.save();
                for (let i = 0; i < 2; i++) {
                    const ht = ((root.phase * 0.45 + i * 0.5) % 1.0);
                    const hx = cx + (i === 0 ? -15 : 15) * s + Math.sin(ht * 6) * 2.5 * s;
                    const hy = cy - 10 * s - ht * 18 * s;
                    const ha = Math.sin(ht * Math.PI) * 0.95;
                    ctx.fillStyle = `rgba(244, 114, 182, ${ha.toFixed(2)})`;
                    ctx.beginPath();
                    ctx.arc(hx - 2.0 * s, hy, 2.3 * s, 0, Math.PI * 2);
                    ctx.arc(hx + 2.0 * s, hy, 2.3 * s, 0, Math.PI * 2);
                    ctx.moveTo(hx - 4.1 * s, hy + 0.8 * s);
                    ctx.lineTo(hx, hy + 5.6 * s);
                    ctx.lineTo(hx + 4.1 * s, hy + 0.8 * s);
                    ctx.fill();
                }
                ctx.restore();
            } else if (em === "music" && root.playing) {
                ctx.save();
                const nt = (root.phase * 0.4) % 1.0;
                const nx = cx + 16 * s + Math.sin(nt * 5) * 3 * s;
                const ny = cy - 10 * s - nt * 16 * s;
                const na = Math.sin(nt * Math.PI) * 0.9;
                ctx.fillStyle = `rgba(125, 211, 252, ${na.toFixed(2)})`;
                ctx.font = `bold ${Math.round(12 * s)}px sans-serif`;
                ctx.fillText("♪", nx, ny);
                ctx.restore();
            } else if (em === "surprised") {
                ctx.save();
                ctx.fillStyle = "#fbbf24";
                ctx.font = `bold ${Math.round(13 * s)}px sans-serif`;
                ctx.fillText("!", cx + 16 * s, cy - 16 * s - Math.abs(Math.sin(root.phase * 3)) * 2 * s);
                ctx.restore();
            } else if (em === "curious") {
                ctx.save();
                ctx.fillStyle = "#93c5fd";
                ctx.font = `bold ${Math.round(12 * s)}px sans-serif`;
                ctx.fillText("?", cx + 16 * s, cy - 15 * s);
                ctx.restore();
            } else if (em === "grumpy") {
                ctx.save();
                const st = (root.phase * 0.6) % 1.0;
                const sa = Math.sin(st * Math.PI) * 0.85;
                ctx.strokeStyle = `rgba(248, 113, 113, ${sa.toFixed(2)})`;
                ctx.lineWidth = 1.6 * s;
                const sx = cx + 15 * s;
                const sy = cy - 16 * s - st * 6 * s;
                ctx.beginPath();
                ctx.moveTo(sx - 3 * s, sy);
                ctx.lineTo(sx + 3 * s, sy);
                ctx.moveTo(sx, sy - 3 * s);
                ctx.lineTo(sx, sy + 3 * s);
                ctx.stroke();
                ctx.restore();
            } else if (em === "thinking") {
                ctx.save();
                for (let d = 0; d < 3; d++) {
                    const bounce = Math.sin(root.phase * 2.5 - d * 0.9) * 2.0 * s;
                    ctx.fillStyle = "rgba(147, 197, 253, 0.9)";
                    ctx.beginPath();
                    ctx.arc(cx + (11 + d * 4.5) * s, cy - 18 * s + bounce, 1.6 * s, 0, Math.PI * 2);
                    ctx.fill();
                }
                ctx.restore();
            } else if (em === "listening") {
                // Pulsing red/cyan voice recording wave rings
                ctx.save();
                for (let r = 0; r < 2; r++) {
                    const lt = ((root.phase * 0.55 + r * 0.5) % 1.0);
                    const rad = (22 + lt * 14) * s;
                    const la = (1.0 - lt) * 0.72;
                    ctx.strokeStyle = `rgba(248, 113, 113, ${la.toFixed(2)})`;
                    ctx.lineWidth = 2.0 * s;
                    ctx.beginPath();
                    ctx.arc(cx, cy, rad, 0, Math.PI * 2);
                    ctx.stroke();
                }
                ctx.restore();
            }
        }

        function drawEyes(ctx, cx, cy, s, eyeSpread, eyeY, lightEyes) {
            const lookBiasX = root.walking ? (root.facingDir * 0.85) : root.lookX;
            const ox = lookBiasX * 2.2 * s;
            const oy = root.lookY * 1.6 * s;
            const fg = lightEyes ? "#ffffff" : "#0b1020";
            const m = root.effectiveMood;

            ctx.save();
            // Rosy blush cheeks for happy / love / excited
            if (m === "love" || m === "excited") {
                ctx.fillStyle = "rgba(244, 114, 182, 0.55)";
                ctx.beginPath();
                ctx.ellipse(cx - eyeSpread - 3.6 * s, eyeY + 2.8 * s, 4.4 * s, 2.6 * s);
                ctx.fill();
                ctx.beginPath();
                ctx.ellipse(cx + eyeSpread - 0.8 * s, eyeY + 2.8 * s, 4.4 * s, 2.6 * s);
                ctx.fill();
            }

            ctx.fillStyle = fg;
            ctx.strokeStyle = fg;
            ctx.lineCap = "round";
            ctx.lineWidth = Math.max(1.6, 2.0 * s);

            if (m === "happy" || m === "love") {
                // Happy ^ ^ eyes
                for (let side = -1; side <= 1; side += 2) {
                    const ex = cx + side * eyeSpread + ox * 0.5;
                    ctx.beginPath();
                    ctx.arc(ex, eyeY + 1.5 * s, 3.0 * s, Math.PI * 1.15, Math.PI * 1.85);
                    ctx.stroke();
                }
            } else if (m === "excited") {
                // Sparkling 4-point star eyes
                for (let side = -1; side <= 1; side += 2) {
                    const ex = cx + side * eyeSpread + ox * 0.4;
                    const sr = 3.4 * s;
                    ctx.beginPath();
                    ctx.moveTo(ex, eyeY - sr);
                    ctx.quadraticCurveTo(ex, eyeY, ex + sr, eyeY);
                    ctx.quadraticCurveTo(ex, eyeY, ex, eyeY + sr);
                    ctx.quadraticCurveTo(ex, eyeY, ex - sr, eyeY);
                    ctx.quadraticCurveTo(ex, eyeY, ex, eyeY - sr);
                    ctx.fill();
                }
            } else if (m === "grumpy") {
                // Cute > < grumpy eyes
                ctx.beginPath();
                ctx.moveTo(cx - eyeSpread - 2.6 * s, eyeY - 2.0 * s);
                ctx.lineTo(cx - eyeSpread + 2.2 * s, eyeY);
                ctx.lineTo(cx - eyeSpread - 2.6 * s, eyeY + 2.0 * s);
                ctx.moveTo(cx + eyeSpread + 2.6 * s, eyeY - 2.0 * s);
                ctx.lineTo(cx + eyeSpread - 2.2 * s, eyeY);
                ctx.lineTo(cx + eyeSpread + 2.6 * s, eyeY + 2.0 * s);
                ctx.stroke();
            } else if (m === "curious") {
                // One wide eye, one slightly squinting eye
                ctx.beginPath();
                ctx.arc(cx - eyeSpread + ox, eyeY + oy, 3.1 * s, 0, Math.PI * 2);
                ctx.fill();
                ctx.beginPath();
                ctx.ellipse(cx + eyeSpread + ox - 2.2 * s, eyeY + oy - 1.6 * s, 4.4 * s, 3.2 * s);
                ctx.fill();
            } else if (m === "sleepy") {
                // Peaceful closed U U sleeping eyes
                for (let side = -1; side <= 1; side += 2) {
                    const ex = cx + side * eyeSpread;
                    ctx.beginPath();
                    ctx.arc(ex, eyeY - 0.8 * s, 2.7 * s, Math.PI * 0.15, Math.PI * 0.85);
                    ctx.stroke();
                }
            } else if (m === "surprised") {
                // Wide surprised O O eyes
                for (let side = -1; side <= 1; side += 2) {
                    const ex = cx + side * eyeSpread + ox * 0.4;
                    ctx.beginPath();
                    ctx.arc(ex, eyeY, 3.1 * s, 0, Math.PI * 2);
                    ctx.stroke();
                }
            } else if (m === "thinking") {
                // Looking gently up-right while thinking
                const tx = Math.sin(root.phase * 1.4) * 1.5 * s;
                for (let side = -1; side <= 1; side += 2) {
                    const ex = cx + side * eyeSpread + tx;
                    const ey = eyeY - 1.4 * s;
                    ctx.beginPath();
                    ctx.arc(ex, ey, 2.3 * s, 0, Math.PI * 2);
                    ctx.fill();
                }
            } else if (root.blinkAmt > 0.6) {
                // Closed blink lines
                for (let side = -1; side <= 1; side += 2) {
                    const ex = cx + side * eyeSpread + ox * 0.5;
                    ctx.beginPath();
                    ctx.moveTo(ex - 2.6 * s, eyeY);
                    ctx.lineTo(ex + 2.6 * s, eyeY);
                    ctx.stroke();
                }
            } else {
                const eyScale = 1.0 - root.blinkAmt * 0.85;
                for (let side = -1; side <= 1; side += 2) {
                    const ex = cx + side * eyeSpread + ox;
                    const ey = eyeY + oy;
                    const rx = 2.4 * s;
                    const ry = Math.max(0.8 * s, 3.2 * s * eyScale);
                    ctx.beginPath();
                    ctx.ellipse(ex - rx, ey - ry, rx * 2, ry * 2);
                    ctx.fill();

                    // Tiny specular highlight
                    if (!lightEyes && eyScale > 0.5) {
                        ctx.fillStyle = "#ffffff";
                        ctx.beginPath();
                        ctx.arc(ex - 0.7 * s, ey - 1.0 * s, 0.85 * s, 0, Math.PI * 2);
                        ctx.fill();
                        ctx.fillStyle = fg;
                    }
                }
            }

            // Cute sleek focus glasses during Pomodoro focus mode!
            if (m === "focus") {
                ctx.strokeStyle = "#fde047";
                ctx.fillStyle = "rgba(56, 189, 248, 0.22)";
                ctx.lineWidth = Math.max(1.3, 1.5 * s);
                const gr = 4.4 * s;
                for (let side = -1; side <= 1; side += 2) {
                    const gx = cx + side * eyeSpread;
                    ctx.beginPath();
                    ctx.arc(gx, eyeY, gr, 0, Math.PI * 2);
                    ctx.fill();
                    ctx.stroke();
                }
                // Glasses bridge
                ctx.beginPath();
                ctx.moveTo(cx - eyeSpread + gr, eyeY);
                ctx.lineTo(cx + eyeSpread - gr, eyeY);
                ctx.stroke();
            }
            ctx.restore();
        }

        function drawGeminiStar(ctx, cx, cy, s, bassKick) {
            const R = 24.5 * s + bassKick * 0.85 + root.happyBurst * 2.5 * s;
            const inner = 7.4 * s;
            const tilt = Math.sin(root.phase * 0.65) * 0.08 + (root.thinking ? root.phase * 0.8 : 0);

            // Outer ambient glow
            ctx.save();
            const glow = ctx.createRadialGradient(cx, cy, 4 * s, cx, cy, R * 1.35);
            glow.addColorStop(0, "rgba(110, 168, 254, 0.42)");
            glow.addColorStop(0.55, "rgba(155, 114, 203, 0.18)");
            glow.addColorStop(1, "rgba(155, 114, 203, 0.0)");
            ctx.fillStyle = glow;
            ctx.beginPath();
            ctx.arc(cx, cy, R * 1.35, 0, Math.PI * 2);
            ctx.fill();
            ctx.restore();

            // 4-point Gemini sparkle silhouette
            ctx.save();
            ctx.translate(cx, cy);
            ctx.rotate(tilt);

            const grad = ctx.createLinearGradient(-R, -R, R, R);
            grad.addColorStop(0.0, "#4FD1FF");
            grad.addColorStop(0.45, "#4285F4");
            grad.addColorStop(0.8, "#9B72CB");
            grad.addColorStop(1.0, "#D96570");

            ctx.fillStyle = grad;
            ctx.beginPath();
            ctx.moveTo(0, -R);
            ctx.quadraticCurveTo(inner * 0.45, -inner * 0.45, R, 0);
            ctx.quadraticCurveTo(inner * 0.45, inner * 0.45, 0, R);
            ctx.quadraticCurveTo(-inner * 0.45, inner * 0.45, -R, 0);
            ctx.quadraticCurveTo(-inner * 0.45, -inner * 0.45, 0, -R);
            ctx.closePath();
            ctx.fill();

            // Inner white sheen
            ctx.strokeStyle = "rgba(255, 255, 255, 0.42)";
            ctx.lineWidth = 1.2 * s;
            ctx.stroke();

            // Small orbiting mini-sparkle
            const spAngle = root.phase * 1.25;
            const spX = Math.cos(spAngle) * (R * 0.92);
            const spY = Math.sin(spAngle) * (R * 0.92);
            const spR = (3.2 + Math.sin(root.phase * 3) * 0.8) * s;
            ctx.fillStyle = "rgba(255, 255, 255, 0.9)";
            ctx.beginPath();
            ctx.moveTo(spX, spY - spR);
            ctx.quadraticCurveTo(spX, spY, spX + spR, spY);
            ctx.quadraticCurveTo(spX, spY, spX, spY + spR);
            ctx.quadraticCurveTo(spX, spY, spX - spR, spY);
            ctx.quadraticCurveTo(spX, spY, spX, spY - spR);
            ctx.fill();
            ctx.restore();

            // Cute expressive eyes in the center
            drawEyes(ctx, cx, cy, s, 4.6 * s, cy - 0.5 * s, true);
        }

        function drawAntigravity(ctx, cx, cy, s, bassKick) {
            const sc = (1.0 + bassKick * 0.025 + root.happyBurst * 0.06) * s;
            const tilt = Math.sin(root.phase * 0.7) * 0.05;

            ctx.save();
            ctx.translate(cx, cy);
            ctx.rotate(tilt);

            // Soft multi-color ambient glow behind the Antigravity A-arch
            const glow = ctx.createRadialGradient(0, -2 * sc, 4 * sc, 0, 0, 31 * sc);
            glow.addColorStop(0.0, "rgba(66, 133, 244, 0.34)");
            glow.addColorStop(0.55, "rgba(251, 188, 5, 0.14)");
            glow.addColorStop(1.0, "rgba(66, 133, 244, 0.0)");
            ctx.fillStyle = glow;
            ctx.beginPath();
            ctx.arc(0, 0, 31 * sc, 0, Math.PI * 2);
            ctx.fill();

            // Exact organic Antigravity "A" arch path
            function traceArch() {
                ctx.beginPath();
                // Top crown
                ctx.moveTo(0, -23.5 * sc);
                // Right outer slope down to right foot
                ctx.bezierCurveTo(10.5 * sc, -23.5 * sc, 13.5 * sc, 2.0 * sc, 22.8 * sc, 18.2 * sc);
                // Right foot rounded tip
                ctx.bezierCurveTo(24.6 * sc, 21.2 * sc, 21.2 * sc, 23.4 * sc, 18.2 * sc, 21.2 * sc);
                // Right inner arch rising to center bridge
                ctx.bezierCurveTo(11.8 * sc, 16.0 * sc, 7.6 * sc, 2.5 * sc, 0, 2.5 * sc);
                // Left inner arch down to left foot
                ctx.bezierCurveTo(-7.6 * sc, 2.5 * sc, -11.8 * sc, 16.0 * sc, -18.2 * sc, 21.2 * sc);
                // Left foot rounded tip
                ctx.bezierCurveTo(-21.2 * sc, 23.4 * sc, -24.6 * sc, 21.2 * sc, -22.8 * sc, 18.2 * sc);
                // Left outer slope back up to top crown
                ctx.bezierCurveTo(-13.5 * sc, 2.0 * sc, -10.5 * sc, -23.5 * sc, 0, -23.5 * sc);
                ctx.closePath();
            }

            // Base vibrant blue fill
            traceArch();
            const baseGrad = ctx.createLinearGradient(0, -24 * sc, 0, 23 * sc);
            baseGrad.addColorStop(0.0, "#4285F4");
            baseGrad.addColorStop(0.6, "#3B82F6");
            baseGrad.addColorStop(1.0, "#60A5FA");
            ctx.fillStyle = baseGrad;
            ctx.fill();

            // Clip inside the arch to layer the iconic Google-palette radial blends
            ctx.save();
            traceArch();
            ctx.clip();

            // Left shoulder green/lime glow
            const gGreen = ctx.createRadialGradient(-10 * sc, -9 * sc, 1 * sc, -10 * sc, -9 * sc, 18 * sc);
            gGreen.addColorStop(0.0, "rgba(52, 211, 102, 0.96)");
            gGreen.addColorStop(0.55, "rgba(74, 222, 128, 0.55)");
            gGreen.addColorStop(1.0, "rgba(74, 222, 128, 0.0)");
            ctx.fillStyle = gGreen;
            ctx.fillRect(-26 * sc, -26 * sc, 52 * sc, 52 * sc);

            // Top-left yellow crown blend
            const gYellow = ctx.createRadialGradient(-3 * sc, -21 * sc, 1 * sc, -3 * sc, -20 * sc, 15 * sc);
            gYellow.addColorStop(0.0, "rgba(251, 204, 21, 0.98)");
            gYellow.addColorStop(0.6, "rgba(251, 188, 5, 0.55)");
            gYellow.addColorStop(1.0, "rgba(251, 188, 5, 0.0)");
            ctx.fillStyle = gYellow;
            ctx.fillRect(-26 * sc, -26 * sc, 52 * sc, 52 * sc);

            // Top-right warm orange-red glow
            const gRed = ctx.createRadialGradient(8 * sc, -16 * sc, 1 * sc, 8 * sc, -14 * sc, 18 * sc);
            gRed.addColorStop(0.0, "rgba(255, 86, 64, 0.96)");
            gRed.addColorStop(0.55, "rgba(244, 114, 130, 0.52)");
            gRed.addColorStop(1.0, "rgba(244, 114, 130, 0.0)");
            ctx.fillStyle = gRed;
            ctx.fillRect(-26 * sc, -26 * sc, 52 * sc, 52 * sc);

            // Lower-left cyan foot sheen
            const gCyan = ctx.createRadialGradient(-19 * sc, 19 * sc, 1 * sc, -18 * sc, 18 * sc, 14 * sc);
            gCyan.addColorStop(0.0, "rgba(125, 211, 252, 0.85)");
            gCyan.addColorStop(1.0, "rgba(125, 211, 252, 0.0)");
            ctx.fillStyle = gCyan;
            ctx.fillRect(-26 * sc, -26 * sc, 52 * sc, 52 * sc);

            ctx.restore();

            // Subtle glossy edge highlight
            traceArch();
            ctx.strokeStyle = "rgba(255, 255, 255, 0.28)";
            ctx.lineWidth = 1.0 * sc;
            ctx.stroke();

            ctx.restore();

            // Cute expressive eyes nestled on the upper arch body
            drawEyes(ctx, cx, cy, s, 4.4 * s, cy - 6.8 * s, true);
        }

        function drawCyberCat(ctx, cx, cy, s, bassKick) {
            const nod = root.playing ? bassKick * 0.9 : 0;
            const y = cy + nod;
            const rx = 16.5 * s;
            const ry = 14.0 * s;
            const acc = root.accentColor.toString();

            ctx.save();
            // Headphone band
            ctx.strokeStyle = acc;
            ctx.lineWidth = 3.0 * s;
            ctx.beginPath();
            ctx.arc(cx, y - 1.5 * s, rx + 3.2 * s, Math.PI * 1.06, Math.PI * 1.94);
            ctx.stroke();

            // Ears
            ctx.fillStyle = "#eef2f6";
            ctx.beginPath();
            ctx.moveTo(cx - rx * 0.82, y - ry * 0.3);
            ctx.lineTo(cx - rx * 0.68, y - ry * 1.38);
            ctx.lineTo(cx - rx * 0.12, y - ry * 0.8);
            ctx.closePath();
            ctx.fill();

            ctx.beginPath();
            ctx.moveTo(cx + rx * 0.82, y - ry * 0.3);
            ctx.lineTo(cx + rx * 0.68, y - ry * 1.38);
            ctx.lineTo(cx + rx * 0.12, y - ry * 0.8);
            ctx.closePath();
            ctx.fill();

            // Inner pink ears
            ctx.fillStyle = "#f472b6";
            ctx.beginPath();
            ctx.moveTo(cx - rx * 0.68, y - ry * 0.45);
            ctx.lineTo(cx - rx * 0.60, y - ry * 1.12);
            ctx.lineTo(cx - rx * 0.25, y - ry * 0.76);
            ctx.closePath();
            ctx.fill();

            ctx.beginPath();
            ctx.moveTo(cx + rx * 0.68, y - ry * 0.45);
            ctx.lineTo(cx + rx * 0.60, y - ry * 1.12);
            ctx.lineTo(cx + rx * 0.25, y - ry * 0.76);
            ctx.closePath();
            ctx.fill();

            // Head
            ctx.fillStyle = "#eef2f6";
            ctx.beginPath();
            ctx.ellipse(cx - rx, y - ry, rx * 2, ry * 2);
            ctx.fill();

            // Headphone cups
            ctx.fillStyle = acc;
            ctx.beginPath();
            ctx.roundedRect(cx - rx - 4.2 * s, y - 5.5 * s, 5.2 * s, 11.0 * s, 2.6 * s, 2.6 * s);
            ctx.fill();
            ctx.beginPath();
            ctx.roundedRect(cx + rx - 1.0 * s, y - 5.5 * s, 5.2 * s, 11.0 * s, 2.6 * s, 2.6 * s);
            ctx.fill();

            // Cute nose + mouth
            ctx.fillStyle = "#f472b6";
            ctx.beginPath();
            ctx.arc(cx, y + 3.2 * s, 1.8 * s, 0, Math.PI * 2);
            ctx.fill();

            ctx.strokeStyle = "#1e293b";
            ctx.lineWidth = 1.4 * s;
            ctx.beginPath();
            ctx.arc(cx - 2.4 * s, y + 5.0 * s, 2.4 * s, 0.1, Math.PI * 0.85);
            ctx.stroke();
            ctx.beginPath();
            ctx.arc(cx + 2.4 * s, y + 5.0 * s, 2.4 * s, Math.PI * 0.15, Math.PI * 0.9);
            ctx.stroke();

            // Floating heart on joy
            if (root.happyBurst > 0.1) {
                ctx.fillStyle = `rgba(244, 114, 182, ${root.happyBurst.toFixed(2)})`;
                const hx = cx + 14 * s;
                const hy = y - 16 * s - (1 - root.happyBurst) * 10 * s;
                ctx.beginPath();
                ctx.arc(hx - 2.2 * s, hy, 2.5 * s, 0, Math.PI * 2);
                ctx.arc(hx + 2.2 * s, hy, 2.5 * s, 0, Math.PI * 2);
                ctx.moveTo(hx - 4.5 * s, hy + 0.8 * s);
                ctx.lineTo(hx, hy + 6.0 * s);
                ctx.lineTo(hx + 4.5 * s, hy + 0.8 * s);
                ctx.fill();
            }
            ctx.restore();

            drawEyes(ctx, cx, y, s, 6.2 * s, y - 1.5 * s, false);
        }

        function drawPlasmaOrb(ctx, cx, cy, s, bassKick) {
            const R = 21.0 * s + bassKick * 0.7;
            const acc = root.accentColor;

            ctx.save();
            // Outer halo
            const halo = ctx.createRadialGradient(cx, cy, R * 0.4, cx, cy, R * 1.38);
            halo.addColorStop(0, Qt.rgba(acc.r, acc.g, acc.b, 0.45).toString());
            halo.addColorStop(1, Qt.rgba(acc.r, acc.g, acc.b, 0.0).toString());
            ctx.fillStyle = halo;
            ctx.beginPath();
            ctx.arc(cx, cy, R * 1.38, 0, Math.PI * 2);
            ctx.fill();

            // Dark glass sphere
            const bg = ctx.createRadialGradient(cx - 6 * s, cy - 6 * s, 2 * s, cx, cy, R);
            bg.addColorStop(0, "#1e293b");
            bg.addColorStop(0.7, "#090d16");
            bg.addColorStop(1, "#02040a");
            ctx.fillStyle = bg;
            ctx.beginPath();
            ctx.arc(cx, cy, R, 0, Math.PI * 2);
            ctx.fill();

            // Audio/CPU sine wave inside the orb
            ctx.save();
            ctx.beginPath();
            ctx.arc(cx, cy, R - 2 * s, 0, Math.PI * 2);
            ctx.clip();

            const amp = (4.0 + root.audioLevel * 8.5 + root.cpuLevel * 4.5 + root.happyBurst * 5.0) * s;
            ctx.strokeStyle = acc.toString();
            ctx.lineWidth = 2.2 * s;
            ctx.beginPath();
            for (let x = -R; x <= R; x += 2) {
                const norm = x / R;
                const env = Math.cos(norm * Math.PI * 0.5);
                const wy = cy + Math.sin(norm * 5.2 + root.phase * 2.2) * amp * env;
                if (x === -R)
                    ctx.moveTo(cx + x, wy);
                else
                    ctx.lineTo(cx + x, wy);
            }
            ctx.stroke();

            ctx.strokeStyle = "rgba(255, 255, 255, 0.65)";
            ctx.lineWidth = 1.2 * s;
            ctx.beginPath();
            for (let x = -R; x <= R; x += 2) {
                const norm = x / R;
                const env = Math.cos(norm * Math.PI * 0.5);
                const wy = cy + Math.cos(norm * 4.0 - root.phase * 1.8) * (amp * 0.6) * env;
                if (x === -R)
                    ctx.moveTo(cx + x, wy);
                else
                    ctx.lineTo(cx + x, wy);
            }
            ctx.stroke();
            ctx.restore();

            // Specular rim
            ctx.strokeStyle = Qt.rgba(acc.r, acc.g, acc.b, 0.72).toString();
            ctx.lineWidth = 1.6 * s;
            ctx.beginPath();
            ctx.arc(cx, cy, R, 0, Math.PI * 2);
            ctx.stroke();
            ctx.restore();
        }
    }
}
