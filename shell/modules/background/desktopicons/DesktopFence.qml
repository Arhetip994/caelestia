pragma ComponentBehavior: Bound

import QtQuick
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

    property int previewCol: -1
    property int previewRow: -1
    property int previewWidth: -1
    property int previewHeight: -1
    property bool hovered: false
    property bool renaming: false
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
    height: shownHeight * controller.cellHeight
    visible: controller.iconsEnabled
    Component.onDestruction: controller.finishRename(root)

    Behavior on x {
        Anim {}
    }
    Behavior on y {
        Anim {}
    }
    Behavior on width {
        Anim {}
    }
    Behavior on height {
        Anim {}
    }

    HoverHandler {
        onHoveredChanged: root.hovered = hovered
    }

    StyledRect {
        anchors.fill: parent
        radius: Tokens.rounding.large
        color: "transparent"
        border.width: 1
        border.color: Qt.alpha(Colours.palette.m3primary, 0.42)
    }

    StyledRect {
        id: header

        readonly property int headerHeight: Math.min(root.height, Tokens.padding.extraLargeIncreased)

        x: Tokens.padding.extraSmall
        y: Tokens.padding.extraSmall
        width: Math.max(0, root.width - Tokens.padding.extraSmall * 2)
        height: headerHeight
        radius: Tokens.rounding.medium
        color: Qt.alpha(Colours.palette.m3surfaceContainerHigh, 0.58)

        MouseArea {
            property point pressPoint
            property int startCol
            property int startRow
            property bool moved: false

            anchors.fill: parent
            acceptedButtons: Qt.LeftButton
            preventStealing: true
            enabled: !root.renaming
            cursorShape: root.controller.widgetEditMode ? Qt.OpenHandCursor : Qt.ArrowCursor
            onPressed: mouse => {
                moved = false;
                if (!root.controller.widgetEditMode)
                    return;
                pressPoint = mapToItem(root.controller, mouse.x, mouse.y);
                startCol = root.shownCol;
                startRow = root.shownRow;
            }
            onPositionChanged: mouse => {
                if (!pressed || !root.controller.widgetEditMode)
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
            onReleased: {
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

        StyledText {
            id: title

            anchors.left: parent.left
            anchors.right: removeButton.left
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

            anchors.left: parent.left
            anchors.right: removeButton.left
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

        StyledRect {
            id: removeButton

            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter
            anchors.rightMargin: Tokens.padding.extraSmall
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

    StyledRect {
        id: resizeHandle

        anchors.right: parent.right
        anchors.bottom: parent.bottom
        anchors.margins: Tokens.padding.small
        width: Tokens.padding.large
        height: width
        radius: Tokens.rounding.full
        color: Qt.alpha(Colours.palette.m3surfaceContainerHighest, 0.8)
        visible: root.controller.widgetEditMode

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
