pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Caelestia.Config
import qs.components
import qs.components.controls
import qs.services

Item {
    id: root

    required property var controller
    required property var fence

    property point gridOrigin: Qt.point(0, 0)
    readonly property string fenceId: fence.id
    readonly property string key: "area/" + fenceId
    readonly property var geometry: controller.fenceGeometry(fence)
    readonly property int shownCol: geometry.col
    readonly property int shownRow: geometry.row
    readonly property int shownWidth: geometry.w
    readonly property int shownHeight: geometry.h
    readonly property bool isCollapsed: fence.collapsed === true
    readonly property real bgOpacity: (typeof fence.bgOpacity === "number" && Number.isFinite(fence.bgOpacity)) ? fence.bgOpacity : 0.14
    readonly property color accentColor: (fence.tint && fence.tint.length > 0) ? fence.tint : Colours.palette.m3primary
    readonly property int collapsedHeight: Tokens.padding.extraLargeIncreased + Tokens.padding.extraSmall * 2

    readonly property var tintSwatches: [
        { label: "Theme", value: "" },
        { label: "Teal", value: "#4fd1c5" },
        { label: "Blue", value: "#63b3ed" },
        { label: "Violet", value: "#b794f4" },
        { label: "Rose", value: "#f687b3" },
        { label: "Amber", value: "#f6ad55" },
        { label: "Neutral", value: "#a0aec0" }
    ]

    readonly property var opacitySteps: [0.0, 0.18, 0.42, 0.68]

    property int previewCol: -1
    property int previewRow: -1
    property int previewWidth: -1
    property int previewHeight: -1
    property bool hovered: false
    property bool renaming: false
    property bool styleOpen: false
    property string renameText: ""

    function beginRename(): void {
        if (controller.renameActive && controller.renamingDelegate !== root)
            controller.renamingDelegate.commitRename();
        controller.renamingDelegate = root;
        renameText = fence.name;
        renaming = true;
        renameField.forceActiveFocus();
        renameField.selectAll();
    }

    function commitRename(): void {
        if (!renaming)
            return;
        renaming = false;
        controller.finishRename(root);
        controller.renameFence(fenceId, renameText);
    }

    function cancelRename(): void {
        renaming = false;
        controller.finishRename(root);
    }

    x: gridOrigin.x + shownCol * controller.cellWidth
    y: gridOrigin.y + shownRow * controller.cellHeight
    width: shownWidth * controller.cellWidth
    height: isCollapsed
        ? (styleOpen ? collapsedHeight + styleBar.implicitHeight + Tokens.padding.extraSmall * 2 : collapsedHeight)
        : shownHeight * controller.cellHeight
    visible: controller.iconsEnabled
    Component.onDestruction: controller.finishRename(root)

    Behavior on x { Anim {} }
    Behavior on y { Anim {} }
    Behavior on width { Anim {} }
    Behavior on height { Anim {} }

    HoverHandler {
        onHoveredChanged: {
            root.hovered = hovered;
            if (!hovered && root.styleOpen)
                styleCloseTimer.restart();
            else
                styleCloseTimer.stop();
        }
    }

    Timer {
        id: styleCloseTimer
        interval: 2500
        onTriggered: {
            if (!root.hovered)
                root.styleOpen = false;
        }
    }

    // Fence body backdrop + tinted border
    StyledRect {
        anchors.fill: parent
        radius: Tokens.rounding.large
        color: root.bgOpacity > 0.005
            ? Qt.alpha(Colours.palette.m3surfaceContainerLowest, root.bgOpacity)
            : "transparent"
        border.width: 1
        border.color: Qt.alpha(root.accentColor, root.hovered || root.styleOpen ? 0.68 : 0.40)

        Behavior on border.color { ColorAnimation { duration: 160 } }
        Behavior on color { ColorAnimation { duration: 180 } }
    }

    // Header bar (drag anytime to move fence + member icons; middle-click rolls up; double-click renames)
    StyledRect {
        id: header

        readonly property int headerHeight: Tokens.padding.extraLargeIncreased

        x: Tokens.padding.extraSmall
        y: Tokens.padding.extraSmall
        width: Math.max(0, root.width - Tokens.padding.extraSmall * 2)
        height: headerHeight
        radius: Tokens.rounding.medium
        color: Qt.alpha(Colours.palette.m3surfaceContainerHigh, Math.max(0.55, root.bgOpacity + 0.25))
        border.width: 1
        border.color: Qt.alpha(root.accentColor, 0.28)

        MouseArea {
            property point pressPoint
            property int startCol
            property int startRow
            property bool moved: false

            anchors.fill: parent
            acceptedButtons: Qt.LeftButton | Qt.MiddleButton
            preventStealing: true
            enabled: !root.renaming
            cursorShape: pressed ? Qt.ClosedHandCursor : Qt.OpenHandCursor

            onPressed: mouse => {
                moved = false;
                if (mouse.button === Qt.MiddleButton) {
                    root.controller.toggleFenceCollapsed(root.fenceId);
                    return;
                }
                pressPoint = mapToItem(root.controller, mouse.x, mouse.y);
                startCol = root.shownCol;
                startRow = root.shownRow;
            }
            onPositionChanged: mouse => {
                if (!pressed || mouse.button === Qt.MiddleButton)
                    return;
                const p = mapToItem(root.controller, mouse.x, mouse.y);
                const dc = Math.round((p.x - pressPoint.x) / root.controller.cellWidth);
                const dr = Math.round((p.y - pressPoint.y) / root.controller.cellHeight);
                if (dc !== 0 || dr !== 0)
                    moved = true;
                root.previewCol = Math.max(0, Math.min(root.controller.cols - root.shownWidth, startCol + dc));
                root.previewRow = Math.max(0, Math.min(root.controller.rows - root.shownHeight, startRow + dr));
                root.controller.setFencePreview(root.fenceId, {
                    col: root.previewCol,
                    row: root.previewRow,
                    w: root.shownWidth,
                    h: root.shownHeight
                });
            }
            onReleased: mouse => {
                if (mouse.button === Qt.MiddleButton)
                    return;
                const col = root.previewCol;
                const row = root.previewRow;
                root.controller.clearFencePreview(root.fenceId);
                root.previewCol = -1;
                root.previewRow = -1;
                if (moved)
                    root.controller.moveFence(root.fenceId, col, row);
            }
            onCanceled: {
                root.controller.clearFencePreview(root.fenceId);
                root.previewCol = -1;
                root.previewRow = -1;
            }
            onDoubleClicked: mouse => {
                mouse.accepted = true;
                root.beginRename();
            }
        }

        // Accent dot on the left of title
        Rectangle {
            id: accentDot

            anchors.left: parent.left
            anchors.leftMargin: Tokens.padding.small
            anchors.verticalCenter: parent.verticalCenter
            width: 8
            height: 8
            radius: 4
            color: root.accentColor
        }

        StyledText {
            id: title

            anchors.left: accentDot.right
            anchors.right: headerActions.left
            anchors.leftMargin: Tokens.padding.small
            anchors.rightMargin: Tokens.padding.extraSmall
            anchors.verticalCenter: parent.verticalCenter
            visible: !root.renaming
            text: root.fence.name
            font: Tokens.font.label.medium
            color: Colours.palette.m3onSurface
            elide: Text.ElideRight
        }

        StyledTextField {
            id: renameField

            anchors.left: accentDot.right
            anchors.right: headerActions.left
            anchors.leftMargin: Tokens.padding.small
            anchors.rightMargin: Tokens.padding.extraSmall
            anchors.verticalCenter: parent.verticalCenter
            visible: root.renaming
            text: root.renameText
            horizontalPadding: Tokens.padding.extraSmall
            verticalPadding: Tokens.padding.extraSmall
            background.visible: false
            onTextEdited: root.renameText = text
            onAccepted: root.commitRename()
            onActiveFocusChanged: {
                if (!activeFocus && root.renaming)
                    root.commitRename();
            }
            Keys.onEscapePressed: root.cancelRename()
        }

        Row {
            id: headerActions

            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter
            anchors.rightMargin: Tokens.padding.extraSmall
            spacing: 2

            // Roll-up / Expand button
            StyledRect {
                width: header.height - Tokens.padding.extraSmall * 2
                height: width
                radius: Tokens.rounding.full
                color: "transparent"
                visible: root.hovered || root.isCollapsed || root.controller.widgetEditMode

                MaterialIcon {
                    anchors.centerIn: parent
                    text: root.isCollapsed ? "expand_more" : "expand_less"
                    color: root.isCollapsed ? root.accentColor : Colours.palette.m3onSurfaceVariant
                    fontStyle: Tokens.font.icon.small
                }

                StateLayer {
                    radius: parent.radius
                    onClicked: root.controller.toggleFenceCollapsed(root.fenceId)
                }
            }

            // Color & Opacity palette button
            StyledRect {
                width: header.height - Tokens.padding.extraSmall * 2
                height: width
                radius: Tokens.rounding.full
                color: root.styleOpen ? Qt.alpha(root.accentColor, 0.22) : "transparent"
                visible: root.hovered || root.styleOpen || root.controller.widgetEditMode

                MaterialIcon {
                    anchors.centerIn: parent
                    text: "palette"
                    color: root.styleOpen ? root.accentColor : Colours.palette.m3onSurfaceVariant
                    fontStyle: Tokens.font.icon.small
                }

                StateLayer {
                    radius: parent.radius
                    onClicked: root.styleOpen = !root.styleOpen
                }
            }

            // Close / Delete fence button
            StyledRect {
                width: header.height - Tokens.padding.extraSmall * 2
                height: width
                radius: Tokens.rounding.full
                color: "transparent"
                visible: root.hovered || root.controller.widgetEditMode

                MaterialIcon {
                    anchors.centerIn: parent
                    text: "close"
                    color: Colours.palette.m3onSurfaceVariant
                    fontStyle: Tokens.font.icon.small
                }

                StateLayer {
                    radius: parent.radius
                    onClicked: root.controller.removeFence(root.fenceId)
                }
            }
        }
    }

    // Inline color & opacity bar
    StyledRect {
        id: styleBar

        visible: root.styleOpen
        anchors.top: header.bottom
        anchors.topMargin: Tokens.padding.extraSmall
        anchors.left: header.left
        anchors.right: header.right
        implicitHeight: styleCol.implicitHeight + Tokens.padding.small * 2
        radius: Tokens.rounding.medium
        color: Qt.alpha(Colours.palette.m3surfaceContainerHighest, 0.92)
        border.width: 1
        border.color: Qt.alpha(root.accentColor, 0.35)
        z: 10

        ColumnLayout {
            id: styleCol

            anchors.left: parent.left
            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter
            anchors.margins: Tokens.padding.small
            spacing: Tokens.padding.extraSmall

            // Color swatches
            RowLayout {
                Layout.alignment: Qt.AlignHCenter
                spacing: 6

                Repeater {
                    model: root.tintSwatches

                    delegate: Rectangle {
                        required property var modelData

                        readonly property color swatchCol: modelData.value ? modelData.value : Colours.palette.m3primary
                        readonly property bool selected: (root.fence.tint || "") === modelData.value

                        Layout.preferredWidth: 18
                        Layout.preferredHeight: 18
                        radius: 9
                        color: swatchCol
                        border.width: selected ? 2 : 1
                        border.color: selected ? "#ffffff" : Qt.rgba(1, 1, 1, 0.25)

                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: root.controller.updateFenceStyle(root.fenceId, { tint: modelData.value })
                        }
                    }
                }
            }

            // Opacity pills
            RowLayout {
                Layout.alignment: Qt.AlignHCenter
                spacing: 4

                Repeater {
                    model: root.opacitySteps

                    delegate: Rectangle {
                        required property real modelData

                        readonly property bool selected: Math.abs(root.bgOpacity - modelData) < 0.05

                        implicitWidth: opLbl.implicitWidth + 12
                        implicitHeight: 20
                        radius: 10
                        color: selected ? root.accentColor : Qt.rgba(1, 1, 1, 0.08)

                        StyledText {
                            id: opLbl
                            anchors.centerIn: parent
                            text: Math.round(modelData * 100) + "%"
                            color: selected ? Colours.palette.m3onPrimary : Colours.palette.m3onSurface
                            font.pixelSize: 10
                            font.weight: Font.Bold
                        }

                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: root.controller.updateFenceStyle(root.fenceId, { bgOpacity: modelData })
                        }
                    }
                }
            }
        }
    }

    // Resize handle (visible on hover or edit mode when expanded)
    StyledRect {
        id: resizeHandle

        anchors.right: parent.right
        anchors.bottom: parent.bottom
        anchors.margins: Tokens.padding.small
        width: Tokens.padding.large
        height: width
        radius: Tokens.rounding.full
        color: Qt.alpha(Colours.palette.m3surfaceContainerHighest, 0.85)
        visible: !root.isCollapsed && (root.hovered || root.controller.widgetEditMode)

        MaterialIcon {
            anchors.centerIn: parent
            text: "drag_handle"
            rotation: -45
            color: Colours.palette.m3onSurfaceVariant
            fontStyle: Tokens.font.icon.small
        }

        MouseArea {
            property point pressPoint
            property int startWidth
            property int startHeight

            anchors.fill: parent
            cursorShape: Qt.SizeFDiagCursor
            preventStealing: true
            onPressed: mouse => {
                pressPoint = mapToItem(root.controller, mouse.x, mouse.y);
                startWidth = root.shownWidth;
                startHeight = root.shownHeight;
            }
            onPositionChanged: mouse => {
                if (!pressed)
                    return;
                const p = mapToItem(root.controller, mouse.x, mouse.y);
                root.previewWidth = Math.max(Math.min(2, root.controller.cols), Math.min(root.controller.cols - root.shownCol, startWidth + Math.round((p.x - pressPoint.x) / root.controller.cellWidth)));
                root.previewHeight = Math.max(Math.min(2, root.controller.rows), Math.min(root.controller.rows - root.shownRow, startHeight + Math.round((p.y - pressPoint.y) / root.controller.cellHeight)));
                root.controller.setFencePreview(root.fenceId, {
                    col: root.shownCol,
                    row: root.shownRow,
                    w: root.previewWidth,
                    h: root.previewHeight
                });
            }
            onReleased: {
                const w = root.previewWidth;
                const h = root.previewHeight;
                root.controller.clearFencePreview(root.fenceId);
                root.previewWidth = -1;
                root.previewHeight = -1;
                if (w > 0 && h > 0)
                    root.controller.resizeFence(root.fenceId, w, h);
            }
            onCanceled: {
                root.controller.clearFencePreview(root.fenceId);
                root.previewWidth = -1;
                root.previewHeight = -1;
            }
        }
    }
}
