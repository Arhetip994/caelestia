pragma ComponentBehavior: Bound

import "performance"
import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import Quickshell.Services.UPower
import Caelestia.Config
import Caelestia.Services
import qs.components
import qs.services

Item {
    id: root

    // Compact mode for embedding (e.g. bar popout): tighter fixed cards.
    // Defaults to false, so the dashboard is untouched.
    property bool compact: false
    property bool sampling: true
    property var snapshot: ({})

    Process {
        command: ["python3", Quickshell.shellPath("scripts/dashboard_stats.py"), cpuCard.active ? "cpu" : "", networkCard.active ? "network" : "", storageCard.active ? "storage" : ""]
        running: root.visible && root.sampling && !root.compact && (cpuCard.active || networkCard.active || storageCard.active)
        stdout: SplitParser {
            onRead: data => root.snapshot = JSON.parse(data)
        }
    }

    implicitWidth: placeholder.active ? Tokens.sizes.dashboard.perfPlaceholderWidth : content.implicitWidth
    implicitHeight: placeholder.active ? placeholder.implicitHeight + Tokens.padding.extraLarge * 2 : content.implicitHeight

    Loader {
        id: placeholder

        anchors.centerIn: parent
        active: !Config.dashboard.performance.showCpu && !(Config.dashboard.performance.showGpu && Gpu.type !== Gpu.None) && !Config.dashboard.performance.showMemory && !Config.dashboard.performance.showStorage && !Config.dashboard.performance.showNetwork && !(UPower.displayDevice.isLaptopBattery && Config.dashboard.performance.showBattery)
        asynchronous: true

        sourceComponent: ColumnLayout {
            spacing: Tokens.spacing.medium

            MaterialIcon {
                Layout.alignment: Qt.AlignHCenter
                text: "tune"
                fontStyle: Tokens.font.icon.builders.extraLarge.scale(2).build()
                color: Colours.palette.m3onSurfaceVariant
            }

            StyledText {
                Layout.topMargin: -Tokens.spacing.small
                Layout.alignment: Qt.AlignHCenter
                text: qsTr("No widgets enabled")
                font: Tokens.font.title.large
                color: Colours.palette.m3onSurface
            }

            StyledText {
                Layout.alignment: Qt.AlignHCenter
                text: qsTr("Enable widgets in the dashboard settings")
                font: Tokens.font.body.small
                color: Colours.palette.m3onSurfaceVariant
            }
        }
    }

    RowLayout {
        id: content

        anchors.left: parent.left
        anchors.right: parent.right
        spacing: Tokens.spacing.medium
        visible: !placeholder.active

        ColumnLayout {
            id: mainColumn

            Layout.fillWidth: true
            spacing: Tokens.spacing.medium

            RowLayout {
                spacing: Tokens.spacing.medium
                visible: cpuCard.active || gpuCard.active

                WrappedLoader {
                    id: cpuCard

                    active: Config.dashboard.performance.showCpu

                    sourceComponent: HeroCard {
                        cardWidth: root.compact ? 340 : Tokens.sizes.dashboard.perfHeroCardWidth
                        icon: "memory"
                        label: qsTr("CPU")
                        subLabel: Cpu.name.replace(/\s+\d+-$/, "")
                        usage: Cpu.percentage
                        temperature: Cpu.temperature
                        accent: Colours.palette.m3primary
                        showTopProcesses: !root.compact
                        topProcesses: root.snapshot.cpu ?? []

                        ServiceRef {
                            service: Cpu
                        }
                    }
                }

                WrappedLoader {
                    id: gpuCard

                    active: Config.dashboard.performance.showGpu && Gpu.type !== Gpu.None

                    sourceComponent: ColumnLayout {
                        spacing: Tokens.spacing.small

                        HeroCard {
                            Layout.fillWidth: true
                            Layout.fillHeight: true
                            cardWidth: root.compact ? 340 : Tokens.sizes.dashboard.perfHeroCardWidth
                            icon: "desktop_windows"
                            label: qsTr("GPU")
                            subLabel: Gpu.name
                            usage: Gpu.percentage
                            temperature: Gpu.temperature
                            accent: Colours.palette.m3secondary

                            ServiceRef {
                                service: Gpu
                            }
                        }

                        StyledRect {
                            Layout.fillWidth: true
                            visible: !root.compact && Gpu.type === Gpu.Nvidia
                            implicitHeight: metrics.implicitHeight + Tokens.padding.medium * 2
                            color: Colours.tPalette.m3surfaceContainer
                            radius: Tokens.rounding.large

                            RowLayout {
                                id: metrics

                                anchors.fill: parent
                                anchors.margins: Tokens.padding.medium
                                spacing: Tokens.spacing.medium

                                ColumnLayout {
                                    Layout.fillWidth: true
                                    spacing: Tokens.spacing.extraSmall

                                    StyledText {
                                        text: qsTr("VRAM")
                                        color: Colours.palette.m3onSurfaceVariant
                                        font: Tokens.font.body.small
                                    }

                                    StyledText {
                                        text: Gpu.vramUsed >= 0 && Gpu.vramTotal > 0 ? `${Gpu.vramUsed} / ${Gpu.vramTotal} MiB` : "—"
                                        color: Colours.palette.m3secondary
                                        font: Tokens.font.body.medium
                                    }
                                }

                                ColumnLayout {
                                    Layout.fillWidth: true
                                    spacing: Tokens.spacing.extraSmall

                                    StyledText {
                                        text: qsTr("Мощность")
                                        color: Colours.palette.m3onSurfaceVariant
                                        font: Tokens.font.body.small
                                    }

                                    StyledText {
                                        text: Gpu.powerDraw >= 0 ? `${Gpu.powerDraw.toFixed(1)} / ${Gpu.powerLimit >= 0 ? Gpu.powerLimit.toFixed(0) : "—"} W` : "—"
                                        color: Colours.palette.m3secondary
                                        font: Tokens.font.body.medium
                                    }
                                }
                            }
                        }
                    }
                }
            }

            RowLayout {
                spacing: Tokens.spacing.medium
                visible: storageCard.active || networkCard.active || memoryCard.active

                WrappedLoader {
                    id: storageCard

                    active: Config.dashboard.performance.showStorage
                    sourceComponent: StorageCard {
                        ratesReady: root.snapshot.ready === true
                        drives: root.snapshot.storage ?? []
                    }
                }

                WrappedLoader {
                    id: networkCard

                    active: Config.dashboard.performance.showNetwork
                    sourceComponent: NetworkCard {
                        expanded: !root.compact
                        apps: root.snapshot.ready ? root.snapshot.network : undefined
                        cardWidth: root.compact ? 300 : Tokens.sizes.dashboard.perfNetworkCardWidth
                    }
                }

                WrappedLoader {
                    id: memoryCard

                    active: Config.dashboard.performance.showMemory
                    sourceComponent: MemoryCard {
                        sampling: root.sampling
                        expanded: !root.compact
                    }
                }
            }
        }

        WrappedLoader {
            Layout.fillWidth: false
            active: UPower.displayDevice.isLaptopBattery && Config.dashboard.performance.showBattery
            sourceComponent: BatteryTank {}
        }
    }

    component WrappedLoader: Loader {
        Layout.fillWidth: true
        Layout.fillHeight: true
        visible: active
    }
}
