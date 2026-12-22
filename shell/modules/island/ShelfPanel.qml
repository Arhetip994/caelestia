pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Quickshell
import Caelestia.Config
import qs.components
import qs.services

ColumnLayout {
    id: root

    property real uiScale: 1.0
    property color accentColor: Colours.palette.m3primary
    property var items: [] // list of { path, url, name, isImage }

    signal backRequested()
    signal closeRequested()
    signal removeItemRequested(index: int)
    signal clearRequested()
    signal addFilesRequested()

    function iconForFile(name: string): string {
        const low = (name || "").toLowerCase();
        if (/\.(mp4|mkv|webm|mov|avi)$/.test(low))
            return "movie";
        if (/\.(mp3|flac|wav|ogg|opus|m4a)$/.test(low))
            return "audiotrack";
        if (/\.(zip|tar|gz|xz|zst|7z|rar)$/.test(low))
            return "folder_zip";
        if (/\.(qml|js|ts|py|rs|cpp|hpp|c|h|sh|json|md|html|css)$/.test(low))
            return "code";
        if (/\.(pdf)$/.test(low))
            return "picture_as_pdf";
        return "description";
    }

    spacing: Math.round(12 * uiScale)

    // Header (docs/shelf.png style: ПОЛКА   [+] [Очистить])
    RowLayout {
        Layout.fillWidth: true
        spacing: Math.round(8 * root.uiScale)

        Rectangle {
            Layout.preferredWidth: Math.round(28 * root.uiScale)
            Layout.preferredHeight: Layout.preferredWidth
            radius: Layout.preferredWidth / 2
            color: backMa.containsMouse ? Qt.rgba(1, 1, 1, 0.16) : Qt.rgba(1, 1, 1, 0.08)

            MaterialIcon {
                anchors.centerIn: parent
                text: "arrow_back"
                color: "#ffffff"
                fontStyle: Tokens.font.icon.small
                fontScale: 0.9 * root.uiScale
            }

            MouseArea {
                id: backMa
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: root.backRequested()
            }
        }

        StyledText {
            Layout.fillWidth: true
            text: qsTr("SHELF")
            color: Qt.rgba(1, 1, 1, 0.55)
            font.pixelSize: Math.round(11 * root.uiScale)
            font.weight: Font.Bold
            font.letterSpacing: 1.2
        }

        Rectangle {
            Layout.preferredWidth: Math.round(28 * root.uiScale)
            Layout.preferredHeight: Layout.preferredWidth
            radius: Layout.preferredWidth / 2
            color: addMa.containsMouse ? Qt.rgba(1, 1, 1, 0.18) : Qt.rgba(1, 1, 1, 0.10)

            MaterialIcon {
                anchors.centerIn: parent
                text: "add"
                color: "#ffffff"
                fontStyle: Tokens.font.icon.small
                fontScale: 0.9 * root.uiScale
            }

            MouseArea {
                id: addMa
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: root.addFilesRequested()
            }
        }

        Rectangle {
            visible: root.items.length > 0
            Layout.preferredHeight: Math.round(28 * root.uiScale)
            implicitWidth: clearLbl.implicitWidth + Math.round(20 * root.uiScale)
            radius: Layout.preferredHeight / 2
            color: clearMa.containsMouse ? Qt.rgba(1, 1, 1, 0.18) : Qt.rgba(1, 1, 1, 0.10)

            StyledText {
                id: clearLbl
                anchors.centerIn: parent
                text: qsTr("Clear")
                color: "#ffffff"
                font.pixelSize: Math.round(11.5 * root.uiScale)
                font.weight: Font.Medium
            }

            MouseArea {
                id: clearMa
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: root.clearRequested()
            }
        }
    }

    // Horizontal strip of file cards (or empty drop prompt)
    Item {
        Layout.fillWidth: true
        Layout.fillHeight: true
        clip: true

        ListView {
            id: shelfList

            anchors.fill: parent
            orientation: ListView.Horizontal
            visible: root.items.length > 0
            spacing: Math.round(10 * root.uiScale)
            clip: true
            boundsBehavior: Flickable.StopAtBounds
            model: root.items

            delegate: Item {
                id: fileCard

                required property var modelData
                required property int index

                width: Math.round(74 * root.uiScale)
                height: shelfList.height

                ColumnLayout {
                    anchors.fill: parent
                    spacing: Math.round(5 * root.uiScale)

                    Item {
                        Layout.alignment: Qt.AlignHCenter
                        Layout.preferredWidth: Math.round(64 * root.uiScale)
                        Layout.preferredHeight: Layout.preferredWidth

                        StyledClippingRect {
                            anchors.fill: parent
                            radius: Math.round(16 * root.uiScale)
                            color: cardMa.containsMouse ? Qt.rgba(1, 1, 1, 0.14) : Qt.rgba(1, 1, 1, 0.08)

                            Image {
                                anchors.fill: parent
                                visible: fileCard.modelData.isImage
                                source: fileCard.modelData.isImage ? fileCard.modelData.url : ""
                                fillMode: Image.PreserveAspectCrop
                                sourceSize: Qt.size(128, 128)
                                asynchronous: true
                            }

                            MaterialIcon {
                                anchors.centerIn: parent
                                visible: !fileCard.modelData.isImage
                                text: root.iconForFile(fileCard.modelData.name)
                                color: "#ffffff"
                                fontStyle: Tokens.font.icon.large
                                fontScale: 1.1 * root.uiScale
                            }
                        }

                        MouseArea {
                            id: cardMa

                            anchors.fill: parent
                            hoverEnabled: true
                            acceptedButtons: Qt.LeftButton | Qt.RightButton
                            cursorShape: Qt.PointingHandCursor
                            onClicked: mouse => {
                                if (mouse.button === Qt.RightButton) {
                                    Quickshell.execDetached(["wl-copy", fileCard.modelData.path]);
                                } else {
                                    Quickshell.execDetached(["xdg-open", fileCard.modelData.path]);
                                }
                            }
                        }

                        // Small remove badge on hover
                        Rectangle {
                            anchors.top: parent.top
                            anchors.right: parent.right
                            anchors.margins: -3
                            width: Math.round(18 * root.uiScale)
                            height: width
                            radius: width / 2
                            visible: cardMa.containsMouse || rmMa.containsMouse
                            color: Colours.palette.m3error

                            MaterialIcon {
                                anchors.centerIn: parent
                                text: "close"
                                color: "#ffffff"
                                fontStyle: Tokens.font.icon.small
                                fontScale: 0.65 * root.uiScale
                            }

                            MouseArea {
                                id: rmMa
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: root.removeItemRequested(fileCard.index)
                            }
                        }
                    }

                    StyledText {
                        Layout.fillWidth: true
                        horizontalAlignment: Text.AlignHCenter
                        elide: Text.ElideMiddle
                        text: fileCard.modelData.name
                        color: Qt.rgba(1, 1, 1, 0.85)
                        font.pixelSize: Math.round(10.5 * root.uiScale)
                    }
                }
            }
        }

        // Empty state
        ColumnLayout {
            anchors.centerIn: parent
            visible: root.items.length === 0
            spacing: Math.round(6 * root.uiScale)

            MaterialIcon {
                Layout.alignment: Qt.AlignHCenter
                text: "move_to_inbox"
                color: Qt.rgba(1, 1, 1, 0.35)
                fontStyle: Tokens.font.icon.large
                fontScale: root.uiScale
            }

            StyledText {
                Layout.alignment: Qt.AlignHCenter
                text: qsTr("Drop files onto the island or click +")
                color: Qt.rgba(1, 1, 1, 0.48)
                font.pixelSize: Math.round(12 * root.uiScale)
            }
        }
    }
}
