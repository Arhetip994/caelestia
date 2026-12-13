pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Quickshell.Io
import Caelestia.Config
import Caelestia.Services
import qs.components
import qs.services

StyledRect {
    id: root

    readonly property color accent: Colours.palette.m3tertiary
    property var topProcesses: []
    property bool sampling: true
    property bool expanded: true
    property var memoryHistory: []
    property var zramStats: null

    onMemoryHistoryChanged: memoryChart.requestPaint()

    function recordMemorySample(): void {
        if (!Memory.total)
            return;
        const samples = root.memoryHistory.slice();
        samples.push(Memory.percentage);
        while (samples.length > 48)
            samples.shift();
        root.memoryHistory = samples;
    }

    function formatRssKib(kib: real): string {
        if (kib >= 1048576)
            return (kib / 1048576).toFixed(1) + " ГБ";
        return Math.round(kib / 1024) + " МБ";
    }

    function parseProcs(raw: string): void {
        const out = [];
        const lines = raw.trim().split("\n");
        for (let i = 0; i < lines.length; i++) {
            const parts = lines[i].split("\t");
            if (parts.length < 2)
                continue;
            const name = parts[0].trim();
            const kib = parseFloat(parts[1]);
            if (name && !isNaN(kib) && kib > 0)
                out.push({ name: name, rss: formatRssKib(kib) });
        }
        root.topProcesses = out;
    }

    function parseZram(raw: string): void {
        let stats = null;
        let swapBytes = 0;
        const lines = raw.trim().split("\n");
        for (let i = 0; i < lines.length; i++) {
            const parts = lines[i].trim().split(/\s+/);
            if (parts[0] === "SWAP" && parts.length >= 3) {
                swapBytes += Number(parts[2]) || 0;
            } else if (parts[0].startsWith("/dev/zram") && parts.length >= 6) {
                stats = {
                    name: parts[0].split("/").pop(),
                    diskSize: Number(parts[1]),
                    data: Number(parts[2]),
                    compressed: Number(parts[3]),
                    resident: Number(parts[4]),
                    algorithm: parts[5]
                };
            }
        }
        if (stats)
            stats.swapBytes = swapBytes;
        root.zramStats = stats;
    }

    color: Colours.tPalette.m3surfaceContainer
    radius: Tokens.rounding.medium

    implicitWidth: Math.max(layout.implicitWidth + Tokens.padding.large * 2, 230)
    implicitHeight: layout.implicitHeight + Tokens.padding.large * 2

    ServiceRef {
        service: Memory
    }

    Process {
        id: procReader

        command: ["sh", "-c", "ps -eo comm=,rss= --sort=-rss | awk '{a[$1]+=$2} END{for(k in a) printf \"%s\\t%d\\n\", k, a[k]}' | sort -t\"$(printf '\\t')\" -k2 -nr | head -n 5"]
        stdout: StdioCollector {
            onStreamFinished: root.parseProcs(text)
        }
    }

    Process {
        id: zramReader

        command: ["sh", "-c", "zramctl --raw --noheadings --bytes --output NAME,DISKSIZE,DATA,COMPR,TOTAL,ALGORITHM 2>/dev/null; awk 'NR > 1 && $1 ~ /zram/ { printf \"SWAP %s %.0f\\n\", $1, $4 * 1024 }' /proc/swaps"]
        stdout: StdioCollector {
            onStreamFinished: root.parseZram(text)
        }
    }

    Timer {
        interval: 3000
        repeat: true
        running: root.visible && root.sampling
        triggeredOnStart: true
        onTriggered: {
            if (root.expanded)
                root.recordMemorySample();
            if (!procReader.running)
                procReader.running = true;
            if (root.expanded && !zramReader.running)
                zramReader.running = true;
        }
    }

    ColumnLayout {
        id: layout

        anchors.fill: parent
        anchors.margins: Tokens.padding.large
        spacing: Tokens.spacing.small

        RowLayout {
            Layout.fillWidth: true
            spacing: Tokens.spacing.small

            MaterialIcon {
                text: "memory_alt"
                fill: 1
                color: root.accent
                fontStyle: Tokens.font.icon.builders.medium.weight(Font.DemiBold).build()
            }

            StyledText {
                Layout.fillWidth: true
                text: qsTr("Memory")
                font: Tokens.font.title.medium
            }
        }

        StyledText {
            Layout.fillWidth: true
            text: (Memory.used / 1048576).toFixed(1) + " GiB / " + (Memory.total / 1048576).toFixed(2) + " GiB"
            color: root.accent
            font: Tokens.font.title.small
        }

        Canvas {
            id: memoryChart
            visible: root.expanded

            Layout.fillWidth: true
            Layout.preferredHeight: 54
            antialiasing: true

            onPaint: {
                const ctx = getContext("2d");
                ctx.clearRect(0, 0, width, height);
                if (!root.memoryHistory.length)
                    return;

                ctx.beginPath();
                const count = Math.max(2, root.memoryHistory.length);
                for (let i = 0; i < count; i++) {
                    const x = i * width / (count - 1);
                    const value = Math.max(0, Math.min(1, root.memoryHistory[i] ?? root.memoryHistory[0]));
                    const y = height - value * height;
                    if (i === 0)
                        ctx.moveTo(x, y);
                    else
                        ctx.lineTo(x, y);
                }
                ctx.strokeStyle = root.accent;
                ctx.lineWidth = 2;
                ctx.stroke();
            }
        }

        ColumnLayout {
            visible: root.expanded
            Layout.fillWidth: true
            spacing: Tokens.spacing.extraSmall

            StyledText {
                Layout.fillWidth: true
                text: root.zramStats ? `ZRAM · ${root.zramStats.algorithm} · ${Units.formatBytes(root.zramStats.resident)} RAM` : "ZRAM"
                font: Tokens.font.body.small
                color: Colours.palette.m3onSurfaceVariant
            }

            StyledText {
                Layout.fillWidth: true
                text: root.zramStats ? `Swap ${Units.formatBytes(root.zramStats.swapBytes)} / ${Units.formatBytes(root.zramStats.diskSize)}` : qsTr("ZRAM unavailable")
                font: Tokens.font.body.small
                color: root.accent
                elide: Text.ElideRight
            }

            StyledText {
                Layout.fillWidth: true
                text: root.zramStats ? `${Units.formatBytes(root.zramStats.data)} → ${Units.formatBytes(root.zramStats.compressed)} (${(root.zramStats.data / Math.max(1, root.zramStats.compressed)).toFixed(2)}×)` : ""
                font: Tokens.font.body.small
                color: Colours.palette.m3onSurfaceVariant
                elide: Text.ElideRight
            }
        }

        Column {
            Layout.fillWidth: true
            Layout.fillHeight: true
            Layout.topMargin: Tokens.spacing.extraSmall
            spacing: Tokens.spacing.extraSmall

            StyledText {
                text: qsTr("Топ-5 по памяти")
                font: Tokens.font.body.small
                color: Colours.palette.m3onSurfaceVariant
            }

            Repeater {
                model: root.topProcesses

                RowLayout {
                    id: processRow
                    required property var modelData

                    width: parent.width
                    spacing: Tokens.spacing.small

                    StyledText {
                        Layout.fillWidth: true
                        text: processRow.modelData.name
                        font: Tokens.font.body.small
                        color: Colours.palette.m3onSurface
                        elide: Text.ElideRight
                    }

                    StyledText {
                        text: processRow.modelData.rss
                        font: Tokens.font.body.small
                        color: Colours.palette.m3onSurfaceVariant
                    }
                }
            }
        }
    }
}
