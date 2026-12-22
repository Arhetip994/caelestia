pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Quickshell
import Caelestia.Config
import qs.components
import qs.components.controls
import qs.components.filedialog
import qs.services
import qs.utils
import qs.modules.nexus.common

PageBase {
    id: root

    readonly property bool isSkwd: Wallpapers.hasSkwd && Config.background.wallpaperEngine !== "quickshell"
    property string pendingWallpaperScreen: ""
    property var expandedBarModules: ({})

    readonly property var barModuleDefs: [
        { id: "logo", label: qsTr("Logo / launcher") },
        { id: "workspaces", label: qsTr("Workspaces") },
        { id: "greeter", label: qsTr("Greeting") },
        { id: "dock", label: qsTr("Open windows / dock") },
        { id: "tray", label: qsTr("System tray") },
        { id: "media", label: qsTr("Media player") },
        { id: "weather", label: qsTr("Weather") },
        { id: "clock", label: qsTr("Clock") },
        { id: "statusIcons", label: qsTr("Status icons") },
        { id: "power", label: qsTr("Power button") },
        { id: "notes", label: qsTr("Notes") },
        { id: "performance", label: qsTr("Resource monitor") }
    ]

    readonly property list<MenuItem> barPresetItems: [
        MenuItem { text: qsTr("Use global layout"); value: "global" },
        MenuItem { text: qsTr("Minimal (Workspaces, Windows, Clock)"); value: "minimal" },
        MenuItem { text: qsTr("Compact (Workspaces, Windows, Clock, Power)"); value: "compact" },
        MenuItem { text: qsTr("Clock & Windows only"); value: "clockDock" }
    ]

    property FileDialog screenWallpaperDialog: FileDialog {
        title: qsTr("Wallpaper for %1").arg(root.pendingWallpaperScreen)
        filterLabel: qsTr("Media files")
        filters: Images.validImageExtensions.concat(Images.validVideoExtensions)
        onAccepted: path => root.applyScreenWallpaper(root.pendingWallpaperScreen, path)
    }

    readonly property list<MenuItem> scaleItems: [
        MenuItem { text: "100%"; value: "1" },
        MenuItem { text: "125%"; value: "1.25" },
        MenuItem { text: "150%"; value: "1.5" },
        MenuItem { text: "160%"; value: "1.6" },
        MenuItem { text: "170%"; value: "1.7" },
        MenuItem { text: "175%"; value: "1.75" },
        MenuItem { text: "200%"; value: "2" },
        MenuItem { text: "250%"; value: "2.5" },
        MenuItem { text: "300%"; value: "3" }
    ]

    readonly property list<MenuItem> rotationItems: [
        MenuItem { text: qsTr("Normal"); value: 1 },
        MenuItem { text: qsTr("Left"); value: 2 },
        MenuItem { text: qsTr("Upside down"); value: 4 },
        MenuItem { text: qsTr("Right"); value: 8 }
    ]

    readonly property list<MenuItem> desktopIconItems: [
        MenuItem { text: qsTr("Hidden"); value: false },
        MenuItem { text: qsTr("Shown"); value: true }
    ]

    readonly property list<MenuItem> useGlobalDesktopIconItems: [
        MenuItem {
            text: qsTr("Use global setting")
            activeText: GlobalConfig.background.desktopIconsEnabled ? qsTr("Shown") : qsTr("Hidden")
        }
    ]

    readonly property list<MenuItem> barPositionItems: [
        MenuItem { text: qsTr("Top"); value: "top" },
        MenuItem { text: qsTr("Bottom"); value: "bottom" },
        MenuItem { text: qsTr("Left"); value: "left" },
        MenuItem { text: qsTr("Right"); value: "right" }
    ]

    readonly property list<MenuItem> useGlobalBarPositionItems: [
        MenuItem {
            text: qsTr("Use global setting")
            activeText: {
                const pos = GlobalConfig.bar.position;
                const found = root.barPositionItems.find(i => i.value === pos);
                return found ? found.text : pos;
            }
        }
    ]

    readonly property list<MenuItem> dockEnabledItems: [
        MenuItem { text: qsTr("Disabled"); value: false },
        MenuItem { text: qsTr("Enabled"); value: true }
    ]

    readonly property list<MenuItem> useGlobalDockItems: [
        MenuItem {
            text: qsTr("Use global setting")
            activeText: GlobalConfig.dockPanel.enabled ? qsTr("Enabled") : qsTr("Disabled")
        }
    ]

    readonly property list<MenuItem> scalingItems: [
        MenuItem { text: qsTr("Crop"); value: Image.PreserveAspectCrop },
        MenuItem { text: qsTr("Fit"); value: Image.PreserveAspectFit },
        MenuItem { text: qsTr("Stretch"); value: Image.Stretch }
    ]

    function targetDpi(diagonalInches: real): real {
        const distance = Math.max(30, 40 + 2.2 * (diagonalInches - 13.5));
        return 96 * 63 / distance;
    }

    function scaleItem(output: var): MenuItem {
        const value = String(output.scale);
        return root.scaleItems.find(item => item.value === value) ?? null;
    }

    function rotationItem(output: var): MenuItem {
        return root.rotationItems.find(item => item.value === output.rotation) ?? null;
    }

    function currentMode(output: var): var {
        return Displays.modesFor(output).find(mode => String(mode.id) === String(output.currentModeId)) ?? null;
    }

    function currentModeLabel(output: var): string {
        const mode = root.currentMode(output);
        return mode ? Displays.modeLabel(mode) : qsTr("Unknown mode");
    }

    function recommendedScaleItem(output: var): MenuItem {
        const mode = root.currentMode(output);
        const sizeMm = output?.sizeMM;
        const pixels = mode ? Math.hypot(mode.size.width, mode.size.height) : 0;
        const millimetres = sizeMm ? Math.hypot(sizeMm.width, sizeMm.height) : 0;
        if (pixels === 0 || millimetres === 0)
            return null;

        const inches = millimetres / 25.4;
        const ideal = pixels / inches / root.targetDpi(inches);
        let best = root.scaleItems[0];
        for (let i = 1; i < root.scaleItems.length; i++) {
            const candidate = root.scaleItems[i];
            if (Math.abs(Number(candidate.value) - ideal) < Math.abs(Number(best.value) - ideal))
                best = candidate;
        }
        return best;
    }

    function isBarHiddenOn(screenName: string): bool {
        const list = GlobalConfig.bar.excludedScreens || [];
        return list.indexOf(screenName) !== -1;
    }

    function setBarVisibleOn(screenName: string, visible: bool): void {
        const list = (GlobalConfig.bar.excludedScreens || []).slice();
        const idx = list.indexOf(screenName);
        if (visible && idx !== -1)
            list.splice(idx, 1);
        else if (!visible && idx === -1)
            list.push(screenName);
        GlobalConfig.bar.excludedScreens = list;
        GlobalConfig.save();
    }

    function chooseScreenWallpaper(screenName: string): void {
        root.pendingWallpaperScreen = screenName;
        screenWallpaperDialog.open();
    }

    function applyScreenWallpaper(screenName: string, path: string): void {
        if (!screenName || !path)
            return;
        if (root.isSkwd) {
            Quickshell.execDetached(["skwd-helm", "apply", path, "-o", screenName]);
        } else {
            if (!GlobalConfig.background.perScreenWallpapers) {
                GlobalConfig.background.perScreenWallpapers = true;
                GlobalConfig.save();
            }
            Wallpapers.setScreenWallpaper(screenName, path);
        }
    }

    function screenWallpaperLabel(screenName: string): string {
        if (root.isSkwd)
            return qsTr("Apply image or video via skwd-helm (-o %1)").arg(screenName);
        const p = Wallpapers.screenPaths[screenName] || "";
        if (!p)
            return qsTr("Using shared wallpaper");
        const parts = p.split("/");
        return parts[parts.length - 1] || p;
    }

    function openSkwdPicker(screenName: string): void {
        if (screenName) {
            Quickshell.execDetached(["python3", Quickshell.shellPath("scripts/skwd_pick_for_monitor.py"), screenName]);
            return;
        }
        const script =
            'if ! command -v skwd-helm >/dev/null 2>&1; then ' +
            '    command -v skwd-wall-v2 >/dev/null 2>&1 && exec skwd-wall-v2 || exec skwd-wall; ' +
            '    exit 0; ' +
            'fi; ' +
            'if ! skwd-helm ui state >/dev/null 2>&1; then ' +
            '    (command -v skwd-wall-v2 >/dev/null 2>&1 && setsid skwd-wall-v2 </dev/null >/dev/null 2>&1 || setsid skwd-wall </dev/null >/dev/null 2>&1) & ' +
            '    for i in $(seq 1 30); do ' +
            '        sleep 0.1; ' +
            '        if skwd-helm ui state >/dev/null 2>&1; then break; fi; ' +
            '    done; ' +
            'fi; ' +
            'skwd-helm ui show >/dev/null 2>&1 || true;';
        Launch.exec(["sh", "-c", script]);
    }

    function applySkwdRandom(screenName: string): void {
        if (screenName)
            Quickshell.execDetached(["skwd-helm", "random", "-o", screenName]);
    }

    function applySkwdNext(screenName: string): void {
        if (screenName)
            Quickshell.execDetached(["skwd-helm", "next", "-o", screenName]);
    }

    function isBarModuleEnabled(entries: var, moduleId: string): bool {
        const list = entries || [];
        const found = list.find(e => e && e.id === moduleId);
        return found ? Boolean(found.enabled) : false;
    }

    function setBarModuleEnabled(screenName: string, moduleId: string, enabled: bool): void {
        const sc = GlobalConfig.forScreen(screenName);
        if (!sc)
            return;
        const base = (sc.bar.entries && sc.bar.entries.length > 0 ? sc.bar.entries : GlobalConfig.bar.entries) || [];
        let found = false;
        const next = base.map(e => {
            const copy = Object.assign({}, e);
            if (copy.id === moduleId) {
                copy.enabled = enabled;
                found = true;
            }
            return copy;
        });
        if (!found)
            next.push({ id: moduleId, enabled: enabled, zone: "right" });
        sc.bar.entries = next;
        GlobalConfig.save();
    }

    function applyBarPreset(screenName: string, presetKey: string): void {
        const sc = GlobalConfig.forScreen(screenName);
        if (!sc)
            return;
        if (presetKey === "global") {
            sc.bar.resetOption("entries");
            GlobalConfig.save();
            return;
        }
        const presetMap = {
            minimal: ["workspaces", "dock", "clock"],
            compact: ["workspaces", "dock", "clock", "power"],
            clockDock: ["dock", "clock"]
        };
        const enabledIds = presetMap[presetKey] || [];
        const base = GlobalConfig.bar.entries || [];
        const next = base.map(e => {
            const copy = Object.assign({}, e);
            if (copy.id && !String(copy.id).startsWith("statusIcon:"))
                copy.enabled = enabledIds.includes(copy.id);
            return copy;
        });
        sc.bar.entries = next;
        GlobalConfig.save();
    }

    function toggleBarModulesExpanded(screenName: string): void {
        const next = Object.assign({}, root.expandedBarModules);
        next[screenName] = !next[screenName];
        root.expandedBarModules = next;
    }

    function resetMonitorOverrides(screenName: string): void {
        const sc = GlobalConfig.forScreen(screenName);
        if (sc) {
            sc.background.resetOption("desktopIconsEnabled");
            sc.bar.resetOption("position");
            sc.bar.resetOption("scale");
            sc.bar.resetOption("entries");
            sc.bar.resetOption("islands");
            sc.bar.resetOption("dodgeWindows");
            sc.dockPanel.resetOption("enabled");
            sc.border.resetOption("thickness");
        }
        setBarVisibleOn(screenName, true);
        if (!root.isSkwd) {
            Wallpapers.setScreenWallpaper(screenName, "");
            Wallpapers.setScreenFillMode(screenName, -1);
        }
        GlobalConfig.save();
    }

    title: qsTr("Displays")

    Component.onCompleted: Displays.refresh()

    ColumnLayout {
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.top: parent.top
        width: root.cappedWidth
        spacing: Tokens.spacing.extraSmall / 2

        StyledText {
            Layout.fillWidth: true
            visible: !Displays.available
            text: qsTr("This machine has no kscreen-doctor, so the shell can neither read nor change the screen setup. Install Plasma's kscreen package to manage displays here.")
            color: Colours.palette.m3onSurfaceVariant
            font: NexusStyle.secondaryFont
            wrapMode: Text.Wrap
        }

        Repeater {
            model: Displays.connected

            delegate: ColumnLayout {
                id: outputSection

                required property var modelData
                required property int index

                readonly property var output: outputSection.modelData
                readonly property var screenConfig: GlobalConfig.forScreen(outputSection.output.name)

                Layout.fillWidth: true
                spacing: Tokens.spacing.extraSmall / 2

                SectionHeader {
                    first: index === 0
                    text: outputSection.output.enabled ? outputSection.output.name : qsTr("%1 (off)").arg(outputSection.output.name)
                }

                ToggleRow {
                    first: true
                    text: qsTr("Enabled")
                    subtext: Displays.enabled.length > 1 || !outputSection.output.enabled ? qsTr("Drives a picture for this screen") : qsTr("The last enabled screen has to stay on")
                    checked: outputSection.output.enabled
                    enabled: Displays.enabled.length > 1 || !outputSection.output.enabled
                    onToggled: Displays.setEnabled(outputSection.output.name, checked)
                }

                NavRow {
                    icon: "aspect_ratio"
                    label: qsTr("Resolution & refresh rate")
                    status: root.currentModeLabel(outputSection.output)
                    onClicked: {
                        root.nState.selectedOutput = outputSection.output.name;
                        root.nState.openSubPage("displayModes");
                    }
                }

                SelectRow {
                    label: qsTr("Scale")
                    subtext: qsTr("How large everything is drawn")
                    menuItems: root.scaleItems
                    active: root.scaleItem(outputSection.output)
                    recommended: root.recommendedScaleItem(outputSection.output)
                    fallbackText: `${Math.round(outputSection.output.scale * 100)}%`
                    onSelected: item => Displays.setScale(outputSection.output.name, Number(item.value))
                }

                SelectRow {
                    label: qsTr("Rotation")
                    subtext: qsTr("Turn the picture to match how the screen stands")
                    menuItems: root.rotationItems
                    active: root.rotationItem(outputSection.output)
                    fallbackText: Displays.rotationName(outputSection.output.rotation)
                    last: !Displays.supportsHdr(outputSection.output)
                    onSelected: item => Displays.setRotation(outputSection.output.name, item.value)
                }

                ToggleRow {
                    last: true
                    visible: Displays.supportsHdr(outputSection.output)
                    text: qsTr("HDR")
                    subtext: qsTr("High dynamic range, and the wide colour gamut that goes with it")
                    checked: Boolean(outputSection.output.hdr)
                    onToggled: Displays.setHdr(outputSection.output.name, checked)
                }

                SectionHeader {
                    text: qsTr("Shell & wallpaper on %1").arg(outputSection.output.name)
                }

                RowButton {
                    first: true
                    icon: "wallpaper"
                    text: qsTr("Wallpaper for %1").arg(outputSection.output.name)
                    subtext: root.screenWallpaperLabel(outputSection.output.name)
                    trailingIcon: "folder_open"
                    onClicked: root.chooseScreenWallpaper(outputSection.output.name)
                }

                RowButton {
                    visible: root.isSkwd
                    icon: "shuffle"
                    text: qsTr("Random skwd wallpaper on %1").arg(outputSection.output.name)
                    subtext: qsTr("Pick a random wallpaper from skwd-wall library for this monitor")
                    trailingIcon: "casino"
                    onClicked: root.applySkwdRandom(outputSection.output.name)
                }

                RowButton {
                    visible: root.isSkwd
                    icon: "skip_next"
                    text: qsTr("Next skwd wallpaper on %1").arg(outputSection.output.name)
                    subtext: qsTr("Switch to the next wallpaper in skwd-wall on this monitor")
                    trailingIcon: "arrow_forward"
                    onClicked: root.applySkwdNext(outputSection.output.name)
                }

                RowButton {
                    visible: root.isSkwd
                    icon: "photo_library"
                    text: qsTr("Open skwd-wall picker for %1").arg(outputSection.output.name)
                    subtext: qsTr("Pick from skwd-wall gallery without changing other monitors")
                    trailingIcon: "open_in_new"
                    onClicked: root.openSkwdPicker(outputSection.output.name)
                }

                SelectRow {
                    visible: !root.isSkwd && Boolean(Wallpapers.screenPaths[outputSection.output.name])
                    label: qsTr("Wallpaper scaling")
                    subtext: qsTr("Fit mode for this monitor's wallpaper")
                    menuItems: root.scalingItems
                    active: {
                        const m = Wallpapers.fillModeFor(outputSection.output.name);
                        const eff = m >= 0 ? m : Config.background.wallpaperFillMode;
                        return root.scalingItems.find(i => i.value === eff) ?? root.scalingItems[0];
                    }
                    onSelected: item => Wallpapers.setScreenFillMode(outputSection.output.name, item.value)
                }

                ToggleRow {
                    text: qsTr("Show taskbar")
                    subtext: qsTr("Display the Caelestia bar on this monitor")
                    checked: !root.isBarHiddenOn(outputSection.output.name)
                    onToggled: root.setBarVisibleOn(outputSection.output.name, checked)
                }

                SelectRow {
                    readonly property bool hasOverride: outputSection.screenConfig.bar.overrides.includes("position")

                    label: qsTr("Taskbar position")
                    subtext: qsTr("Override bar edge for this monitor")
                    enabled: !root.isBarHiddenOn(outputSection.output.name)
                    menuItems: hasOverride ? root.barPositionItems.concat(root.useGlobalBarPositionItems) : root.barPositionItems
                    active: hasOverride
                        ? root.barPositionItems.find(i => i.value === outputSection.screenConfig.bar.position)
                        : root.barPositionItems.find(i => i.value === GlobalConfig.bar.position)
                    onSelected: item => {
                        if (item === root.useGlobalBarPositionItems[0])
                            outputSection.screenConfig.bar.resetOption("position");
                        else
                            outputSection.screenConfig.bar.position = item.value;
                        GlobalConfig.save();
                    }
                }

                StepperRow {
                    label: qsTr("Taskbar scale")
                    subtext: qsTr("Independent bar scale multiplier for this monitor")
                    enabled: !root.isBarHiddenOn(outputSection.output.name)
                    reset: ({ node: outputSection.screenConfig.bar, setting: "scale" })
                    value: outputSection.screenConfig.bar.scale
                    from: 0.7
                    to: 1.5
                    stepSize: 0.05
                    onMoved: v => {
                        outputSection.screenConfig.bar.scale = Math.round(v * 100) / 100;
                        GlobalConfig.save();
                    }
                }

                ToggleRow {
                    text: qsTr("Floating islands style")
                    subtext: qsTr("Separate taskbar pills with gaps on this monitor")
                    enabled: !root.isBarHiddenOn(outputSection.output.name)
                    reset: ({ node: outputSection.screenConfig.bar, setting: "islands" })
                    checked: outputSection.screenConfig.bar.islands
                    onToggled: {
                        outputSection.screenConfig.bar.islands = checked;
                        GlobalConfig.save();
                    }
                }

                ToggleRow {
                    text: qsTr("Auto-hide taskbar (dodge windows)")
                    subtext: qsTr("Hide the bar when windows approach it on this monitor")
                    enabled: !root.isBarHiddenOn(outputSection.output.name)
                    reset: ({ node: outputSection.screenConfig.bar, setting: "dodgeWindows" })
                    checked: outputSection.screenConfig.bar.dodgeWindows
                    onToggled: {
                        outputSection.screenConfig.bar.dodgeWindows = checked;
                        GlobalConfig.save();
                    }
                }

                SelectRow {
                    readonly property bool hasEntriesOverride: outputSection.screenConfig.bar.overrides.includes("entries")

                    label: qsTr("Taskbar preset for %1").arg(outputSection.output.name)
                    subtext: hasEntriesOverride
                        ? qsTr("Custom per-monitor module set is active")
                        : qsTr("Apply a quick module preset for this monitor without affecting others")
                    enabled: !root.isBarHiddenOn(outputSection.output.name)
                    menuItems: root.barPresetItems
                    active: hasEntriesOverride ? null : root.barPresetItems[0]
                    fallbackText: qsTr("Custom")
                    onSelected: item => root.applyBarPreset(outputSection.output.name, item.value)
                }

                RowButton {
                    icon: "view_column"
                    text: qsTr("Customize taskbar modules on %1").arg(outputSection.output.name)
                    subtext: root.expandedBarModules[outputSection.output.name]
                        ? qsTr("Click to collapse per-monitor module switches")
                        : qsTr("Show or hide individual bar modules independently on this monitor")
                    enabled: !root.isBarHiddenOn(outputSection.output.name)
                    trailingIcon: root.expandedBarModules[outputSection.output.name] ? "expand_less" : "expand_more"
                    onClicked: root.toggleBarModulesExpanded(outputSection.output.name)
                }

                Repeater {
                    model: (!root.isBarHiddenOn(outputSection.output.name) && root.expandedBarModules[outputSection.output.name])
                        ? root.barModuleDefs
                        : []

                    delegate: ToggleRow {
                        required property var modelData

                        text: modelData.label
                        checked: root.isBarModuleEnabled(outputSection.screenConfig.bar.entries, modelData.id)
                        onToggled: root.setBarModuleEnabled(outputSection.output.name, modelData.id, checked)
                    }
                }

                SelectRow {
                    readonly property bool hasOverride: outputSection.screenConfig.background.overrides.includes("desktopIconsEnabled")

                    label: qsTr("Desktop icons")
                    subtext: qsTr("Choose whether desktop icons appear on this monitor")
                    menuItems: hasOverride ? root.desktopIconItems.concat(root.useGlobalDesktopIconItems) : root.desktopIconItems
                    active: hasOverride
                        ? root.desktopIconItems.find(item => item.value === outputSection.screenConfig.background.desktopIconsEnabled)
                        : root.desktopIconItems.find(item => item.value === GlobalConfig.background.desktopIconsEnabled)
                    onSelected: item => {
                        if (item === root.useGlobalDesktopIconItems[0])
                            outputSection.screenConfig.background.resetOption("desktopIconsEnabled");
                        else
                            outputSection.screenConfig.background.desktopIconsEnabled = item.value;
                        GlobalConfig.save();
                    }
                }

                SelectRow {
                    readonly property bool hasOverride: outputSection.screenConfig.dockPanel.overrides.includes("enabled")

                    label: qsTr("Standalone dock")
                    subtext: qsTr("Show or hide the standalone dock on this monitor")
                    menuItems: hasOverride ? root.dockEnabledItems.concat(root.useGlobalDockItems) : root.dockEnabledItems
                    active: hasOverride
                        ? root.dockEnabledItems.find(item => item.value === outputSection.screenConfig.dockPanel.enabled)
                        : root.dockEnabledItems.find(item => item.value === GlobalConfig.dockPanel.enabled)
                    onSelected: item => {
                        if (item === root.useGlobalDockItems[0])
                            outputSection.screenConfig.dockPanel.resetOption("enabled");
                        else
                            outputSection.screenConfig.dockPanel.enabled = item.value;
                        GlobalConfig.save();
                    }
                }

                StepperRow {
                    label: qsTr("Screen border thickness")
                    subtext: qsTr("Frame thickness in pixels on this monitor (0 = borderless)")
                    reset: ({ node: outputSection.screenConfig.border, setting: "thickness" })
                    value: outputSection.screenConfig.border.thickness
                    from: 0
                    to: 30
                    stepSize: 1
                    onMoved: v => {
                        outputSection.screenConfig.border.thickness = Math.round(v);
                        GlobalConfig.save();
                    }
                }

                RowButton {
                    last: true
                    icon: "restart_alt"
                    text: qsTr("Reset %1 overrides").arg(outputSection.output.name)
                    subtext: qsTr("Return all shell settings on this monitor to global defaults")
                    trailingIcon: "refresh"
                    onClicked: root.resetMonitorOverrides(outputSection.output.name)
                }
            }
        }

        SectionHeader {
            text: qsTr("Related settings")
        }

        RelatedRow {
            first: true
            last: true
            nState: root.nState
            pageKey: "appearance"
            subPage: "wallpaperSettings"
            icon: "wallpaper"
            label: qsTr("Wallpaper settings")
            status: qsTr("Set a different wallpaper and scaling for each monitor")
        }

        SectionHeader {
            text: qsTr("Input")
        }

        NavRow {
            first: true
            icon: "mouse"
            label: qsTr("Mouse & touchpad")
            status: qsTr("Speed, tap to click, natural scrolling")
            onClicked: Launch.kcm("kcm_touchpad")
        }

        NavRow {
            last: true
            icon: "keyboard"
            label: qsTr("Keyboard")
            status: qsTr("Repeat rate, layouts, advanced settings")
            onClicked: Launch.kcm("kcm_keyboard")
        }
    }
}
