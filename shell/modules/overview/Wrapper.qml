pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Caelestia
import Caelestia.Config
import qs.components

Item {
    id: root

    required property ShellScreen screen
    required property DrawerVisibilities visibilities
    required property var panels
    property var animConfig
    property bool keepAlive: false
    readonly property bool shouldBeActive: visibilities.overview
    property var windowGrid: content.item ? content.item.windowGrid : null

    width: root.panels ? root.panels.parent.width : parent.width
    height: root.panels ? root.panels.parent.height : parent.height
    x: root.panels ? -root.panels.leftMargin : 0
    y: root.panels ? -root.panels.topMargin : 0
    visible: shouldBeActive || opacity > 0
    opacity: shouldBeActive ? 1 : 0

    Behavior on opacity {
        NumberAnimation { duration: root.animConfig ? root.animConfig.gridDuration : 1500; easing.type: root.animConfig ? root.animConfig.easingType : Easing.OutCubic }
    }
    Timer {
        running: root.keepAlive && !root.shouldBeActive && !root.visible
        interval: 30000
        onTriggered: {
            root.keepAlive = false;
            Qt.callLater(() => {
                gc();
                CUtils.trimMemory();
            });
        }
    }
    Loader {
        id: content

        anchors.fill: parent
        active: root.shouldBeActive || root.visible || root.keepAlive
        onLoaded: {
            root.keepAlive = true;
            if (root.shouldBeActive)
                item.windowGrid.forceActiveFocus();
        }
        sourceComponent: Component {
            Content {
                screen: root.screen
                visibilities: root.visibilities
                panels: root.panels
                gridOpacity: root.opacity
            }
        }
    }
}
