pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Wayland
import Caelestia
import Caelestia.Config
import qs.components
import qs.services
import qs.utils
import qs.modules.nexus

Singleton {
    id: root

    property var openWindow: null
    property int lastPageIdx: 0
    property string lastSubPage: ""
    readonly property bool openWindowActive: root.openWindow !== null && root.openWindow.nexus.windowActive

    Timer {
        id: idleDestroyTimer

        interval: 60000
        repeat: false
        onTriggered: {
            if (root.openWindow && !root.openWindow.visible) {
                const win = root.openWindow;
                const st = win.nexus?.nState;
                if (st) {
                    root.lastPageIdx = st.currentPageIdx;
                    root.lastSubPage = st.subPageKeyStack.length > 0 ? st.subPageKeyStack[st.subPageKeyStack.length - 1] : "";
                }
                root.openWindow = null;
                win.destroy();
                Qt.callLater(() => {
                    gc();
                    CUtils.trimMemory();
                });
                Logger.mark("nexus=reclaimed");
            }
        }
    }

    function create(parent: Item, props: var): var {
        props = props || {};
        idleDestroyTimer.stop();
        if (root.openWindow) {
            const win = root.openWindow;
            if (props.initialPageIdx !== undefined) {
                const isKey = typeof props.initialPageIdx === "string";
                const pageIdx = isKey
                    ? PageRegistry.indexForKey(props.initialPageIdx)
                    : props.initialPageIdx;
                const subPage = props.initialSubPage || (isKey ? PageRegistry.defaultSubPageForKey(props.initialPageIdx) : "");
                win.nexus.nState.goToSubPage(pageIdx, String(subPage));
            }
            win.visible = true;
            Qt.callLater(win.raise);
            win.nexus.forceActiveFocus();
            Logger.mark("nexus=reused");
            return win;
        }
        const resolvedProps = Object.assign({}, props);
        if (resolvedProps.initialPageIdx === undefined) {
            resolvedProps.initialPageIdx = root.lastPageIdx;
            if (!resolvedProps.initialSubPage && root.lastSubPage)
                resolvedProps.initialSubPage = root.lastSubPage;
        } else if (typeof resolvedProps.initialPageIdx === "string") {
            const key = resolvedProps.initialPageIdx;
            resolvedProps.initialPageIdx = PageRegistry.indexForKey(key);
            if (!resolvedProps.initialSubPage)
                resolvedProps.initialSubPage = PageRegistry.defaultSubPageForKey(key);
        }

        const win = nexusComp.createObject(parent ?? dummy, resolvedProps);
        root.openWindow = win;
        if (win) {
            win.visible = true;
            Qt.callLater(win.raise);
        }
        Logger.mark("nexus=created");
        return win;
    }

    function close(): void {
        if (root.openWindow)
            root.openWindow.visible = false;
    }

    function goBack(): void {
        if (!root.openWindow)
            return;
        const state = root.openWindow.nexus.nState;
        if (state.subPageKeyStack.length > 0)
            state.closeSubPage();
    }

    QtObject {
        id: dummy
    }

    // Create on first use. Hiding the window keeps navigation state for subsequent opens.
    Component {
        id: nexusComp

        FloatingWindow {
            id: win

            property alias nexus: nexus
            property int initialPageIdx: 0
            property string initialSubPage: ""

            function raise(): void {
                const pageTitles = PageRegistry.pages.map(p => p.label);
                const target = Kwin.windowList.find(w => w.title === win.title || (pageTitles.includes(w.title) && w.class && w.class.includes("quickshell")));
                if (target?.address)
                    Kwin.focusWindow(target.address);
            }

            visible: true

            onVisibleChanged: {
                if (visible) {
                    idleDestroyTimer.stop();
                } else if (root.openWindow === win) {
                    const st = nexus?.nState;
                    if (st) {
                        root.lastPageIdx = st.currentPageIdx;
                        root.lastSubPage = st.subPageKeyStack.length > 0 ? st.subPageKeyStack[st.subPageKeyStack.length - 1] : "";
                    }
                    idleDestroyTimer.restart();
                }
            }

            onClosed: {
                if (root.openWindow === win)
                    root.openWindow = null;
                win.destroy();
            }

            Component.onDestruction: {
                Logger.mark("nexus=destroyed");
                if (root.openWindow === win)
                    root.openWindow = null;
            }

            color: Colours.tPalette.m3surface
            // Commented because nexus bg depends on the above
            // color: GlobalConfig.appearance.transparency.enabled ? Qt.alpha(Colours.tPalette.m3surface, 0) : Colours.tPalette.m3surface

            surfaceFormat.opaque: false

            BackgroundEffect.blurRegion: Region {
                Region { x: -10; y: -10; width: 1; height: 1 }
                Region { item: (GlobalConfig.appearance.transparency.enabled && GlobalConfig.appearance.blur) ? nexus : null }
            }

            implicitWidth: nexus.implicitWidth
            implicitHeight: nexus.implicitHeight

            minimumSize.width: Math.max(1050, Tokens.sizes.nexus.minWidth)
            minimumSize.height: Tokens.sizes.nexus.minHeight

            contentItem.Config.screen: screen ? screen.name : (Screens.activeScreen?.name ?? "")
            contentItem.Tokens.screen: screen ? screen.name : (Screens.activeScreen?.name ?? "")

            title: PageRegistry.pages[nexus.nState.currentPageIdx] ? PageRegistry.pages[nexus.nState.currentPageIdx].label : "Nexus"

            Nexus {
                id: nexus

                anchors.fill: parent
                initialPageIdx: win.initialPageIdx
                initialSubPage: win.initialSubPage
                nState.screen: win.screen ?? Screens.activeScreen ?? Screens.screens[0] ?? Quickshell.screens[0]
                nState.isWindow: true
                onClose: win.visible = false
            }

            Behavior on color {
                CAnim {}
            }
        }
    }
}
