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

    Timer {
        interval: 3000
        repeat: true
        running: root.visible
        triggeredOnStart: true
        onTriggered: {
            if (!procReader.running)
                procReader.running = true;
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

        Column {
            Layout.fillWidth: true
            Layout.fillHeight: true
            Layout.topMargin: Tokens.spacing.extraSmall
            spacing: Tokens.spacing.extraSmall

            Repeater {
                model: root.topProcesses

                RowLayout {
                    required property var modelData

                    width: parent.width
                    spacing: Tokens.spacing.small

                    StyledText {
                        Layout.fillWidth: true
                        text: modelData.name
                        font: Tokens.font.body.small
                        color: Colours.palette.m3onSurface
                        elide: Text.ElideRight
                    }

                    StyledText {
                        text: modelData.rss
                        font: Tokens.font.body.small
                        color: Colours.palette.m3onSurfaceVariant
                    }
                }
            }
        }
    }
}
