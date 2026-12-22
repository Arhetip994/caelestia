pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Wayland
import qs.components.containers
import qs.services

// Click-through dark veil over secondary monitor(s) to reduce eye strain
// when focusing, gaming, or watching movies on the primary display.
// Instantiates zero windows/surfaces while level === 0.
Scope {
    id: root

    property string primaryScreenName: ""
    property real dimLevel: 0.0 // 0.0 = off, up to 0.85

    readonly property var secondaryScreens: {
        const list = Screens.screens || [];
        if (list.length <= 1)
            return [];
        const primary = primaryScreenName || list[0].name;
        return list.filter(s => s.name !== primary);
    }

    Variants {
        model: root.dimLevel > 0.01 ? root.secondaryScreens : []

        StyledWindow {
            required property ShellScreen modelData

            screen: modelData
            name: "monitor-dimmer"
            WlrLayershell.namespace: "caelestia-dimmer"
            WlrLayershell.layer: WlrLayer.Overlay
            WlrLayershell.exclusionMode: ExclusionMode.Ignore
            WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
            anchors.top: true
            anchors.bottom: true
            anchors.left: true
            anchors.right: true
            color: "transparent"
            surfaceFormat.opaque: false

            // Completely click-through so apps on the dimmed monitor remain interactive
            mask: Region {}

            Rectangle {
                anchors.fill: parent
                color: "#000000"
                opacity: Math.max(0, Math.min(0.85, root.dimLevel))

                Behavior on opacity {
                    NumberAnimation { duration: 280; easing.type: Easing.OutCubic }
                }
            }
        }
    }
}
