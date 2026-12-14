pragma ComponentBehavior: Bound

import "dash"
import "CardLayout.js" as Cards
import QtQuick
import Caelestia.Config
import qs.components
import qs.components.filedialog
import qs.services

Item {
    id: root

    required property DrawerVisibilities visibilities
    required property ScreenState screenState
    required property FileDialog facePicker

    readonly property var arrangement: Cards.arrange(Config.dashboard.cards, Tokens.sizes.dashboard, Tokens.spacing.medium,
        weather.implicitHeight, calendar.implicitHeight, media.implicitHeight)
    implicitWidth: arrangement.width
    implicitHeight: arrangement.height

    component Card: StyledRect {
        id: card
        required property string key
        readonly property var box: root.arrangement.boxes[key]
        default property alias content: body.data

        visible: !!box
        x: box?.x ?? 0
        y: box?.y ?? 0
        width: box?.w ?? 0
        height: box?.h ?? 0
        color: Colours.tPalette.m3surfaceContainer
        radius: Tokens.rounding.large

        property Item container: Item {
            id: body
            parent: card
            anchors.centerIn: parent
            width: Math.max(card.width, card.box?.minWidth ?? 1)
            height: card.height
            scale: Math.min(1, card.width / width)
        }
    }

    Card {
        key: "profile"
        radius: Tokens.rounding.extraLarge
        Item {
            anchors.centerIn: parent
            width: Tokens.sizes.dashboard.userWidth
            height: 140
            User {
                visibilities: root.visibilities
                facePicker: root.facePicker
            }
        }
    }
    Card {
        key: "weather"
        radius: Tokens.rounding.extraLarge * 1.5
        SmallWeather { id: weather }
    }
    Card {
        key: "clock"
        DateTime { anchors.horizontalCenter: parent.horizontalCenter }
    }
    Card {
        key: "calendar"
        radius: Tokens.rounding.extraLarge
        Calendar {
            id: calendar
            anchors.verticalCenter: parent.verticalCenter
            screenState: root.screenState
        }
    }
    Card {
        key: "resources"
        Resources { anchors.horizontalCenter: parent.horizontalCenter }
    }
    Card {
        key: "media"
        radius: Tokens.rounding.extraLarge * 2
        Media {
            id: media
            anchors.horizontalCenter: parent.horizontalCenter
        }
    }
}
