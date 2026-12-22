pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import M3Shapes
import Caelestia.Config
import qs.components
import qs.components.controls
import qs.components.filedialog
import qs.services
import qs.utils
import qs.modules.nexus.common

PageBase {
    id: root

    property string customWallpaperPath: ""

    readonly property list<MenuItem> secondaryScreenModeItems: [
        MenuItem {
            text: qsTr("Wallpaper only")
            value: "wallpaper"
        },
        MenuItem {
            text: qsTr("Poster clock")
            value: "posterClock"
        },
        MenuItem {
            text: qsTr("Calendar")
            value: "calendar"
        },
        MenuItem {
            text: qsTr("Media & lyrics")
            value: "mediaLyrics"
        },
        MenuItem {
            text: qsTr("Same as primary")
            value: "full"
        }
    ]

    readonly property list<MenuItem> fprintTriesItems: [
        MenuItem {
            property int value: 1

            text: qsTr("1 attempt")
        },
        MenuItem {
            property int value: 2

            text: qsTr("2 attempts")
        },
        MenuItem {
            property int value: 3

            text: qsTr("3 attempts")
        },
        MenuItem {
            property int value: 4

            text: qsTr("4 attempts")
        },
        MenuItem {
            property int value: 5

            text: qsTr("5 attempts")
        }
    ]

    readonly property list<MenuItem> lockShapeItems: [
        MenuItem {
            property int value: -1

            text: qsTr("Random")
        },
        MenuItem {
            property int value: MaterialShape.Circle

            text: qsTr("Circle")
        },
        MenuItem {
            property int value: MaterialShape.Square

            text: qsTr("Square")
        },
        MenuItem {
            property int value: MaterialShape.Pill

            text: qsTr("Pill")
        },
        MenuItem {
            property int value: MaterialShape.Diamond

            text: qsTr("Diamond")
        },
        MenuItem {
            property int value: MaterialShape.ClamShell

            text: qsTr("Clam Shell")
        },
        MenuItem {
            property int value: MaterialShape.Pentagon

            text: qsTr("Pentagon")
        },
        MenuItem {
            property int value: MaterialShape.Gem

            text: qsTr("Gem")
        },
        MenuItem {
            property int value: MaterialShape.Cookie4Sided

            text: qsTr("Cookie 4-Sided")
        },
        MenuItem {
            property int value: MaterialShape.Cookie6Sided

            text: qsTr("Cookie 6-Sided")
        },
        MenuItem {
            property int value: MaterialShape.Cookie7Sided

            text: qsTr("Cookie 7-Sided")
        },
        MenuItem {
            property int value: MaterialShape.Cookie9Sided

            text: qsTr("Cookie 9-Sided")
        },
        MenuItem {
            property int value: MaterialShape.Cookie12Sided

            text: qsTr("Cookie 12-Sided")
        }
    ]

    isSubPage: true
    title: qsTr("Lock Screen")

    ColumnLayout {
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.top: parent.top
        width: root.cappedWidth
        spacing: Tokens.spacing.extraSmall / 2

        Process {
            id: readWallpaperProc

            running: true
            command: ["kreadconfig6", "--file", "kscreenlockerrc", "--group", "Greeter", "--group", "Wallpaper", "--group", "org.kde.image", "--group", "General", "--key", "Image"]
            stdout: SplitParser {
                onRead: data => {
                    var p = data.trim();
                    if (p.startsWith("file://"))
                        p = p.slice(7);
                    root.customWallpaperPath = p;
                }
            }
        }

        SectionHeader {
            first: true
            text: qsTr("Wallpaper")
        }

        ToggleRow {
            first: true
            Layout.fillWidth: true
            text: qsTr("Sync with desktop wallpaper")
            subtext: qsTr("Keep the lock screen wallpaper in sync with the desktop wallpaper")
            reset: ({ node: GlobalConfig.lock, setting: "syncWallpaper" })
            checked: Config.lock.syncWallpaper
            onToggled: {
                GlobalConfig.lock.syncWallpaper = checked;
                GlobalConfig.save();
                if (checked && Wallpapers.current && !Images.isVideo(Wallpapers.current))
                    Wallpapers.syncPlasmaWallpaper(Wallpapers.current);
                else if (!checked)
                    readWallpaperProc.running = true;
            }
        }

        NavRow {
            visible: !Config.lock.syncWallpaper
            Layout.fillWidth: true
            icon: "image"
            label: qsTr("Lock screen wallpaper")
            status: root.customWallpaperPath ? root.customWallpaperPath.split("/").pop() : qsTr("Select an image...")
            onClicked: browseDialog.open()

            FileDialog {
                id: browseDialog

                title: qsTr("Select lock screen wallpaper")
                filterLabel: qsTr("Image files")
                filters: Images.validImageExtensions
                onAccepted: path => {
                    root.customWallpaperPath = path;
                    Quickshell.execDetached(["kwriteconfig6", "--file", "kscreenlockerrc", "--group", "Greeter", "--group", "Wallpaper", "--group", "org.kde.image", "--group", "General", "--key", "Image", "file://" + path]);
                }
            }
        }

        ToggleRow {
            last: true
            Layout.fillWidth: true
            text: qsTr("Blur wallpaper")
            subtext: qsTr("Blur the entire wallpaper, not just behind the widgets")
            reset: ({ node: GlobalConfig.lock, setting: "blurWallpaper" })
            checked: Config.lock.blurWallpaper
            onToggled: {
                GlobalConfig.lock.blurWallpaper = checked;
                GlobalConfig.save();
            }
        }

        SectionHeader {
            text: qsTr("Authentication")
        }

        ToggleRow {
            first: true
            Layout.fillWidth: true
            text: qsTr("Fingerprint unlock")
            subtext: qsTr("Allow fingerprint authentication on the lock screen")
            reset: ({ node: GlobalConfig.lock, setting: "enableFprint" })
            checked: Config.lock.enableFprint
            onToggled: {
                GlobalConfig.lock.enableFprint = checked;
                GlobalConfig.save();
            }
        }

        SelectRow {
            last: true
            Layout.fillWidth: true
            label: qsTr("Fingerprint attempts")
            subtext: qsTr("Tries before falling back to password")
            active: {
                for (let i = 0; i < fprintTriesItems.length; i++) {
                    if (fprintTriesItems[i].value === Config.lock.maxFprintTries)
                        return fprintTriesItems[i];
                }
                return fprintTriesItems[2];
            }
            menuItems: fprintTriesItems
            onSelected: item => {
                GlobalConfig.lock.maxFprintTries = item.value;
                GlobalConfig.save();
            }
        }

        SectionHeader {
            text: qsTr("General")
        }

        ToggleRow {
            first: true
            Layout.fillWidth: true
            text: qsTr("Lock screen transitions")
            subtext: qsTr("Animate when locking and unlocking")
            reset: ({ node: GlobalConfig.lock, setting: "animateTransitions" })
            checked: Config.lock.animateTransitions
            onToggled: {
                GlobalConfig.lock.animateTransitions = checked;
                GlobalConfig.save();
            }
        }

        SelectRow {
            Layout.fillWidth: true
            label: qsTr("Profile picture shape")
            subtext: qsTr("Choose the shape of the profile picture on the lock screen")
            fallbackIcon: "person"
            fallbackText: qsTr("Pentagon")
            active: {
                for (let i = 0; i < lockShapeItems.length; i++) {
                    if (lockShapeItems[i].value === GlobalConfig.lock.profilePicShape)
                        return lockShapeItems[i];
                }
                return lockShapeItems[0];
            }
            menuItems: lockShapeItems
            onSelected: item => {
                GlobalConfig.lock.profilePicShape = item.value;
                GlobalConfig.save();
            }
        }

        ToggleRow {
            Layout.fillWidth: true
            text: qsTr("Rotate profile picture shape")
            subtext: qsTr("Continuously rotate the profile picture shape")
            reset: ({ node: GlobalConfig.lock, setting: "rotateProfilePic" })
            checked: Config.lock.rotateProfilePic
            onToggled: {
                GlobalConfig.lock.rotateProfilePic = checked;
                GlobalConfig.save();
            }
        }

        ToggleRow {
            Layout.fillWidth: true
            text: qsTr("Lock on startup")
            subtext: qsTr("Lock the session shortly after logging in")
            reset: ({ node: GlobalConfig.lock, setting: "lockOnStartup" })
            checked: Config.lock.lockOnStartup
            onToggled: {
                GlobalConfig.lock.lockOnStartup = checked;
                GlobalConfig.save();
            }
        }

        ToggleRow {
            Layout.fillWidth: true
            text: qsTr("Hide notifications")
            subtext: qsTr("Hide notification previews until you unlock")
            reset: ({ node: GlobalConfig.lock, setting: "hideNotifs" })
            checked: Config.lock.hideNotifs
            onToggled: {
                GlobalConfig.lock.hideNotifs = checked;
                GlobalConfig.save();
            }
        }

        ToggleRow {
            last: true
            Layout.fillWidth: true
            text: qsTr("Recolor logo")
            subtext: qsTr("Tint the lock screen artwork to match the palette")
            reset: ({ node: GlobalConfig.lock, setting: "recolourLogo" })
            checked: Config.lock.recolourLogo
            onToggled: {
                GlobalConfig.lock.recolourLogo = checked;
                GlobalConfig.save();
            }
        }

        SectionHeader {
            text: qsTr("Secondary monitor")
        }

        SelectRow {
            first: true
            last: true
            label: qsTr("Secondary monitor mode")
            subtext: qsTr("Choose what is displayed on secondary or vertical monitors while locked")
            menuItems: root.secondaryScreenModeItems
            active: root.secondaryScreenModeItems.find(item => item.value === GlobalConfig.lock.secondaryScreenMode) ?? root.secondaryScreenModeItems[1]
            onSelected: item => {
                GlobalConfig.lock.secondaryScreenMode = item.value;
                GlobalConfig.save();
            }
        }

        SectionHeader {
            text: qsTr("Style & typography")
        }

        TextFieldRow {
            first: true
            label: qsTr("Custom greeting")
            subtext: qsTr("Shown below the profile picture; leave empty for the default time-based greeting")
            value: GlobalConfig.lock.customGreeting
            placeholderText: qsTr("Default greeting")
            onEditingFinished: value => {
                GlobalConfig.lock.customGreeting = value.trim();
                GlobalConfig.save();
            }
        }

        StepperRow {
            label: qsTr("Clock size")
            subtext: qsTr("Scale multiplier for the lock screen clock on both monitors")
            reset: ({ node: GlobalConfig.lock, setting: "clockScale" })
            value: GlobalConfig.lock.clockScale
            from: 0.7
            to: 1.5
            stepSize: 0.05
            onMoved: v => {
                GlobalConfig.lock.clockScale = Math.round(v * 100) / 100;
                GlobalConfig.save();
            }
        }

        SliderRow {
            label: qsTr("Backdrop opacity")
            subtext: qsTr("Opacity of the frosted lock screen container")
            valueLabel: Math.round(GlobalConfig.lock.surfaceOpacity * 100) + "%"
            value: (GlobalConfig.lock.surfaceOpacity - 0.15) / 0.70
            onMoved: v => {
                GlobalConfig.lock.surfaceOpacity = Math.round((0.15 + v * 0.70) * 100) / 100;
                GlobalConfig.save();
            }
        }

        SliderRow {
            last: true
            label: qsTr("Card opacity")
            subtext: qsTr("Opacity of weather, media, resource and notification cards")
            valueLabel: Math.round(GlobalConfig.lock.cardOpacity * 100) + "%"
            value: (GlobalConfig.lock.cardOpacity - 0.20) / 0.70
            onMoved: v => {
                GlobalConfig.lock.cardOpacity = Math.round((0.20 + v * 0.70) * 100) / 100;
                GlobalConfig.save();
            }
        }

        SectionHeader {
            text: qsTr("Visible components")
        }

        StyledText {
            Layout.fillWidth: true
            text: qsTr("Weather, system information, media and resource cards are available in the landscape layout")
            color: Colours.palette.m3onSurfaceVariant
            font: Tokens.font.body.small
            wrapMode: Text.Wrap
        }

        ToggleRow {
            first: true
            Layout.fillWidth: true
            text: qsTr("Clock")
            subtext: qsTr("Show the clock on the lock screen")
            reset: ({ node: GlobalConfig.lock, setting: "showClock" })
            checked: Config.lock.showClock
            onToggled: {
                GlobalConfig.lock.showClock = checked;
                GlobalConfig.save();
            }
        }

        ToggleRow {
            Layout.fillWidth: true
            text: qsTr("Profile picture")
            subtext: qsTr("Show your profile picture on the lock screen")
            reset: ({ node: GlobalConfig.lock, setting: "showProfile" })
            checked: Config.lock.showProfile
            onToggled: {
                GlobalConfig.lock.showProfile = checked;
                GlobalConfig.save();
            }
        }

        ToggleRow {
            Layout.fillWidth: true
            text: qsTr("Greeting")
            subtext: qsTr("Show the greeting on the lock screen")
            reset: ({ node: GlobalConfig.lock, setting: "showGreeting" })
            checked: Config.lock.showGreeting
            onToggled: {
                GlobalConfig.lock.showGreeting = checked;
                GlobalConfig.save();
            }
        }

        ToggleRow {
            Layout.fillWidth: true
            text: qsTr("Weather")
            subtext: qsTr("Show weather on the lock screen")
            reset: ({ node: GlobalConfig.lock, setting: "showWeather" })
            checked: Config.lock.showWeather
            onToggled: {
                GlobalConfig.lock.showWeather = checked;
                GlobalConfig.save();
            }
        }

        ToggleRow {
            Layout.fillWidth: true
            text: qsTr("System information")
            subtext: qsTr("Show Caelestia system information on the lock screen")
            reset: ({ node: GlobalConfig.lock, setting: "showSystemInfo" })
            checked: Config.lock.showSystemInfo
            onToggled: {
                GlobalConfig.lock.showSystemInfo = checked;
                GlobalConfig.save();
            }
        }

        ToggleRow {
            Layout.fillWidth: true
            text: qsTr("Media player")
            subtext: qsTr("Show media controls on the lock screen")
            reset: ({ node: GlobalConfig.lock, setting: "showMedia" })
            checked: Config.lock.showMedia
            onToggled: {
                GlobalConfig.lock.showMedia = checked;
                GlobalConfig.save();
            }
        }

        ToggleRow {
            last: true
            Layout.fillWidth: true
            text: qsTr("Resource monitor")
            subtext: qsTr("Show CPU, memory and storage usage on the lock screen")
            reset: ({ node: GlobalConfig.lock, setting: "showResources" })
            checked: Config.lock.showResources
            onToggled: {
                GlobalConfig.lock.showResources = checked;
                GlobalConfig.save();
            }
        }

        SectionHeader {
            text: qsTr("Session icons")
        }

        ToggleRow {
            first: true
            Layout.fillWidth: true
            text: qsTr("Sleep")
            subtext: qsTr("Show sleep action on the lock screen")
            reset: ({ node: GlobalConfig.lock, setting: "showSleep" })
            checked: Config.lock.showSleep
            onToggled: {
                GlobalConfig.lock.showSleep = checked;
                GlobalConfig.save();
            }
        }

        ToggleRow {
            Layout.fillWidth: true
            text: qsTr("Hibernate")
            subtext: qsTr("Show hibernate action on the lock screen")
            reset: ({ node: GlobalConfig.lock, setting: "showHibernate" })
            checked: Config.lock.showHibernate
            onToggled: {
                GlobalConfig.lock.showHibernate = checked;
                GlobalConfig.save();
            }
        }

        ToggleRow {
            Layout.fillWidth: true
            text: qsTr("Switch user")
            subtext: qsTr("Show switch user action on the lock screen")
            reset: ({ node: GlobalConfig.lock, setting: "showSwitchUser" })
            checked: Config.lock.showSwitchUser
            onToggled: {
                GlobalConfig.lock.showSwitchUser = checked;
                GlobalConfig.save();
            }
        }

        ToggleRow {
            Layout.fillWidth: true
            text: qsTr("Log out")
            subtext: qsTr("Show log out action on the lock screen")
            reset: ({ node: GlobalConfig.lock, setting: "showLogout" })
            checked: Config.lock.showLogout
            onToggled: {
                GlobalConfig.lock.showLogout = checked;
                GlobalConfig.save();
            }
        }

        ToggleRow {
            Layout.fillWidth: true
            text: qsTr("Restart")
            subtext: qsTr("Show restart action on the lock screen")
            reset: ({ node: GlobalConfig.lock, setting: "showReboot" })
            checked: Config.lock.showReboot
            onToggled: {
                GlobalConfig.lock.showReboot = checked;
                GlobalConfig.save();
            }
        }

        ToggleRow {
            last: true
            Layout.fillWidth: true
            text: qsTr("Shut down")
            subtext: qsTr("Show shut down action on the lock screen")
            reset: ({ node: GlobalConfig.lock, setting: "showShutdown" })
            checked: Config.lock.showShutdown
            onToggled: {
                GlobalConfig.lock.showShutdown = checked;
                GlobalConfig.save();
            }
        }
    }
}

