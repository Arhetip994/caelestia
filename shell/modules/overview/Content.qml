pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import qs.components
import qs.services
import qs.modules.windowinfo as WInfo

Item {
    id: root

    required property ShellScreen screen
    required property DrawerVisibilities visibilities
    required property var panels
    property alias windowGrid: windowGrid
    required property real gridOpacity

    Connections {
        function onOverviewChanged() {
            if (root.visibilities.overview) {
                windowGrid.forceActiveFocus()
            }
        }

        target: root.visibilities
    }
    WindowGrid {
        id: windowGrid

        panels: root.panels
        screen: root.screen
        anchors.fill: parent
        // Follow the wrapper's fade even when created during the opening transition.
        opacity: root.gridOpacity
        onRequestWindowInfo: client => {
            windowGrid.activeInfoClient = client
            windowInfoOverlay.clientAddress = client.address
            windowInfoOverlay.isOpen = true
        }
        onRequestClose: {
            Visibilities.setOverview(false)
        }
    }
    Shortcut {
        sequence: "Escape"
        onActivated: Visibilities.setOverview(false)
        enabled: root.visibilities.overview
    }
    Item {
        id: windowInfoOverlay

        property string clientAddress: ""
        property bool isOpen: false

        z: 100
        anchors.fill: parent
        visible: opacity > 0
        opacity: isOpen ? 1 : 0
        onOpacityChanged: {
            if (opacity <= 0 && !isOpen) {
                windowInfoOverlay.clientAddress = ""
                windowGrid.activeInfoClient = null
            }
        }

        Behavior on opacity {
            Anim { type: Anim.DefaultEffects }
        }
        Rectangle {
            anchors.fill: parent
            color: Qt.alpha(Colours.palette.m3scrim, 0.5)

            HoverHandler { }
            WheelHandler { }
            TapHandler {
                onTapped: {
                    windowInfoOverlay.isOpen = false
                }
            }
        }
        Item {
            anchors.centerIn: parent
            width: Math.min(parent.width * 0.8, 900)
            height: Math.min(parent.height * 0.8, 600)

            Behavior on width { Anim { type: Anim.FastSpatial } }
            Behavior on height { Anim { type: Anim.FastSpatial } }
            TapHandler { }
            // Built only while shown: closed, it followed the active window and re-ran
            // every details binding on each window list change.
            Loader {
                anchors.fill: parent
                active: windowInfoOverlay.visible
                sourceComponent: WInfo.WindowInfo {
                    clientAddress: windowInfoOverlay.clientAddress
                    border.width: 2
                    border.color: Colours.palette.m3primary
                    onCloseRequested: {
                        windowInfoOverlay.isOpen = false
                    }
                }
            }
        }
    }
}
