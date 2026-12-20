pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Io
import qs.components.misc

// Lightweight proxy so WhatsNewWindow (a 720-line FloatingWindow importing QtMultimedia)
// is only instantiated when explicitly opened via shortcut or IPC.
Scope {
    id: root

    property bool active: false
    property bool pendingToggle: false
    property bool pendingOpen: false

    function openWindow(): void {
        if (loader.item) {
            loader.item.reveal(false);
        } else {
            pendingOpen = true;
            pendingToggle = false;
            active = true;
        }
    }

    function toggleWindow(): void {
        if (loader.item) {
            loader.item.toggle();
        } else {
            pendingToggle = true;
            pendingOpen = false;
            active = true;
        }
    }

    // qmllint disable unresolved-type
    CustomShortcut {
        // qmllint enable unresolved-type
        name: "whatsnew"
        description: qsTr("What's New")
        onPressed: root.toggleWindow()
    }

    IpcHandler {
        function open(): void {
            root.openWindow();
        }

        function toggle(): void {
            root.toggleWindow();
        }

        target: "whatsnew"
    }

    Loader {
        id: loader

        active: root.active
        source: Qt.resolvedUrl("WhatsNewWindow.qml")

        onLoaded: {
            if (root.pendingOpen || root.pendingToggle) {
                root.pendingOpen = false;
                root.pendingToggle = false;
                item.reveal(false);
            }
        }
    }
}
