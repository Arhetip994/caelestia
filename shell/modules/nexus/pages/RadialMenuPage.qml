pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Quickshell
import Caelestia.Config
import qs.components
import qs.components.controls
import qs.services
import qs.modules.nexus.common

// Visual Kando-style Radial Menu Editor in Nexus.
// Edits ~/.config/caelestia/radial_menu.json live via RadialMenuStore.
PageBase {
    id: root

    title: qsTr("Радиальное меню")

    // Navigation path of submenu indices into RadialMenuStore.items
    property var pathIndices: []

    // Editor form state (editIndex === -1 means adding a new sector)
    property bool formOpen: false
    property int editIndex: -1
    property string formLabel: ""
    property string formSub: ""
    property string formIcon: "star"
    property string formType: "action" // "action" | "command" | "url" | "submenu"
    property string formAction: "screenshot"
    property string formCommand: ""
    property string formUrl: ""

    readonly property var quickIcons: [
        "screenshot_region", "qr_code_scanner", "document_scanner", "screen_record",
        "music_note", "play_arrow", "skip_next", "headphones",
        "wallpaper", "shuffle", "photo_library", "apps",
        "language", "folder", "terminal", "code",
        "sports_esports", "timer", "lock", "power_settings_new",
        "settings", "star", "bolt", "rocket_launch"
    ]

    readonly property var builtinActions: [
        { id: "screenshot", label: "Скриншот" },
        { id: "qr", label: "Скан QR" },
        { id: "ocr", label: "OCR текст" },
        { id: "search", label: "Поиск Lens" },
        { id: "record", label: "Запись видео" },
        { id: "recordGif", label: "Запись GIF" },
        { id: "mediaPlayPause", label: "Плей / Пауза" },
        { id: "mediaNext", label: "След. трек" },
        { id: "mediaPrev", label: "Пред. трек" },
        { id: "audioCycle", label: "Сменить звук" },
        { id: "audioMute", label: "Без звука" },
        { id: "wallRandom", label: "Случайные обои" },
        { id: "wallNext", label: "След. обои" },
        { id: "wallPrev", label: "Пред. обои" },
        { id: "wallPicker", label: "Пикер skwd" },
        { id: "wallPauseToggle", label: "Пауза обоев" },
        { id: "gamemode", label: "Игровой режим" },
        { id: "timer10", label: "Таймер 10м" },
        { id: "openNexus", label: "Открыть Nexus" },
        { id: "lock", label: "Блокировка" }
    ]

    function cloneTree(obj: var): var {
        return JSON.parse(JSON.stringify(obj || []));
    }

    function listAtPath(tree: var, path: var): var {
        let cur = tree;
        for (let i = 0; i < path.length; i++) {
            const idx = path[i];
            if (!cur || idx < 0 || idx >= cur.length)
                return [];
            if (!Array.isArray(cur[idx].items))
                cur[idx].items = [];
            cur = cur[idx].items;
        }
        return cur || [];
    }

    readonly property var currentItems: listAtPath(RadialMenuStore.items, root.pathIndices)

    readonly property string breadcrumbText: {
        const parts = [qsTr("Корень")];
        let cur = RadialMenuStore.items;
        for (let i = 0; i < root.pathIndices.length; i++) {
            const idx = root.pathIndices[i];
            if (!cur || idx < 0 || idx >= cur.length)
                break;
            parts.push(cur[idx].label || qsTr("Подменю"));
            cur = cur[idx].items || [];
        }
        return parts.join("  ›  ");
    }

    function typeBadge(node: var): string {
        if (!node)
            return "";
        if (node.type === "submenu")
            return qsTr("Подменю (%1)").arg(Array.isArray(node.items) ? node.items.length : 0);
        if (node.type === "command")
            return qsTr("Команда: %1").arg(node.command || "");
        if (node.type === "url")
            return qsTr("Ссылка: %1").arg(node.url || "");
        const hit = root.builtinActions.find(a => a.id === node.action);
        return qsTr("Действие: %1").arg(hit ? hit.label : (node.action || ""));
    }

    function openAddForm(): void {
        root.editIndex = -1;
        root.formLabel = "";
        root.formSub = "";
        root.formIcon = "star";
        root.formType = "action";
        root.formAction = "screenshot";
        root.formCommand = "";
        root.formUrl = "";
        root.formOpen = true;
    }

    function openEditForm(idx: int): void {
        const list = root.currentItems;
        if (idx < 0 || idx >= list.length)
            return;
        const n = list[idx];
        root.editIndex = idx;
        root.formLabel = n.label || "";
        root.formSub = n.sub || "";
        root.formIcon = n.icon || "star";
        root.formType = n.type || "action";
        root.formAction = n.action || "screenshot";
        root.formCommand = n.command || "";
        root.formUrl = n.url || "";
        root.formOpen = true;
    }

    function saveForm(): void {
        const lbl = root.formLabel.trim();
        if (!lbl)
            return;
        const tree = cloneTree(RadialMenuStore.items);
        const list = listAtPath(tree, root.pathIndices);

        const existing = (root.editIndex >= 0 && root.editIndex < list.length) ? list[root.editIndex] : null;
        const node = {
            id: existing?.id || ("custom_" + Date.now()),
            label: lbl,
            icon: root.formIcon.trim() || "star",
            type: root.formType
        };
        if (root.formSub.trim())
            node.sub = root.formSub.trim();

        if (root.formType === "action") {
            node.action = root.formAction;
        } else if (root.formType === "command") {
            node.command = root.formCommand.trim();
        } else if (root.formType === "url") {
            node.url = root.formUrl.trim();
        } else if (root.formType === "submenu") {
            node.items = (existing && Array.isArray(existing.items)) ? existing.items : [];
        }

        if (root.editIndex >= 0 && root.editIndex < list.length)
            list[root.editIndex] = node;
        else
            list.push(node);

        RadialMenuStore.setItems(tree);
        root.formOpen = false;
        root.editIndex = -1;
    }

    function moveSector(idx: int, delta: int): void {
        const tree = cloneTree(RadialMenuStore.items);
        const list = listAtPath(tree, root.pathIndices);
        const target = idx + delta;
        if (idx < 0 || idx >= list.length || target < 0 || target >= list.length)
            return;
        const tmp = list[idx];
        list[idx] = list[target];
        list[target] = tmp;
        RadialMenuStore.setItems(tree);
    }

    function deleteSector(idx: int): void {
        const tree = cloneTree(RadialMenuStore.items);
        const list = listAtPath(tree, root.pathIndices);
        if (idx < 0 || idx >= list.length)
            return;
        list.splice(idx, 1);
        RadialMenuStore.setItems(tree);
        if (root.editIndex === idx)
            root.formOpen = false;
    }

    function enterSubmenu(idx: int): void {
        const next = root.pathIndices.slice();
        next.push(idx);
        root.pathIndices = next;
        root.formOpen = false;
    }

    function goUp(): void {
        if (root.pathIndices.length === 0)
            return;
        const next = root.pathIndices.slice(0, -1);
        root.pathIndices = next;
        root.formOpen = false;
    }

    ColumnLayout {
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.top: parent.top
        width: root.cappedWidth
        spacing: Tokens.spacing.extraSmall / 2

        SectionHeader {
            first: true
            text: qsTr("Параметры кольца")
        }

        StepperRow {
            Layout.fillWidth: true
            first: true
            label: qsTr("Радиус кольца (px)")
            subtext: qsTr("Расстояние от центра до секторов радиального меню (Meta+Alt+Space)")
            value: RadialMenuStore.ringRadius
            from: 96
            to: 180
            stepSize: 4
            onMoved: v => RadialMenuStore.setRingRadius(Math.round(v))
        }

        RowButton {
            Layout.fillWidth: true
            icon: "donut_large"
            text: qsTr("Проверить радиальное меню")
            subtext: qsTr("Открыть кольцо прямо сейчас на позиции курсора")
            onClicked: Quickshell.execDetached(["qs", "-c", "caelestia", "ipc", "call", "radial", "toggle"])
        }

        RowButton {
            Layout.fillWidth: true
            last: true
            icon: "restart_alt"
            text: qsTr("Сбросить секторы по умолчанию")
            subtext: qsTr("Восстановить исходное дерево меню (Захват, Музыка, Обои, Приложения, Питание)")
            onClicked: {
                root.pathIndices = [];
                root.formOpen = false;
                RadialMenuStore.resetDefaults();
            }
        }

        SectionHeader {
            text: qsTr("Секторы: ") + root.breadcrumbText
        }

        // Back button when inside a submenu
        RowButton {
            Layout.fillWidth: true
            visible: root.pathIndices.length > 0
            first: true
            last: true
            icon: "arrow_back"
            text: qsTr("Назад на уровень выше")
            subtext: root.breadcrumbText
            onClicked: root.goUp()
        }

        // Current level sector rows
        Repeater {
            model: root.currentItems
            delegate: ConnectedRect {
                id: secCard

                required property var modelData
                required property int index

                Layout.fillWidth: true
                first: index === 0
                last: index === root.currentItems.length - 1
                implicitHeight: secRow.implicitHeight + Tokens.padding.medium * 2

                RowLayout {
                    id: secRow

                    anchors.fill: parent
                    anchors.margins: Tokens.padding.medium
                    anchors.leftMargin: Tokens.padding.largeIncreased
                    anchors.rightMargin: Tokens.padding.medium
                    spacing: Tokens.spacing.medium

                    Rectangle {
                        Layout.preferredWidth: 36
                        Layout.preferredHeight: 36
                        radius: Tokens.rounding.medium
                        color: Colours.palette.m3primaryContainer

                        MaterialIcon {
                            anchors.centerIn: parent
                            text: secCard.modelData.icon || "circle"
                            color: Colours.palette.m3onPrimaryContainer
                            fontStyle: Tokens.font.icon.small
                        }
                    }

                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: 2

                        StyledText {
                            Layout.fillWidth: true
                            elide: Text.ElideRight
                            text: secCard.modelData.label || ""
                            font: Tokens.font.body.medium
                            color: Colours.palette.m3onSurface
                        }

                        StyledText {
                            Layout.fillWidth: true
                            elide: Text.ElideRight
                            text: root.typeBadge(secCard.modelData)
                            font: NexusStyle.secondaryFont
                            color: Colours.palette.m3onSurfaceVariant
                        }
                    }

                    // Enter submenu button
                    Rectangle {
                        visible: secCard.modelData.type === "submenu"
                        Layout.preferredWidth: 32
                        Layout.preferredHeight: 32
                        radius: Tokens.rounding.small
                        color: openSubMa.containsMouse ? Colours.palette.m3primaryContainer : Colours.palette.m3surfaceContainerHigh

                        MaterialIcon {
                            anchors.centerIn: parent
                            text: "chevron_right"
                            color: Colours.palette.m3onSurface
                            fontStyle: Tokens.font.icon.small
                        }

                        MouseArea {
                            id: openSubMa
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: root.enterSubmenu(secCard.index)
                        }
                    }

                    // Move up
                    Rectangle {
                        Layout.preferredWidth: 30
                        Layout.preferredHeight: 30
                        radius: Tokens.rounding.small
                        opacity: secCard.index > 0 ? 1.0 : 0.35
                        color: upMa.containsMouse ? Colours.palette.m3surfaceContainerHighest : Colours.palette.m3surfaceContainerHigh

                        MaterialIcon {
                            anchors.centerIn: parent
                            text: "arrow_upward"
                            color: Colours.palette.m3onSurfaceVariant
                            fontStyle: Tokens.font.icon.small
                            fontScale: 0.85
                        }

                        MouseArea {
                            id: upMa
                            anchors.fill: parent
                            hoverEnabled: true
                            enabled: secCard.index > 0
                            cursorShape: Qt.PointingHandCursor
                            onClicked: root.moveSector(secCard.index, -1)
                        }
                    }

                    // Move down
                    Rectangle {
                        Layout.preferredWidth: 30
                        Layout.preferredHeight: 30
                        radius: Tokens.rounding.small
                        opacity: secCard.index < root.currentItems.length - 1 ? 1.0 : 0.35
                        color: downMa.containsMouse ? Colours.palette.m3surfaceContainerHighest : Colours.palette.m3surfaceContainerHigh

                        MaterialIcon {
                            anchors.centerIn: parent
                            text: "arrow_downward"
                            color: Colours.palette.m3onSurfaceVariant
                            fontStyle: Tokens.font.icon.small
                            fontScale: 0.85
                        }

                        MouseArea {
                            id: downMa
                            anchors.fill: parent
                            hoverEnabled: true
                            enabled: secCard.index < root.currentItems.length - 1
                            cursorShape: Qt.PointingHandCursor
                            onClicked: root.moveSector(secCard.index, 1)
                        }
                    }

                    // Edit sector
                    Rectangle {
                        Layout.preferredWidth: 30
                        Layout.preferredHeight: 30
                        radius: Tokens.rounding.small
                        color: editMa.containsMouse ? Colours.palette.m3surfaceContainerHighest : Colours.palette.m3surfaceContainerHigh

                        MaterialIcon {
                            anchors.centerIn: parent
                            text: "edit"
                            color: Colours.palette.m3onSurfaceVariant
                            fontStyle: Tokens.font.icon.small
                            fontScale: 0.85
                        }

                        MouseArea {
                            id: editMa
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: root.openEditForm(secCard.index)
                        }
                    }

                    // Delete sector
                    Rectangle {
                        Layout.preferredWidth: 30
                        Layout.preferredHeight: 30
                        radius: Tokens.rounding.small
                        color: delMa.containsMouse ? Colours.palette.m3errorContainer : Colours.palette.m3surfaceContainerHigh

                        MaterialIcon {
                            anchors.centerIn: parent
                            text: "delete"
                            color: delMa.containsMouse ? Colours.palette.m3onErrorContainer : Colours.palette.m3onSurfaceVariant
                            fontStyle: Tokens.font.icon.small
                            fontScale: 0.85
                        }

                        MouseArea {
                            id: delMa
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: root.deleteSector(secCard.index)
                        }
                    }
                }
            }
        }

        // Add new sector button
        RowButton {
            Layout.fillWidth: true
            Layout.topMargin: Tokens.spacing.small
            first: true
            last: true
            icon: "add_circle"
            text: qsTr("Добавить сектор на этот уровень")
            subtext: qsTr("Встроенное действие, команда терминала, ссылка или новое подменю")
            onClicked: root.openAddForm()
        }

        // Inline Add / Edit Sector Form
        ConnectedRect {
            visible: root.formOpen
            Layout.fillWidth: true
            Layout.topMargin: Tokens.spacing.small
            first: true
            last: true
            implicitHeight: formCol.implicitHeight + Tokens.padding.large * 2

            ColumnLayout {
                id: formCol

                anchors.fill: parent
                anchors.margins: Tokens.padding.large
                spacing: Tokens.spacing.medium

                StyledText {
                    text: root.editIndex >= 0 ? qsTr("Редактирование сектора") : qsTr("Новый сектор")
                    font: Tokens.font.title.small
                    color: Colours.palette.m3primary
                }

                // Label + Subtitle
                RowLayout {
                    Layout.fillWidth: true
                    spacing: Tokens.spacing.small

                    StyledTextField {
                        type: StyledTextField.Boxed
                        Layout.fillWidth: true
                        horizontalAlignment: TextInput.AlignLeft
                        text: root.formLabel
                        placeholderText: text.length === 0 ? qsTr("Название (напр. Терминал)") : ""
                        onTextChanged: root.formLabel = text
                    }

                    StyledTextField {
                        type: StyledTextField.Boxed
                        Layout.fillWidth: true
                        horizontalAlignment: TextInput.AlignLeft
                        text: root.formSub
                        placeholderText: text.length === 0 ? qsTr("Подпись (необязательно)") : ""
                        onTextChanged: root.formSub = text
                    }
                }

                // Icon input with live preview + quick picker
                RowLayout {
                    Layout.fillWidth: true
                    spacing: Tokens.spacing.small

                    Rectangle {
                        Layout.preferredWidth: 38
                        Layout.preferredHeight: 38
                        radius: Tokens.rounding.medium
                        color: Colours.palette.m3primaryContainer

                        MaterialIcon {
                            anchors.centerIn: parent
                            text: root.formIcon || "star"
                            color: Colours.palette.m3onPrimaryContainer
                            fontStyle: Tokens.font.icon.medium
                        }
                    }

                    StyledTextField {
                        type: StyledTextField.Boxed
                        Layout.fillWidth: true
                        horizontalAlignment: TextInput.AlignLeft
                        text: root.formIcon
                        placeholderText: text.length === 0 ? qsTr("Имя Material-иконки (напр. terminal)") : ""
                        onTextChanged: root.formIcon = text
                    }
                }

                Flow {
                    Layout.fillWidth: true
                    spacing: 6

                    Repeater {
                        model: root.quickIcons
                        delegate: Rectangle {
                            id: icoBtn

                            required property string modelData
                            readonly property bool picked: root.formIcon === modelData

                            width: 34
                            height: 34
                            radius: Tokens.rounding.small
                            color: icoBtn.picked
                                ? Colours.palette.m3primary
                                : (icoMa.containsMouse ? Colours.palette.m3surfaceContainerHighest : Colours.palette.m3surfaceContainerHigh)

                            MaterialIcon {
                                anchors.centerIn: parent
                                text: icoBtn.modelData
                                color: icoBtn.picked ? Colours.palette.m3onPrimary : Colours.palette.m3onSurface
                                fontStyle: Tokens.font.icon.small
                            }

                            MouseArea {
                                id: icoMa
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: root.formIcon = icoBtn.modelData
                            }
                        }
                    }
                }

                // Type selector chips
                StyledText {
                    text: qsTr("Тип сектора")
                    font: Tokens.font.label.medium
                    color: Colours.palette.m3onSurfaceVariant
                }

                RowLayout {
                    Layout.fillWidth: true
                    spacing: 6

                    Repeater {
                        model: [
                            { id: "action", label: qsTr("Действие") },
                            { id: "command", label: qsTr("Команда") },
                            { id: "url", label: qsTr("Ссылка") },
                            { id: "submenu", label: qsTr("Подменю") }
                        ]
                        delegate: Rectangle {
                            id: tChip

                            required property var modelData
                            readonly property bool active: root.formType === modelData.id

                            Layout.fillWidth: true
                            Layout.preferredHeight: 32
                            radius: Tokens.rounding.small
                            color: tChip.active
                                ? Colours.palette.m3primary
                                : (tChipMa.containsMouse ? Colours.palette.m3surfaceContainerHighest : Colours.palette.m3surfaceContainerHigh)

                            StyledText {
                                anchors.centerIn: parent
                                text: tChip.modelData.label
                                font: Tokens.font.label.small
                                color: tChip.active ? Colours.palette.m3onPrimary : Colours.palette.m3onSurface
                            }

                            MouseArea {
                                id: tChipMa
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: root.formType = tChip.modelData.id
                            }
                        }
                    }
                }

                // Built-in action picker (when type === "action")
                Flow {
                    visible: root.formType === "action"
                    Layout.fillWidth: true
                    spacing: 6

                    Repeater {
                        model: root.builtinActions
                        delegate: Rectangle {
                            id: actChip

                            required property var modelData
                            readonly property bool active: root.formAction === modelData.id

                            width: actLbl.implicitWidth + 18
                            height: 28
                            radius: Tokens.rounding.full
                            color: actChip.active
                                ? Colours.palette.m3primaryContainer
                                : (actChipMa.containsMouse ? Colours.palette.m3surfaceContainerHighest : Colours.palette.m3surfaceContainerHigh)
                            border.width: actChip.active ? 1 : 0
                            border.color: Colours.palette.m3primary

                            StyledText {
                                id: actLbl
                                anchors.centerIn: parent
                                text: actChip.modelData.label
                                font: Tokens.font.label.small
                                color: actChip.active ? Colours.palette.m3onPrimaryContainer : Colours.palette.m3onSurface
                            }

                            MouseArea {
                                id: actChipMa
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    root.formAction = actChip.modelData.id;
                                    if (!root.formLabel.trim())
                                        root.formLabel = actChip.modelData.label;
                                }
                            }
                        }
                    }
                }

                // Shell command input (when type === "command")
                StyledTextField {
                    visible: root.formType === "command"
                    type: StyledTextField.Boxed
                    Layout.fillWidth: true
                    horizontalAlignment: TextInput.AlignLeft
                    text: root.formCommand
                    placeholderText: text.length === 0 ? qsTr("Команда, напр.: dolphin или konsole") : ""
                    onTextChanged: root.formCommand = text
                }

                // URL input (when type === "url")
                StyledTextField {
                    visible: root.formType === "url"
                    type: StyledTextField.Boxed
                    Layout.fillWidth: true
                    horizontalAlignment: TextInput.AlignLeft
                    text: root.formUrl
                    placeholderText: text.length === 0 ? qsTr("https://github.com") : ""
                    onTextChanged: root.formUrl = text
                }

                // Save / Cancel buttons
                RowLayout {
                    Layout.fillWidth: true
                    spacing: Tokens.spacing.small

                    Rectangle {
                        Layout.fillWidth: true
                        Layout.preferredHeight: 36
                        radius: Tokens.rounding.medium
                        color: saveFormMa.containsMouse ? Qt.lighter(Colours.palette.m3primary, 1.08) : Colours.palette.m3primary

                        StyledText {
                            anchors.centerIn: parent
                            text: root.editIndex >= 0 ? qsTr("Сохранить изменения") : qsTr("Добавить сектор")
                            font: Tokens.font.label.medium
                            color: Colours.palette.m3onPrimary
                        }

                        MouseArea {
                            id: saveFormMa
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: root.saveForm()
                        }
                    }

                    Rectangle {
                        Layout.preferredWidth: 110
                        Layout.preferredHeight: 36
                        radius: Tokens.rounding.medium
                        color: cancelFormMa.containsMouse ? Colours.palette.m3surfaceContainerHighest : Colours.palette.m3surfaceContainerHigh

                        StyledText {
                            anchors.centerIn: parent
                            text: qsTr("Отмена")
                            font: Tokens.font.label.medium
                            color: Colours.palette.m3onSurface
                        }

                        MouseArea {
                            id: cancelFormMa
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: root.formOpen = false
                        }
                    }
                }
            }
        }
    }
}
