pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Quickshell.Io
import Caelestia
import Caelestia.Config
import qs.components
import qs.components.controls
import qs.services
import qs.utils
import qs.modules.nexus.common

PageBase {
    id: root

    property string applyOutput: ""
    property string applyError: ""

    readonly property list<MenuItem> welcomeMessageItems: [
        MenuItem {
            text: qsTr("Follow theme default")
            value: 0
        },
        MenuItem {
            text: qsTr("Show welcome message")
            value: 1
        },
        MenuItem {
            text: qsTr("Hide welcome message")
            value: 2
        }
    ]

    property Process applyProc: Process {
        command: ["sudo", "-n", "/usr/share/sddm/themes/caelestia/scripts/sync.sh", "--posthook", "--shell-config", `${Paths.config}/shell.json`]

        stdout: StdioCollector {
            onStreamFinished: root.applyOutput = text.trim()
        }

        stderr: StdioCollector {
            onStreamFinished: root.applyError = text.trim()
        }

        onExited: code => {
            const detail = code === 0 ? root.applyOutput : (root.applyError || qsTr("The SDDM sync helper could not be run"));
            Toaster.toast(code === 0 ? qsTr("Login screen updated") : qsTr("Could not update login screen"), detail, code === 0 ? "check" : "error");
        }
    }

    title: qsTr("Login Screen")

    headerActions: [
        IconTextButton {
            icon: "check"
            text: root.applyProc.running ? qsTr("Applying…") : qsTr("Apply changes")
            enabled: !root.applyProc.running
            onClicked: {
                root.applyOutput = "";
                root.applyError = "";
                root.applyProc.running = true;
            }
        }
    ]

    ColumnLayout {
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.top: parent.top
        width: root.cappedWidth
        spacing: Tokens.spacing.extraSmall / 2

        SelectRow {
            first: true
            label: qsTr("Welcome message")
            subtext: qsTr("Choose whether the login screen shows its welcome message")
            menuItems: root.welcomeMessageItems
            active: root.welcomeMessageItems.find(item => item.value === GlobalConfig.sddm.welcomeMessageMode)
            reset: ({ node: GlobalConfig.sddm, setting: "welcomeMessageMode" })
            onSelected: item => {
                GlobalConfig.sddm.welcomeMessageMode = item.value;
                GlobalConfig.save();
            }
        }

        ToggleRow {
            last: true
            Layout.fillWidth: true
            text: qsTr("Video background")
            subtext: qsTr("Play a video wallpaper on the SDDM login screen when one is available")
            reset: ({ node: GlobalConfig.sddm, setting: "backgroundVideoEnabled" })
            checked: Config.sddm.backgroundVideoEnabled
            onToggled: {
                GlobalConfig.sddm.backgroundVideoEnabled = checked;
                GlobalConfig.save();
            }
        }

        StyledText {
            Layout.fillWidth: true
            visible: root.applyOutput.length > 0 || root.applyError.length > 0
            text: root.applyError || root.applyOutput
            color: root.applyError ? Colours.palette.m3error : Colours.palette.m3onSurfaceVariant
            font: Tokens.font.body.small
            wrapMode: Text.Wrap
        }
    }
}
