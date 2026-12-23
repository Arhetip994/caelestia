pragma Singleton

import QtQuick
import QtQuick.Layouts
import Quickshell.Bluetooth
import Caelestia
import Caelestia.Config
import qs.components
import qs.services
import qs.modules.nexus.common
import qs.modules.nexus.pages
// Register sibling types used by dynamically loaded desktop and taskbar pages.
import qs.modules.nexus.pages.desktop
import qs.modules.nexus.pages.panels.taskbar

QtObject {
    id: root

    readonly property Component hubPageComp: Component {
        CategoryHubPage {}
    }

    readonly property SubPage hubSubPage: SubPage {
        key: "hub"
        component: root.hubPageComp
    }

    readonly property Component placeholderComp: Component {
        PlaceholderComp {}
    }

    readonly property list<Category> categories: [
        Category {
            categoryIdx: 0
            key: "appearance"
            label: qsTr("Appearance")
            icon: "palette"
            description: qsTr("Wallpapers, colors, themes")
            defaultPage: "wallpaperSelect"

            Page {
                key: "wallpaperSelect"
                label: qsTr("Wallpapers")
                icon: "wallpaper"
                section: qsTr("Wallpaper")
                status: qsTr("Browse and select wallpapers")
                description: qsTr("Browse local wallpapers, online sources, and collections")
                keywords: ["wallpaper", "background", "image", "photo"]
                component: Qt.resolvedUrl("pages/wallandstyle/WallpaperSelect.qml").toString()

                SubPage {
                    key: "wallpaperCategory"
                    label: qsTr("Wallpaper Category")
                    keywords: ["category", "collection", "tags"]
                    component: Qt.resolvedUrl("pages/wallandstyle/WallpaperCategory.qml").toString()
                }
                SubPage {
                    key: "wallhaven"
                    label: qsTr("Wallhaven")
                    keywords: ["wallhaven", "download", "online", "search"]
                    component: Qt.resolvedUrl("pages/wallandstyle/WallhavenPage.qml").toString()
                }
            }

            Page {
                key: "libraryAndCommunity"
                label: qsTr("Library & Components")
                icon: "cloud_download"
                section: qsTr("Wallpaper")
                status: qsTr("Wallhaven, online wallpapers, tags and filters")
                description: qsTr("Community wallpaper sources, tag filters, and downloads")
                keywords: ["library", "community", "wallhaven", "online", "tags"]
                component: Qt.resolvedUrl("pages/wallandstyle/LibraryAndCommunityPage.qml").toString()
            }

            Page {
                key: "wallpaperSettings"
                label: qsTr("Wallpaper Settings")
                icon: "settings_suggest"
                section: qsTr("Wallpaper")
                status: Wallpapers.hasSkwd ? qsTr("Configure wallpaper engine, mixer, and effects") : qsTr("Configure scaling, recoloring, video playback, and slideshows")
                description: qsTr("Configure wallpaper engine, scaling, slideshow timing, and video playback")
                keywords: ["filters", "thumbnails", "scaling", "video", "slideshow"]
                component: Qt.resolvedUrl("pages/wallandstyle/WallpaperSettingsPage.qml").toString()
            }

            Page {
                key: "lockScreen"
                label: qsTr("Lock Screen")
                icon: "lock"
                section: qsTr("Lock Screen")
                status: qsTr("Wallpaper sync and lock screen settings")
                description: qsTr("Configure lock screen wallpaper sync and biometric fingerprint unlocking")
                keywords: ["lock", "wallpaper sync", "screen lock", "fingerprint", "biometric"]
                component: Qt.resolvedUrl("pages/wallandstyle/LockScreenPage.qml").toString()
            }

            Page {
                key: "loginScreen"
                label: qsTr("Login Screen")
                icon: "login"
                section: qsTr("Login Screen")
                status: qsTr("Configure the Caelestia SDDM login screen")
                description: qsTr("Welcome message and video background settings for the SDDM login screen")
                keywords: ["login", "greeter", "sddm", "welcome", "video background"]
                component: Qt.resolvedUrl("pages/wallandstyle/LoginScreenPage.qml").toString()
            }

            Page {
                key: "colourSelect"
                label: qsTr("Colors")
                icon: "palette"
                section: qsTr("Colors")
                status: qsTr("Caelestia owns color management and not skwd-wall.")
                description: qsTr("Material You color palette, scheme styles, and accent colors")
                keywords: ["accent", "palette", "scheme", "theme", "color"]
                component: Qt.resolvedUrl("pages/wallandstyle/ColourSelect.qml").toString()

                SubPage {
                    key: "advancedColors"
                    label: qsTr("Advanced Colors")
                    keywords: ["advanced", "contrast", "saturation", "matugen", "intensity"]
                    component: Qt.resolvedUrl("pages/wallandstyle/AdvancedColorsPage.qml").toString()
                }
            }

            Page {
                key: "appearance"
                label: qsTr("Theme & Effects")
                icon: "style"
                section: qsTr("Theme")
                status: qsTr("Islands, Pitch Black, Transparency")
                description: qsTr("UI blur, opacity, pitch black bezel mode, fonts, and corner radius")
                keywords: ["theme", "effects", "blur", "opacity", "corner radius", "font", "monospace", "bezel"]
                component: Qt.resolvedUrl("pages/wallandstyle/AppearancePage.qml").toString()
            }

            Page {
                key: "performance"
                label: qsTr("Performance")
                icon: "speed"
                section: qsTr("Theme")
                status: PerformancePresets.hasSnapshot ? qsTr("Preset active — restore available") : qsTr("Visual presets")
                description: qsTr("Quality and performance presets for transparency, blur, animations and the compositor's effects")
                keywords: ["performance", "preset", "graphics", "quality", "blur", "transparency", "animations", "fps"]
                component: Qt.resolvedUrl("pages/wallandstyle/PerformancePage.qml").toString()
            }

            Page {
                key: "nexusSettings"
                label: qsTr("Nexus settings")
                icon: "tune"
                section: qsTr("Nexus")
                status: GlobalConfig.nexus.sidePane ? qsTr("3-pane layout") : qsTr("2-pane layout")
                description: qsTr("Nexus window layout and subcategory side pane")
                keywords: ["nexus", "layout", "sidepane", "subpanel", "side pane", "settings window"]
                component: Qt.resolvedUrl("pages/wallandstyle/NexusSettingsPage.qml").toString()
            }
        },

        Category {
            categoryIdx: 1
            key: "desktop"
            label: qsTr("Desktop & Tiling")
            icon: "desktop_windows"
            description: qsTr("Desktop, addons, tiling")
            defaultPage: "desktop"

            Page {
                key: "desktop"
                label: qsTr("Desktop")
                icon: "desktop_windows"
                status: Config.background.disableQuickshellDesktop ? qsTr("Disabled (Plasma)") : (Config.background.desktopIconsEnabled ? qsTr("Icons enabled") : qsTr("Icons disabled"))
                description: qsTr("Plasma desktop integration, desktop icons, and widget layout")
                keywords: ["plasma", "icons", "desktop", "integration"]
                component: Qt.resolvedUrl("pages/desktop/DesktopSettingsPage.qml").toString()
            }

            Page {
                key: "forkSettings"
                label: qsTr("Fork Settings")
                icon: "tune"
                status: qsTr("Icon grid and preferred display")
                description: qsTr("Customize desktop icons and choose where new items appear")
                enabled: !Config.background.disableQuickshellDesktop
                keywords: ["fork", "custom", "grid", "monitor", "форк", "сетка", "монитор", "значки"]
                component: Qt.resolvedUrl("pages/desktop/ForkSettingsPage.qml").toString()
            }

            Page {
                key: "desktopAddons"
                label: qsTr("Desktop Addons")
                icon: "extension"
                status: qsTr("Visualiser, auto-hide, styling")
                description: qsTr("Audio visualizer, wallpaper clock, auto-hide, and desktop widgets")
                enabled: !Config.background.disableQuickshellDesktop
                keywords: ["visualiser", "addons", "widgets", "clock"]
                component: Qt.resolvedUrl("pages/desktop/DesktopAddonsPage.qml").toString()
            }

            Page {
                key: "contextMenu"
                label: qsTr("Right Click Menu")
                icon: "menu_open"
                status: qsTr("Configure desktop right click menu")
                description: qsTr("Customize desktop context menu entries, actions, and tools")
                enabled: !Config.background.disableQuickshellDesktop
                keywords: ["menu", "context", "right click", "desktop actions"]
                component: Qt.resolvedUrl("pages/desktop/ContextMenuPage.qml").toString()
            }

            Page {
                key: "krohnkite"
                label: qsTr("Window Tiling")
                icon: "view_quilt"
                status: Config.general.krohnkiteEnabled ? qsTr("Enabled (Krohnkite)") : qsTr("Disabled")
                description: qsTr("Automatic window tiling, Krohnkite layout rules, and floating exceptions")
                keywords: ["krohnkite", "tiling", "layouts", "floating", "windows"]
                component: Qt.resolvedUrl("pages/desktop/KrohnkitePage.qml").toString()
            }
        },

        Category {
            categoryIdx: 2
            key: "panels"
            label: qsTr("Panels & Interface")
            icon: "dock_to_bottom"
            description: qsTr("Dashboard, taskbar, launcher")
            defaultPage: "dashboard"

            Page {
                key: "dashboard"
                label: qsTr("Dashboard")
                icon: "dashboard"
                status: Config.dashboard.enabled ? qsTr("Enabled") : qsTr("Disabled")
                description: qsTr("Performance monitor, media visualizer, and dashboard clock widgets")
                keywords: ["dashboard", "performance widgets", "stats", "clock"]
                component: Qt.resolvedUrl("pages/panels/DashboardPanel.qml").toString()
            }

            Page {
                key: "taskbar"
                label: qsTr("Taskbar")
                icon: "dock_to_bottom"
                status: Config.bar.persistent ? qsTr("Always visible") : Config.bar.showOnHover ? qsTr("Reveal on hover") : qsTr("Reveal on drag")
                description: qsTr("Bar position, visibility behavior, workspaces, tray, and dock modules")
                keywords: ["taskbar", "bar", "dock", "tray", "workspaces", "position"]
                component: Qt.resolvedUrl("pages/panels/TaskbarPanel.qml").toString()

                SubPage { key: "barComponents"; label: qsTr("Components"); keywords: ["widgets", "components", "reorder"]; component: Qt.resolvedUrl("pages/panels/taskbar/BarComponents.qml").toString() }
                SubPage { key: "barWorkspaces"; label: qsTr("Workspaces"); keywords: ["workspaces", "indicators"]; component: Qt.resolvedUrl("pages/panels/taskbar/BarWorkspaces.qml").toString() }
                SubPage { key: "barAppMenu"; label: qsTr("App menu"); keywords: ["app", "menu", "window", "application"]; component: Qt.resolvedUrl("pages/panels/taskbar/BarAppMenu.qml").toString() }
                SubPage { key: "barGreeter"; label: qsTr("Greeter"); keywords: ["greeting", "popout", "slideshow"]; component: Qt.resolvedUrl("pages/panels/taskbar/BarGreeter.qml").toString() }
                SubPage { key: "barTray"; label: qsTr("Tray"); keywords: ["system tray", "icons", "pin"]; component: Qt.resolvedUrl("pages/panels/taskbar/BarTray.qml").toString() }
                SubPage { key: "barStatusIcons"; label: qsTr("Status Icons"); keywords: ["indicators", "bar"]; component: Qt.resolvedUrl("pages/panels/taskbar/BarStatusIcons.qml").toString() }
                SubPage { key: "barClock"; label: qsTr("Clock"); keywords: ["date", "time", "seconds"]; component: Qt.resolvedUrl("pages/panels/taskbar/BarClock.qml").toString() }
                SubPage { key: "barDock"; label: qsTr("Dock"); keywords: ["dock", "pinned", "apps", "grouping"]; component: Qt.resolvedUrl("pages/panels/taskbar/BarDock.qml").toString() }
                SubPage { key: "barGithub"; label: qsTr("GitHub"); keywords: ["github", "contributions", "token"]; component: Qt.resolvedUrl("pages/panels/taskbar/BarGithub.qml").toString() }
                SubPage { key: "barPreviewScales"; label: qsTr("Preview Scales"); keywords: ["scale", "offsets"]; component: Qt.resolvedUrl("pages/panels/taskbar/BarPreviewScales.qml").toString() }
                SubPage { key: "taskbarElements"; label: qsTr("Elements & Modules"); keywords: ["modules", "elements"]; component: Qt.resolvedUrl("pages/panels/taskbar/TaskbarElements.qml").toString() }
                SubPage { key: "barUpdates"; label: qsTr("Updates Indicator"); keywords: ["updates", "indicator"]; component: Qt.resolvedUrl("pages/panels/taskbar/BarUpdates.qml").toString() }
                SubPage { key: "barMedia"; label: qsTr("Media"); keywords: ["media", "player", "music"]; component: Qt.resolvedUrl("pages/panels/taskbar/BarMedia.qml").toString() }
                SubPage { key: "barWeather"; label: qsTr("Weather"); keywords: ["weather", "temperature", "forecast"]; component: Qt.resolvedUrl("pages/panels/taskbar/BarWeather.qml").toString() }
                SubPage { key: "barPerformance"; label: qsTr("Performance"); keywords: ["cpu", "gpu", "ram", "memory"]; component: Qt.resolvedUrl("pages/panels/taskbar/BarPerformance.qml").toString() }
                SubPage { key: "barScreenCapture"; label: qsTr("Screen Capture"); keywords: ["screenshot", "recording"]; component: Qt.resolvedUrl("pages/panels/taskbar/BarScreenCapture.qml").toString() }
                SubPage { key: "barKeepAwake"; label: qsTr("Keep Awake"); keywords: ["idle", "sleep", "caffeine"]; component: Qt.resolvedUrl("pages/panels/taskbar/BarKeepAwake.qml").toString() }
            }

            Page {
                key: "dockPanel"
                label: qsTr("Dock")
                icon: "dock_to_bottom"
                status: Config.dockPanel.enabled ? (Config.dockPanel.persistent ? qsTr("Always visible") : qsTr("Auto-hide")) : qsTr("Disabled")
                description: qsTr("Independent floating pill dock, magnification, intellihide, and pinned apps")
                keywords: ["dock", "floating dock", "magnification", "intellihide", "pinned", "pill"]
                component: Qt.resolvedUrl("pages/panels/DockPanel.qml").toString()
            }

            Page {
                key: "launcher"
                label: qsTr("Launcher")
                icon: "apps"
                status: Config.launcher.enabled ? qsTr("Enabled") : qsTr("Disabled")
                description: qsTr("Application search, fuzzy matching, clipboard history, and categories")
                keywords: ["launcher", "search", "fuzzy", "clipboard", "layout"]
                component: Qt.resolvedUrl("pages/panels/LauncherPanel.qml").toString()
            }

            Page {
                key: "sidebar"
                label: qsTr("Sidebar")
                icon: "dock_to_right"
                status: Config.sidebar.enabled ? qsTr("Enabled") : qsTr("Disabled")
                description: qsTr("Slide-out sidebar, notifications, and quick widgets")
                keywords: ["sidebar", "dock_to_right", "drawer"]
                component: Qt.resolvedUrl("pages/panels/SidebarPanel.qml").toString()
            }

            Page {
                key: "utilitiesPanel"
                label: qsTr("Quick toggle panel")
                icon: "settings_input_component"
                status: Config.utilities.enabled ? qsTr("Enabled") : qsTr("Disabled")
                description: qsTr("Drawer trigger, the cards it shows, and the quick toggles inside it")
                keywords: ["quick toggle", "utilities", "toggles", "cards", "timers", "screen capture"]
                component: Qt.resolvedUrl("pages/panels/UtilitiesPanel.qml").toString()
            }

            Page {
                key: "overview"
                label: qsTr("Overview")
                icon: "view_carousel"
                status: Config.overview.enabled ? qsTr("Enabled") : qsTr("Disabled")
                description: qsTr("Window overview, workspace thumbnails, and gesture hot corners")
                keywords: ["overview", "gestures", "hot corner", "workspaces"]
                component: Qt.resolvedUrl("pages/panels/OverviewPanel.qml").toString()
            }

            Page {
                key: "tabSwitcher"
                label: qsTr("Window Switcher")
                icon: "view_array"
                status: !Config.tabSwitch.enabled ? qsTr("Disabled") : (Config.tabSwitch.currentDesktopOnly ? qsTr("Current desktop only") : qsTr("All desktops"))
                description: qsTr("Alt+Tab task switcher, window previews, and desktop filters")
                keywords: ["tab switcher", "alt+tab", "task switcher", "windows"]
                component: Qt.resolvedUrl("pages/panels/TabSwitcherPanel.qml").toString()
            }

            Page {
                key: "osdPanel"
                label: qsTr("OSD")
                icon: "tune"
                status: {
                    if (!GlobalConfig.osd.enabled) return qsTr("Disabled");
                    switch (GlobalConfig.osd.style) {
                        case "pill": return qsTr("Pill");
                        case "compact": return qsTr("Compact");
                        case "radial": return qsTr("Radial");
                        case "card": return qsTr("Card");
                        case "bar": return qsTr("Minimal Bar");
                        default: return qsTr("Default (Edge)");
                    }
                }
                description: qsTr("On-screen display styles, volume and brightness sliders, and positioning")
                keywords: ["osd", "volume", "brightness", "pill", "radial", "card", "slider"]
                component: Qt.resolvedUrl("pages/panels/OsdPanel.qml").toString()
            }
        },

        Category {
            categoryIdx: 3
            key: "network"
            label: qsTr("Network & Connectivity")
            icon: "wifi"
            description: qsTr("Wi-Fi, Bluetooth, network")
            defaultPage: "network"

            Page {
                key: "network"
                label: qsTr("Network")
                icon: "wifi"
                section: qsTr("Network")
                status: Nmcli.activeWifiSsid ? Nmcli.activeWifiSsid : (Nmcli.wifiEnabled ? qsTr("Disconnected") : qsTr("Disabled"))
                description: qsTr("Wi-Fi, wired ethernet, IPv4 gateways, and VPN tunnel connections")
                keywords: ["wireless", "internet", "connections", "network", "vpn", "ethernet"]
                component: Qt.resolvedUrl("pages/NetworkPage.qml").toString()

                SubPage { key: "ethernetDetail"; label: qsTr("Ethernet"); keywords: ["ethernet", "lan"]; component: Qt.resolvedUrl("pages/network/EthernetDetailPage.qml").toString() }
                SubPage { key: "addNetwork"; label: qsTr("Add Network"); keywords: ["wifi", "manual", "ssid"]; component: Qt.resolvedUrl("pages/network/AddNetworkPage.qml").toString() }
                SubPage { key: "networkDetail"; label: qsTr("Network Detail"); keywords: ["signal", "ip", "dns"]; component: Qt.resolvedUrl("pages/network/NetworkDetailPage.qml").toString() }
                SubPage { key: "addVpn"; label: qsTr("Add VPN"); keywords: ["vpn", "tunnel", "wireguard", "openvpn"]; component: Qt.resolvedUrl("pages/network/AddVpnPage.qml").toString() }
            }

            Page {
                key: "allNetworks"
                label: qsTr("All Networks")
                icon: "network_check"
                section: qsTr("Network")
                status: qsTr("%1 available").arg(Nmcli.networks.length)
                description: qsTr("Scan and connect to available Wi-Fi access points")
                keywords: ["list", "available", "scan", "wifi"]
                component: Qt.resolvedUrl("pages/network/AllNetworksPage.qml").toString()
            }

            Page {
                key: "savedNetworks"
                label: qsTr("Saved Networks")
                icon: "history"
                section: qsTr("Network")
                status: qsTr("Manage known connections")
                description: qsTr("Manage remembered Wi-Fi profiles and stored credentials")
                keywords: ["remembered", "forget", "profiles"]
                component: Qt.resolvedUrl("pages/network/SavedNetworksPage.qml").toString()
            }

            Page {
                key: "hotspot"
                label: qsTr("Hotspot")
                icon: "wifi_tethering"
                section: qsTr("Network")
                status: Nmcli.hotspot.active ? qsTr("Active") : qsTr("Inactive")
                description: qsTr("Share network connection with other devices via Wi-Fi hotspot")
                keywords: ["hotspot", "tethering", "access point", "share connection"]
                component: Qt.resolvedUrl("pages/network/HotspotPage.qml").toString()
            }

            Page {
                key: "proxy"
                label: qsTr("Proxy")
                icon: "vpn_key"
                section: qsTr("Network")
                status: qsTr("Network proxy settings")
                description: qsTr("HTTP, HTTPS, SOCKS, and automatic PAC proxy configurations")
                keywords: ["proxy", "http", "socks", "pac", "kioslaverc"]
                component: Qt.resolvedUrl("pages/network/ProxyPage.qml").toString()
            }

            Page {
                key: "bluetooth"
                label: qsTr("Bluetooth")
                icon: "bluetooth"
                section: qsTr("Bluetooth")
                status: (Bluetooth.defaultAdapter?.enabled ?? false) ? qsTr("Enabled") : qsTr("Disabled")
                description: qsTr("Manage paired Bluetooth accessories, discoverable visibility, and audio sinks")
                keywords: ["wireless", "devices", "accessories", "bluetooth", "discoverable", "pairable"]
                component: Qt.resolvedUrl("pages/BluetoothPage.qml").toString()

                SubPage { key: "btDeviceInfo"; label: qsTr("Device Info"); keywords: ["battery", "device"]; component: Qt.resolvedUrl("pages/bluetooth/BtDeviceInfo.qml").toString() }
                SubPage { key: "bluetoothPairing"; label: qsTr("Pair New Device"); keywords: ["pairing", "pair", "search", "bluetooth"]; component: Qt.resolvedUrl("pages/bluetooth/BluetoothPairing.qml").toString() }
            }
        },

        Category {
            categoryIdx: 4
            key: "displays"
            label: qsTr("Display & Sound")
            icon: "monitor"
            description: qsTr("Displays, audio, notifications")
            defaultPage: "displays"

            Page {
                key: "displays"
                label: qsTr("Displays")
                icon: "display_settings"
                section: qsTr("Display")
                status: qsTr("%1 display(s) connected").arg(Displays.outputs.length)
                description: qsTr("Resolution, refresh rate, orientation, fractional scaling, and HDR")
                keywords: ["displays", "scale", "fractional", "zoom", "hidpi", "screen", "rotation", "hdr"]
                component: Qt.resolvedUrl("pages/DisplayPage.qml").toString()

                SubPage { key: "displayModes"; label: qsTr("Display Modes"); keywords: ["resolution", "mode", "refresh rate", "hz"]; component: Qt.resolvedUrl("pages/display/DisplayModesPage.qml").toString() }
            }

            Page {
                key: "audio"
                label: qsTr("Audio")
                icon: "volume_up"
                section: qsTr("Sound & Audio")
                status: Audio.muted ? qsTr("Muted") : qsTr("%1%").arg(Math.round(Audio.volume * 100))
                description: qsTr("Output speakers, input microphones, master volume, and balances")
                keywords: ["speakers", "output", "volume", "playback", "sink", "microphone", "recording"]
                component: Qt.resolvedUrl("pages/AudioPage.qml").toString()

                SubPage { key: "appVolumes"; label: qsTr("App Volumes"); keywords: ["app", "volume", "stream", "per-app"]; component: Qt.resolvedUrl("pages/audio/AppVolumes.qml").toString() }
                SubPage { key: "soundEffects"; label: qsTr("Sounds"); keywords: ["sfx", "feedback", "camera", "screen lock", "sounds"]; component: Qt.resolvedUrl("pages/audio/SoundEffectsPage.qml").toString() }
                SubPage { key: "notificationSilencing"; label: qsTr("Muted Apps"); keywords: ["silence", "mute", "muted", "turn off notifications", "hide notifications"]; component: Qt.resolvedUrl("pages/audio/NotificationSilencingPage.qml").toString() }
            }

            Page {
                key: "notificationPreferences"
                label: qsTr("Notification Behaviour")
                icon: "notifications"
                section: qsTr("Notifications")
                status: qsTr("Popup corner, timeout, and display behavior")
                description: qsTr("Notification banners, positions, timeouts, toasts, and focus sessions")
                keywords: ["notifications", "fullscreen", "position", "timeout", "taskbar"]
                component: Qt.resolvedUrl("pages/services/NotificationPreferencesPage.qml").toString()

                SubPage { key: "toastPreferences"; label: qsTr("System toasts"); keywords: ["popup", "banner", "sound", "volume"]; component: Qt.resolvedUrl("pages/services/ToastPreferencesPage.qml").toString() }
                SubPage { key: "toastEvents"; label: qsTr("System toast events"); keywords: ["charging", "clipboard", "vpn", "keyboard", "audio"]; component: Qt.resolvedUrl("pages/services/ToastEventsPage.qml").toString() }
                SubPage { key: "focus"; label: qsTr("Focus Sessions"); keywords: ["do not disturb", "dnd", "schedule", "focus", "quiet"]; component: Qt.resolvedUrl("pages/services/FocusPage.qml").toString() }
                SubPage { key: "notifications"; label: qsTr("Notifications"); keywords: ["history", "alerts"]; component: Qt.resolvedUrl("pages/services/NotificationsPage.qml").toString() }
            }
        },

        Category {
            categoryIdx: 5
            key: "utilities"
            label: qsTr("Utilities & Tools")
            icon: "build"
            description: qsTr("Utilities panel, toggles, game mode, AI")
            defaultPage: "gameMode"

            Page {
                key: "gameMode"
                label: qsTr("Game Mode")
                icon: "sports_esports"
                section: qsTr("Performance")
                status: qsTr("Auto-enable rules and performance overrides")
                description: qsTr("Performance mode, window rule targets, and GPU profile boosts")
                keywords: ["hyprland overrides", "performance", "games", "game mode"]
                component: Qt.resolvedUrl("pages/services/GameModePage.qml").toString()

                SubPage { key: "gameModeTargets"; label: qsTr("Auto-enable rules"); keywords: ["game mode", "rules", "target windows"]; component: Qt.resolvedUrl("pages/services/GameModeTargetsPage.qml").toString() }
            }

            Page {
                key: "quickShare"
                label: qsTr("Quick Share")
                icon: "near_me"
                section: qsTr("File sharing")
                status: qsTr("Send files to nearby devices")
                description: qsTr("Nearby file sharing over Wi-Fi and Bluetooth to Android and Linux devices")
                keywords: ["bluetooth", "nearby", "file sharing", "send file", "receive file", "android"]
                component: Qt.resolvedUrl("pages/services/QuickSharePage.qml").toString()
            }

            Page {
                key: "clipboard"
                label: qsTr("Clipboard")
                icon: "content_paste"
                section: qsTr("Tools")
                status: qsTr("History limit, clear confirmation, and default panel")
                description: qsTr("Clipboard history panel, bar icon, and Meta+V target")
                keywords: ["clipboard", "history", "paste", "cliphist", "bar", "launcher"]
                component: Qt.resolvedUrl("pages/services/ClipboardPage.qml").toString()
            }

            Page {
                key: "radial"
                label: qsTr("Радиальное меню")
                icon: "donut_large"
                section: qsTr("Tools")
                status: qsTr("Редактор секторов, подменю и радиуса кольца")
                description: qsTr("Визуальная настройка радиального меню (Meta+Alt+Space): добавление команд, ссылок и подменю")
                keywords: ["radial", "menu", "kando", "pie", "wheel", "радиальное", "меню", "кольцо"]
                component: Qt.resolvedUrl("pages/RadialMenuPage.qml").toString()
            }

            Page {
                key: "ai"
                label: qsTr("Компаньон и ИИ")
                icon: "auto_awesome"
                section: qsTr("ИИ")
                status: qsTr("Облик питомца, провайдер и API-ключ")
                description: qsTr("Электронный компаньон на рабочем столе (Gemini / Antigravity / Котик / Сфера) и подключение ИИ")
                keywords: ["claude", "ai", "llm", "companion", "pet", "gemini", "antigravity", "assistant", "ollama", "openai", "компаньон", "питомец"]
                component: Qt.resolvedUrl("pages/AiSettingsPage.qml").toString()
            }
        },

        Category {
            categoryIdx: 6
            key: "apps"
            label: qsTr("Applications & Shortcuts")
            icon: "apps"
            description: qsTr("Default apps, shortcuts")
            defaultPage: "apps"

            Page {
                key: "apps"
                label: qsTr("Apps")
                icon: "apps"
                status: qsTr("Default openers, installed apps, and search")
                description: qsTr("Default web browser, email client, file manager, and MIME file associations")
                keywords: ["browser", "email", "default", "open with", "associations"]
                component: Qt.resolvedUrl("pages/AppsPage.qml").toString()
            }

            Page {
                key: "allApps"
                label: qsTr("All Apps")
                icon: "list_alt"
                status: qsTr("Browse and manage desktop apps")
                description: qsTr("Inspect installed applications, launcher favorites, and uninstalled items")
                keywords: ["installed", "list", "all apps", "uninstall", "favorites", "hidden"]
                component: Qt.resolvedUrl("pages/apps/AllApps.qml").toString()

                SubPage { key: "appInfo"; label: qsTr("App Info"); keywords: ["app", "package", "version"]; component: Qt.resolvedUrl("pages/apps/AppInfo.qml").toString() }
            }

            Page {
                key: "shortcutManager"
                label: qsTr("Keyboard Shortcuts")
                icon: "keyboard"
                status: qsTr("View and configure shell keybindings")
                description: qsTr("Configure system hotkeys, window management keys, and custom scripts")
                keywords: ["global", "keys", "hotkeys", "keybinds", "shortcuts", "custom keybinds"]
                component: Qt.resolvedUrl("pages/ShortcutManagerPage.qml").toString()
            }
        },

        Category {
            categoryIdx: 7
            key: "services"
            label: qsTr("System & Services")
            icon: "settings_suggest"
            description: qsTr("Session, services, storage, about")
            defaultPage: "session"

            Page {
                key: "session"
                label: qsTr("Session")
                icon: "power_settings_new"
                section: qsTr("System")
                status: qsTr("Power, lock, and logout options")
                description: qsTr("Shutdown, restart, sleep, hibernate, lock screen, and logout controls")
                keywords: ["power", "shutdown", "logout", "reboot", "hibernate"]
                component: Qt.resolvedUrl("pages/SessionPage.qml").toString()
            }

            Page {
                key: "services"
                label: qsTr("System Services")
                icon: "build"
                section: qsTr("System")
                status: qsTr("Lyrics, GPU, and system integration")
                description: qsTr("Background services, cava audio visualizer, GPU monitors, and systemd daemons")
                keywords: ["daemons", "systemd", "tuning", "visualiser", "microphone", "cava"]
                component: Qt.resolvedUrl("pages/ServicesPage.qml").toString()
            }

            Page {
                key: "language"
                label: qsTr("Language & Region")
                icon: "language"
                section: qsTr("System")
                status: qsTr("System locale, spellcheck, and formats")
                description: qsTr("Display language, regional formats, timezones, and spellcheck options")
                keywords: ["locale", "translation", "ui", "clock", "timezone", "format"]
                component: Qt.resolvedUrl("pages/LanguageAndRegion.qml").toString()
            }

            Page {
                key: "accessibility"
                label: qsTr("Accessibility")
                icon: "accessibility_new"
                section: qsTr("System")
                status: qsTr("Vision, hearing, and interaction aids")
                description: qsTr("Font scale, motion reduction, color filters, and screen reader assistance")
                keywords: ["font scale", "reduce motion", "magnifier", "invert colours", "colour filters", "screen reader", "a11y"]
                component: Qt.resolvedUrl("pages/services/AccessibilityPage.qml").toString()
            }

            Page {
                key: "storage"
                label: qsTr("Storage")
                icon: "storage"
                section: qsTr("System")
                status: qsTr("Mount points, free space, and drives")
                description: qsTr("Inspect disks, partition free space, mount points, and eject removable drives")
                keywords: ["mount", "usb", "disk", "partition", "filesystem", "drive", "unmount", "eject"]
                component: Qt.resolvedUrl("pages/StoragePage.qml").toString()
            }

            Page {
                key: "about"
                label: qsTr("About")
                icon: "info"
                section: qsTr("System")
                status: qsTr("System specifications and versions")
                description: qsTr("Hardware specs, kernel release, Quickshell shell version, and license details")
                keywords: ["hardware", "specs", "cpu", "ram", "caelestia", "quickshell", "release", "uninstall"]
                component: Qt.resolvedUrl("pages/AboutPage.qml").toString()
            }

            Page {
                key: "arpc"
                label: qsTr("Discord Rich Presence")
                icon: "sports_esports"
                section: qsTr("Services")
                status: qsTr("Broadcast your activity to Discord")
                description: qsTr("Connect system media playback and active games to Discord rich presence")
                keywords: ["discord", "steamgriddb", "activity", "arpc", "rpc"]
                component: Qt.resolvedUrl("pages/services/ArpcPage.qml").toString()
            }

            Page {
                key: "calendar"
                label: qsTr("Calendar")
                icon: "calendar_today"
                section: qsTr("Services")
                status: qsTr("Sync calendar events and accounts")
                description: qsTr("Google, Nextcloud, and local ICS calendar sync with taskbar popout")
                keywords: ["agenda", "events", "ics", "ical", "google", "nextcloud", "reminder"]
                component: Qt.resolvedUrl("pages/services/CalendarPage.qml").toString()
            }

            Page {
                key: "startup"
                label: qsTr("Startup Applications")
                icon: "rocket_launch"
                section: qsTr("Services")
                status: qsTr("Manage apps launched upon login")
                description: qsTr("Configure autostart programs, services, and background scripts on login")
                keywords: ["login", "startup", "autostart", "boot", "session"]
                component: Qt.resolvedUrl("pages/startup/AutostartPage.qml").toString()

                SubPage { key: "startupAppPicker"; label: qsTr("Add to startup"); keywords: ["add", "application", "login"]; component: Qt.resolvedUrl("pages/startup/AutostartAppPicker.qml").toString() }
            }

            Page {
                key: "plugins"
                label: qsTr("Plugins")
                icon: "extension"
                section: qsTr("Services")
                status: qsTr("Manage installed extensions and add-ons")
                description: qsTr("Configure, enable, or disable Caelestia shell plugins and extensions")
                keywords: ["extensions", "addons", "plugins"]
                component: Qt.resolvedUrl("pages/PluginsPage.qml").toString()
            }
        },

        // Its own entry at the foot of the list: the one thing in the window that changes
        // the window, and the one most often wanted, so it is not a page inside a section.
        Category {
            categoryIdx: 8
            key: "updates"
            label: qsTr("Updates")
            icon: "system_update"
            description: qsTr("Shell versions and system packages")
            defaultPage: "updates"
            singlePage: true

            Page {
                key: "updates"
                label: qsTr("Updates")
                icon: "system_update"
                section: qsTr("Updates")
                status: qsTr("Check for package and system updates")
                description: qsTr("Pacman, flatpak, firmware updates, and Caelestia shell version upgrades")
                keywords: ["upgrade", "packages", "pacman", "dnf", "apt", "firmware"]
                component: Qt.resolvedUrl("pages/UpdatesPage.qml").toString()
            }
        }
    ]

    readonly property list<Component> pageComps: [
        Component { StackPage { pages: root.collectAllPagesForCategory(0) } },
        Component { StackPage { pages: root.collectAllPagesForCategory(1) } },
        Component { StackPage { pages: root.collectAllPagesForCategory(2) } },
        Component { StackPage { pages: root.collectAllPagesForCategory(3) } },
        Component { StackPage { pages: root.collectAllPagesForCategory(4) } },
        Component { StackPage { pages: root.collectAllPagesForCategory(5) } },
        Component { StackPage { pages: root.collectAllPagesForCategory(6) } },
        Component { StackPage { pages: root.collectAllPagesForCategory(7) } },
        Component { StackPage { pages: root.collectAllPagesForCategory(8) } }
    ]

    function collectAllPagesForCategory(catIdx: int): var {
        const cat = categories[catIdx];
        if (!cat) return [];
        const list = cat.singlePage ? [] : [root.hubSubPage];
        for (let i = 0; i < cat.pages.length; i++) {
            const p = cat.pages[i];
            list.push(p);
            if (p.subPages) {
                for (let j = 0; j < p.subPages.length; j++) {
                    list.push(p.subPages[j]);
                }
            }
        }
        return list;
    }

    function isSinglePageCategory(idx: int): bool {
        return idx >= 0 && idx < categories.length && categories[idx].singlePage;
    }

    function defaultPageForCategory(idx: int): string {
        return (idx >= 0 && idx < categories.length) ? categories[idx].defaultPage : "hub";
    }

    function parentPageFor(catIdx: int, pageKey: string): string {
        const cat = categories[catIdx];
        if (!cat || !pageKey) return pageKey;
        for (let i = 0; i < cat.pages.length; i++) {
            const page = cat.pages[i];
            if (page.key === pageKey) return pageKey;
            const subs = page.subPages || [];
            for (let j = 0; j < subs.length; j++) {
                if (subs[j].key === pageKey) return page.key;
            }
        }
        return pageKey;
    }

    function categoryIdxForKey(key: string): int {
        for (let i = 0; i < categories.length; i++) {
            if (categories[i].key === key) return i;
            const pages = categories[i].pages;
            for (let j = 0; j < pages.length; j++) {
                if (pages[j].key === key) return i;
                const subs = pages[j].subPages || [];
                for (let k = 0; k < subs.length; k++) {
                    if (subs[k].key === key) return i;
                }
            }
        }
        return -1;
    }

    function defaultPageForCategoryKey(key: string): string {
        const idx = categoryIdxForKey(key);
        return idx >= 0 ? defaultPageForCategory(idx) : key;
    }

    component PlaceholderComp: Item {
        property NexusState nState
        property int pageIdx: -1

        ColumnLayout {
            anchors.centerIn: parent
            spacing: Tokens.padding.extraSmall

            MaterialIcon {
                text: "handyman"
                color: Colours.palette.m3outlineVariant
                fontStyle: Tokens.font.icon.extraLarge
                Layout.alignment: Qt.AlignHCenter
            }
            StyledText {
                text: qsTr("Page under construction")
                color: Colours.palette.m3outlineVariant
                font: Tokens.font.title.large
                Layout.alignment: Qt.AlignHCenter
            }
            StyledText {
                text: qsTr("This page is not available in this build. Update the shell to get it.")
                color: Colours.palette.m3outlineVariant
                font: Tokens.font.body.large
                Layout.alignment: Qt.AlignHCenter
            }
        }
    }
}
