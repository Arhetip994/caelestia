import QtQuick
import QtQuick.Layouts
import Qt5Compat.GraphicalEffects
import Caelestia.Services
import ".."

Item {
    id: root

    property string mode: "posterClock"
    property bool use12h: false
    property real centerScale: 1.0
    property real clockScale: 1.0
    property real surfaceOpacity: 0.54
    property real bgRadius: 42
    property real cardRadius: 26
    property var currentTime: new Date()
    property var mediaInfo: ({})
    property Item blurSource: null

    property color clSurface: "#0a0f0f"
    property color clSurfaceContainer: "#131b1a"
    property color clSurfaceContainerHigh: "#192120"
    property color clSurfaceFg: "#dce8e6"
    property color clSurfaceVariantFg: "#a2adac"
    property color clPrimary: "#9bd0cc"
    property color clSecondary: "#b0ccc9"
    property color clPrimaryFg: "#0d4845"

    signal previousRequested()
    signal playPauseRequested()
    signal nextRequested()

    readonly property bool hasMedia: Boolean(mediaInfo && mediaInfo.title)
    readonly property string effectiveMode: (mode === "mediaLyrics" && !hasMedia) ? "posterClock" : mode
    readonly property string artUrl: {
        const url = hasMedia ? (mediaInfo.artUrl || "") : "";
        return /^https?:\/\//i.test(url) ? "" : url;
    }

    readonly property string hoursText: {
        var h = root.currentTime.getHours();
        if (root.use12h) {
            h = h % 12;
            if (h === 0) h = 12;
        }
        return h < 10 ? "0" + h : "" + h;
    }

    readonly property string minutesText: {
        var m = root.currentTime.getMinutes();
        return m < 10 ? "0" + m : "" + m;
    }

    readonly property string dateText: Qt.formatDate(root.currentTime, "dddd • d MMM").toUpperCase()
    readonly property string monthYearText: Qt.formatDate(root.currentTime, "MMMM yyyy").toUpperCase()

    FontLoader {
        id: gsfFont
        source: "../../fonts/GoogleSansFlex.ttf"
    }

    readonly property string clockFontFamily: gsfFont.status === FontLoader.Ready && gsfFont.name.length > 0
        ? gsfFont.name
        : (gsfFont.name.length > 0 ? gsfFont.name : "Google Sans Flex")

    // Sync Lyrics service only when this view is active in mediaLyrics mode
    property string lastLyricsTrackKey: ""
    property real estimatedPosition: 0
    property bool isPlaying: Boolean(hasMedia && mediaInfo.status === "Playing")

    function syncLyricsTrack() {
        if (!root.visible || root.mode !== "mediaLyrics" || !root.hasMedia) {
            return;
        }
        const artist = root.mediaInfo.artist || "";
        const title = root.mediaInfo.title || "";
        const album = root.mediaInfo.album || "";
        const length = Number(root.mediaInfo.length) || 0;
        const key = artist + "\u0000" + title + "\u0000" + album;
        if (key !== root.lastLyricsTrackKey) {
            root.lastLyricsTrackKey = key;
            Lyrics.setTrack(artist, title, album, length);
        }
        if (typeof root.mediaInfo.position === "number" && root.mediaInfo.position >= 0) {
            root.estimatedPosition = root.mediaInfo.position;
        }
    }

    onMediaInfoChanged: syncLyricsTrack()
    onModeChanged: syncLyricsTrack()
    onVisibleChanged: syncLyricsTrack()

    Timer {
        interval: 1000
        repeat: true
        running: root.visible
        triggeredOnStart: true
        onTriggered: root.currentTime = new Date()
    }

    Timer {
        interval: 250
        repeat: true
        running: root.visible && root.effectiveMode === "mediaLyrics" && root.isPlaying
        onTriggered: root.estimatedPosition += 0.25
    }

    // =========================================================================
    // 1. POSTER CLOCK MODE (frameless editorial typography over clean wallpaper)
    // =========================================================================
    Item {
        id: posterClockView

        anchors.fill: parent
        visible: root.effectiveMode === "posterClock"

        ColumnLayout {
            anchors.centerIn: parent
            anchors.verticalCenterOffset: -parent.height * 0.04
            spacing: Math.round(14 * root.centerScale)

            Item {
                Layout.alignment: Qt.AlignHCenter
                implicitWidth: Math.max(posterHours.implicitWidth, posterMinutes.implicitWidth)
                implicitHeight: posterHours.implicitHeight + posterMinutes.implicitHeight - Math.round(36 * root.centerScale)

                Text {
                    id: posterHours
                    anchors.horizontalCenter: parent.horizontalCenter
                    anchors.top: parent.top
                    text: root.hoursText
                    color: root.clPrimary
                    font {
                        family: root.clockFontFamily
                        pixelSize: Math.max(80, Math.round(Math.min(root.width * 0.34, 260 * root.centerScale) * root.clockScale))
                        weight: Font.Bold
                        variableAxes: ({ "wdth": 100 })
                    }
                    layer.enabled: true
                    layer.effect: DropShadow {
                        radius: 28
                        samples: 33
                        color: Qt.rgba(0, 0, 0, 0.55)
                        verticalOffset: 6
                    }
                }

                Text {
                    id: posterMinutes
                    anchors.horizontalCenter: parent.horizontalCenter
                    anchors.top: posterHours.bottom
                    anchors.topMargin: -Math.round(36 * root.centerScale)
                    text: root.minutesText
                    color: root.clSurfaceFg
                    font {
                        family: root.clockFontFamily
                        pixelSize: Math.max(80, Math.round(Math.min(root.width * 0.34, 260 * root.centerScale) * root.clockScale))
                        weight: Font.Light
                        variableAxes: ({ "wdth": 100 })
                    }
                    layer.enabled: true
                    layer.effect: DropShadow {
                        radius: 28
                        samples: 33
                        color: Qt.rgba(0, 0, 0, 0.55)
                        verticalOffset: 6
                    }
                }
            }

            Text {
                Layout.alignment: Qt.AlignHCenter
                text: root.dateText
                color: root.clSurfaceFg
                font {
                    family: LockScreenConfig.fontHeading
                    pixelSize: Math.max(16, Math.round(22 * root.centerScale))
                    weight: Font.DemiBold
                    letterSpacing: 3.0
                }
                layer.enabled: true
                layer.effect: DropShadow {
                    radius: 16
                    samples: 21
                    color: Qt.rgba(0, 0, 0, 0.65)
                    verticalOffset: 2
                }
            }

            Rectangle {
                Layout.alignment: Qt.AlignHCenter
                Layout.topMargin: Math.round(10 * root.centerScale)
                visible: Weather.hasWeather
                implicitWidth: weatherPillRow.implicitWidth + Math.round(32 * root.centerScale)
                implicitHeight: weatherPillRow.implicitHeight + Math.round(16 * root.centerScale)
                radius: implicitHeight / 2
                color: Qt.rgba(root.clSurface.r, root.clSurface.g, root.clSurface.b, 0.45)
                border.width: 1
                border.color: Qt.rgba(root.clSurfaceVariantFg.r, root.clSurfaceVariantFg.g, root.clSurfaceVariantFg.b, 0.18)

                RowLayout {
                    id: weatherPillRow
                    anchors.centerIn: parent
                    spacing: Math.round(10 * root.centerScale)

                    Text {
                        text: Weather.icon || "cloud"
                        font.family: LockScreenConfig.fontIcon
                        font.pixelSize: Math.max(18, Math.round(22 * root.centerScale))
                        color: root.clPrimary
                    }

                    Text {
                        text: Weather.temp || ""
                        font {
                            family: LockScreenConfig.fontHeading
                            pixelSize: Math.max(16, Math.round(20 * root.centerScale))
                            weight: Font.Medium
                        }
                        color: root.clSurfaceFg
                    }
                }
            }
        }
    }

    // =========================================================================
    // 2. CALENDAR MODE (poster clock + full month calendar card)
    // =========================================================================
    Item {
        id: calendarView

        anchors.fill: parent
        visible: root.effectiveMode === "calendar"

        readonly property var calendarCells: {
            const now = root.currentTime;
            const year = now.getFullYear();
            const month = now.getMonth();
            const today = now.getDate();

            const firstOfMonth = new Date(year, month, 1);
            // Monday = 0 ... Sunday = 6
            const startOffset = (firstOfMonth.getDay() + 6) % 7;
            const daysInMonth = new Date(year, month + 1, 0).getDate();
            const daysInPrevMonth = new Date(year, month, 0).getDate();

            const cells = [];
            for (let i = 0; i < 42; i++) {
                const dayNum = i - startOffset + 1;
                if (dayNum <= 0) {
                    cells.push({ day: daysInPrevMonth + dayNum, inMonth: false, isToday: false });
                } else if (dayNum > daysInMonth) {
                    cells.push({ day: dayNum - daysInMonth, inMonth: false, isToday: false });
                } else {
                    cells.push({ day: dayNum, inMonth: true, isToday: dayNum === today });
                }
            }
            return cells;
        }

        readonly property var weekdayLabels: {
            const loc = Qt.locale();
            const labels = [];
            // Qt.Monday = 1 ... Qt.Saturday = 6, Qt.Sunday = 7
            for (let d = 1; d <= 7; d++) {
                const name = loc.dayName(d, Locale.ShortFormat);
                labels.push(name.slice(0, 2).toUpperCase());
            }
            return labels;
        }

        ColumnLayout {
            anchors.centerIn: parent
            width: Math.min(parent.width * 0.84, 720 * root.centerScale)
            spacing: Math.round(32 * root.centerScale)

            // Compact clock header
            ColumnLayout {
                Layout.alignment: Qt.AlignHCenter
                spacing: Math.round(6 * root.centerScale)

                Text {
                    Layout.alignment: Qt.AlignHCenter
                    text: root.hoursText + ":" + root.minutesText
                    color: root.clSurfaceFg
                    font {
                        family: root.clockFontFamily
                        pixelSize: Math.max(64, Math.round(112 * root.centerScale))
                        weight: Font.Medium
                    }
                    layer.enabled: true
                    layer.effect: DropShadow {
                        radius: 22
                        samples: 25
                        color: Qt.rgba(0, 0, 0, 0.55)
                        verticalOffset: 4
                    }
                }

                Text {
                    Layout.alignment: Qt.AlignHCenter
                    text: root.dateText
                    color: root.clPrimary
                    font {
                        family: LockScreenConfig.fontHeading
                        pixelSize: Math.max(14, Math.round(19 * root.centerScale))
                        weight: Font.DemiBold
                        letterSpacing: 2.4
                    }
                    layer.enabled: true
                    layer.effect: DropShadow {
                        radius: 14
                        samples: 17
                        color: Qt.rgba(0, 0, 0, 0.65)
                        verticalOffset: 2
                    }
                }
            }

            // Frosted Calendar Card
            Item {
                id: calendarCard

                Layout.fillWidth: true
                implicitHeight: calColumn.implicitHeight + Math.round(56 * root.centerScale)

                Item {
                    anchors.fill: parent
                    layer.enabled: true
                    layer.effect: OpacityMask {
                        maskSource: Rectangle {
                            width: calendarCard.width
                            height: calendarCard.height
                            radius: root.bgRadius
                        }
                    }

                    ShaderEffectSource {
                        anchors.fill: parent
                        visible: root.blurSource !== null
                        sourceItem: root.blurSource
                        sourceRect: {
                            const pt = calendarCard.mapToItem(root, 0, 0);
                            return Qt.rect(pt.x, pt.y, calendarCard.width, calendarCard.height);
                        }
                        live: true
                    }

                    Rectangle {
                        anchors.fill: parent
                        color: Qt.rgba(root.clSurface.r, root.clSurface.g, root.clSurface.b, root.surfaceOpacity)
                    }
                }

                Rectangle {
                    anchors.fill: parent
                    color: "transparent"
                    radius: root.bgRadius
                    border.width: 1
                    border.color: Qt.rgba(root.clSurfaceVariantFg.r, root.clSurfaceVariantFg.g, root.clSurfaceVariantFg.b, 0.14)
                }

                ColumnLayout {
                    id: calColumn

                    anchors.centerIn: parent
                    width: parent.width - Math.round(56 * root.centerScale)
                    spacing: Math.round(18 * root.centerScale)

                    Text {
                        Layout.alignment: Qt.AlignHCenter
                        text: root.monthYearText
                        color: root.clSurfaceFg
                        font {
                            family: LockScreenConfig.fontHeading
                            pixelSize: Math.max(16, Math.round(22 * root.centerScale))
                            weight: Font.DemiBold
                            letterSpacing: 2.0
                        }
                    }

                    GridLayout {
                        Layout.fillWidth: true
                        columns: 7
                        rowSpacing: Math.round(10 * root.centerScale)
                        columnSpacing: Math.round(6 * root.centerScale)

                        Repeater {
                            model: calendarView.weekdayLabels

                            delegate: Text {
                                required property string modelData
                                Layout.fillWidth: true
                                horizontalAlignment: Text.AlignHCenter
                                text: modelData
                                color: root.clPrimary
                                font {
                                    family: LockScreenConfig.fontHeading
                                    pixelSize: Math.max(12, Math.round(14 * root.centerScale))
                                    weight: Font.DemiBold
                                }
                            }
                        }

                        Repeater {
                            model: calendarView.calendarCells

                            delegate: Item {
                                required property var modelData
                                Layout.fillWidth: true
                                Layout.preferredHeight: Math.round(44 * root.centerScale)

                                Rectangle {
                                    anchors.centerIn: parent
                                    width: Math.round(40 * root.centerScale)
                                    height: width
                                    radius: width / 2
                                    visible: modelData.isToday
                                    color: root.clPrimary
                                }

                                Text {
                                    anchors.centerIn: parent
                                    text: String(modelData.day)
                                    color: modelData.isToday
                                        ? root.clPrimaryFg
                                        : (modelData.inMonth ? root.clSurfaceFg : Qt.rgba(root.clSurfaceVariantFg.r, root.clSurfaceVariantFg.g, root.clSurfaceVariantFg.b, 0.35))
                                    font {
                                        family: LockScreenConfig.fontHeading
                                        pixelSize: Math.max(14, Math.round(17 * root.centerScale))
                                        weight: modelData.isToday ? Font.Bold : Font.Medium
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }
    }

    // =========================================================================
    // 3. MEDIA & LYRICS MODE (large album art + controls + synced lyrics)
    // =========================================================================
    Item {
        id: mediaLyricsView

        anchors.fill: parent
        visible: root.effectiveMode === "mediaLyrics"

        readonly property list<string> lyricList: Lyrics.lyrics
        readonly property int activeLyricIndex: Lyrics.hasLyrics ? Lyrics.indexForTime(root.estimatedPosition) : -1

        onActiveLyricIndexChanged: {
            if (activeLyricIndex >= 0 && activeLyricIndex < lyricsListView.count) {
                lyricsListView.positionViewAtIndex(activeLyricIndex, ListView.Center);
            }
        }

        Item {
            id: mediaShell

            anchors.centerIn: parent
            width: Math.min(parent.width * 0.86, 760 * root.centerScale)
            height: Math.min(parent.height * 0.88, 1520 * root.centerScale)

            Item {
                anchors.fill: parent
                layer.enabled: true
                layer.effect: OpacityMask {
                    maskSource: Rectangle {
                        width: mediaShell.width
                        height: mediaShell.height
                        radius: root.bgRadius
                    }
                }

                ShaderEffectSource {
                    anchors.fill: parent
                    visible: root.blurSource !== null
                    sourceItem: root.blurSource
                    sourceRect: {
                        const pt = mediaShell.mapToItem(root, 0, 0);
                        return Qt.rect(pt.x, pt.y, mediaShell.width, mediaShell.height);
                    }
                    live: true
                }

                Rectangle {
                    anchors.fill: parent
                    color: Qt.rgba(root.clSurface.r, root.clSurface.g, root.clSurface.b, root.surfaceOpacity)
                }
            }

            Rectangle {
                anchors.fill: parent
                color: "transparent"
                radius: root.bgRadius
                border.width: 1
                border.color: Qt.rgba(root.clSurfaceVariantFg.r, root.clSurfaceVariantFg.g, root.clSurfaceVariantFg.b, 0.14)
            }

            ColumnLayout {
                anchors.fill: parent
                anchors.margins: Math.round(28 * root.centerScale)
                spacing: Math.round(20 * root.centerScale)

                // Top compact time & date bar
                RowLayout {
                    Layout.fillWidth: true

                    Text {
                        text: root.hoursText + ":" + root.minutesText
                        color: root.clPrimary
                        font {
                            family: root.clockFontFamily
                            pixelSize: Math.max(22, Math.round(28 * root.centerScale))
                            weight: Font.DemiBold
                        }
                    }

                    Item { Layout.fillWidth: true }

                    Text {
                        text: root.dateText
                        color: root.clSurfaceVariantFg
                        font {
                            family: LockScreenConfig.fontHeading
                            pixelSize: Math.max(12, Math.round(14 * root.centerScale))
                            weight: Font.Medium
                            letterSpacing: 1.4
                        }
                    }
                }

                // Large square album art
                Item {
                    id: artFrame

                    readonly property real side: Math.min(parent.width * 0.62, mediaShell.height * 0.28, 340 * root.centerScale)
                    Layout.alignment: Qt.AlignHCenter
                    Layout.preferredWidth: side
                    Layout.preferredHeight: side

                    Rectangle {
                        anchors.fill: parent
                        radius: root.cardRadius
                        color: root.clSurfaceContainerHigh

                        Text {
                            anchors.centerIn: parent
                            visible: coverImg.status !== Image.Ready
                            text: "music_note"
                            font.family: LockScreenConfig.fontIcon
                            font.pixelSize: Math.round(artFrame.side * 0.35)
                            color: root.clSurfaceVariantFg
                        }
                    }

                    Item {
                        anchors.fill: parent
                        visible: coverImg.status === Image.Ready
                        layer.enabled: true
                        layer.effect: OpacityMask {
                            maskSource: Rectangle {
                                width: artFrame.width
                                height: artFrame.height
                                radius: root.cardRadius
                            }
                        }

                        Image {
                            id: coverImg
                            anchors.fill: parent
                            source: root.artUrl
                            fillMode: Image.PreserveAspectCrop
                            asynchronous: true
                        }
                    }
                }

                // Title, Artist & Controls
                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: Math.round(6 * root.centerScale)

                    Text {
                        Layout.fillWidth: true
                        horizontalAlignment: Text.AlignHCenter
                        text: root.mediaInfo.title || ""
                        color: root.clSurfaceFg
                        elide: Text.ElideRight
                        font {
                            family: LockScreenConfig.fontHeading
                            pixelSize: Math.max(18, Math.round(24 * root.centerScale))
                            weight: Font.Bold
                        }
                    }

                    Text {
                        Layout.fillWidth: true
                        horizontalAlignment: Text.AlignHCenter
                        text: root.mediaInfo.artist || ""
                        color: root.clSurfaceVariantFg
                        elide: Text.ElideRight
                        font {
                            family: LockScreenConfig.fontHeading
                            pixelSize: Math.max(14, Math.round(17 * root.centerScale))
                            weight: Font.Medium
                        }
                    }

                    RowLayout {
                        Layout.alignment: Qt.AlignHCenter
                        Layout.topMargin: Math.round(8 * root.centerScale)
                        spacing: Math.round(18 * root.centerScale)

                        Rectangle {
                            implicitWidth: Math.round(44 * root.centerScale)
                            implicitHeight: implicitWidth
                            radius: implicitWidth / 2
                            color: Qt.rgba(255, 255, 255, 0.10)

                            Text {
                                anchors.centerIn: parent
                                text: "skip_previous"
                                font.family: LockScreenConfig.fontIcon
                                font.pixelSize: Math.round(24 * root.centerScale)
                                color: root.clSurfaceFg
                            }

                            MouseArea {
                                anchors.fill: parent
                                cursorShape: Qt.PointingHandCursor
                                onClicked: root.previousRequested()
                            }
                        }

                        Rectangle {
                            implicitWidth: Math.round(72 * root.centerScale)
                            implicitHeight: Math.round(46 * root.centerScale)
                            radius: implicitHeight / 2
                            color: root.clPrimary

                            Text {
                                anchors.centerIn: parent
                                text: root.isPlaying ? "pause" : "play_arrow"
                                font.family: LockScreenConfig.fontIcon
                                font.pixelSize: Math.round(28 * root.centerScale)
                                color: root.clPrimaryFg
                            }

                            MouseArea {
                                anchors.fill: parent
                                cursorShape: Qt.PointingHandCursor
                                onClicked: root.playPauseRequested()
                            }
                        }

                        Rectangle {
                            implicitWidth: Math.round(44 * root.centerScale)
                            implicitHeight: implicitWidth
                            radius: implicitWidth / 2
                            color: Qt.rgba(255, 255, 255, 0.10)

                            Text {
                                anchors.centerIn: parent
                                text: "skip_next"
                                font.family: LockScreenConfig.fontIcon
                                font.pixelSize: Math.round(24 * root.centerScale)
                                color: root.clSurfaceFg
                            }

                            MouseArea {
                                anchors.fill: parent
                                cursorShape: Qt.PointingHandCursor
                                onClicked: root.nextRequested()
                            }
                        }
                    }
                }

                // Divider
                Rectangle {
                    Layout.fillWidth: true
                    Layout.preferredHeight: 1
                    color: Qt.rgba(root.clSurfaceVariantFg.r, root.clSurfaceVariantFg.g, root.clSurfaceVariantFg.b, 0.16)
                }

                // Lyrics pane
                Item {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    clip: true

                    ListView {
                        id: lyricsListView

                        anchors.fill: parent
                        visible: Lyrics.hasLyrics
                        model: mediaLyricsView.lyricList
                        spacing: Math.round(14 * root.centerScale)
                        clip: true
                        highlightMoveDuration: 350
                        highlightMoveVelocity: -1

                        delegate: Text {
                            required property string modelData
                            required property int index

                            readonly property bool isCurrent: index === mediaLyricsView.activeLyricIndex

                            width: lyricsListView.width
                            horizontalAlignment: Text.AlignHCenter
                            wrapMode: Text.WordWrap
                            text: modelData
                            color: isCurrent ? root.clPrimary : root.clSurfaceFg
                            opacity: mediaLyricsView.activeLyricIndex < 0 ? 0.85 : (isCurrent ? 1.0 : 0.42)
                            font {
                                family: LockScreenConfig.fontHeading
                                pixelSize: Math.max(15, Math.round((isCurrent ? 22 : 17) * root.centerScale))
                                weight: isCurrent ? Font.Bold : Font.Medium
                            }

                            Behavior on opacity { NumberAnimation { duration: 220 } }
                        }
                    }

                    Text {
                        anchors.centerIn: parent
                        visible: !Lyrics.hasLyrics
                        width: parent.width * 0.85
                        horizontalAlignment: Text.AlignHCenter
                        wrapMode: Text.WordWrap
                        text: Lyrics.loading ? qsTr("Loading lyrics…") : qsTr("No lyrics available")
                        color: root.clSurfaceVariantFg
                        opacity: 0.7
                        font {
                            family: LockScreenConfig.fontHeading
                            pixelSize: Math.max(14, Math.round(17 * root.centerScale))
                        }
                    }
                }
            }
        }
    }
}
