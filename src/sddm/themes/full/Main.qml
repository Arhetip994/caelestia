import Qt5Compat.GraphicalEffects
import QtQuick
import QtQuick.Controls
import QtQuick.Effects
import QtQuick.Layouts
import QtQuick.Window
import "components"
import "widgets"

Rectangle {
    id: root

    property bool ap: config.ap === "true" ? true : false
    property bool sessionPickerEnabled: config.sessionPicker === "true" ? true : false
    property string avatarShape: {
        const shape = config.AvatarShape || "hexagon";
        return (shape !== "hexagon" && shape !== "circle") ? "hexagon" : shape;
    }
    property bool welcomeMessageEnabled: config.enableWelcomeMessage !== "false"
    property bool firstInput: welcomeMessageEnabled
    property bool loading: false
    property string buffer
    property real welcomeBgBlurAmount: parseFloat(config.welcomeBgBlurAmount) || 1
    property bool welcomeBgBlur: config.welcomeBgBlur === "true"
    property real mainCardBlurAmount: parseFloat(config.mainCardBlurAmount) || 1
    property real mainCardComponentsOpacity: {
        const value = parseFloat(config.mainCardComponentsOpacity);
        if (isNaN(value) || value < 0.6)
            return 1;

        return value;
    }
    property bool capsLockOn: false
    property bool mainCardBgBlur: config.mainCardBgBlur === "true"
    property int sessionIndex: sessionPickerBtn.selectedIndex
    property real largeRadius: mainCard.radius
    property real midRadius: mainCard.radius / 1.4
    property real smallRadius: mainCard.radius / 2

    readonly property bool isPortrait: height > width * 1.15
    readonly property bool isSecondaryScreen: {
        const screens = Qt.application.screens;
        if (!screens || screens.length <= 1)
            return false;
        let hasLandscape = false;
        for (let i = 0; i < screens.length; i++) {
            if (screens[i].width >= screens[i].height) {
                hasLandscape = true;
                break;
            }
        }
        if (hasLandscape && root.isPortrait)
            return true;
        if (hasLandscape && !root.isPortrait) {
            for (let i = 0; i < screens.length; i++) {
                if (screens[i].width >= screens[i].height)
                    return Screen.name !== screens[i].name;
            }
        }
        return Screen.name !== screens[0].name;
    }

    width: 1920
    height: 1080
    color: "#131313"

    Connections {
        function onLoginFailed() {
            root.buffer = "";
            root.loading = false;
            inputRect.color = config.subComponents;
            inputRect.shake();
        }

        function onLoginSucceeded() {
            root.loading = false;
            inputRect.color = config.subComponents;
        }

        target: sddm
    }

    AnimatedImage {
        id: background

        anchors.fill: parent
        source: "assets/background"
        fillMode: Image.PreserveAspectCrop
        onStatusChanged: {
            if (status === Image.Error)
                console.log("Background missing, using fallback color");
        }

        Loader {
            id: videoLoader

            anchors.fill: parent
            source: "components/VideoBackground.qml"
        }

        Rectangle {
            anchors.fill: parent
            color: "#000000"
            opacity: root.firstInput ? 0 : 0.4

            Behavior on opacity {
                NumberAnimation {
                    duration: 300
                    easing: Easing.InOutCubic
                }
            }
        }
    }

    Item {
        id: keylogger

        focus: !root.isSecondaryScreen
        Keys.onPressed: function (event) {
            if (event.key === Qt.Key_Escape) {
                if (root.welcomeMessageEnabled)
                    root.firstInput = true;

                root.buffer = "";
                return;
            }
            if (event.key === Qt.Key_CapsLock) {
                root.capsLockOn = !root.capsLockOn;
                return;
            }
            if (event.key === Qt.Key_Tab)
                return;

            if (root.firstInput) {
                root.firstInput = false;
                return;
            }
            if (event.key === Qt.Key_Right) {
                if (userPicker.currentIndex < userModel.count - 1)
                    userPicker.currentIndex += 1;

                return;
            }
            if (event.key === Qt.Key_Left) {
                if (userPicker.currentIndex > 0)
                    userPicker.currentIndex -= 1;

                return;
            }
            if (event.key === Qt.Key_Up) {
                if (sessionPickerBtn.selectedIndex < sessionPickerBtn.count - 1)
                    sessionPickerBtn.selectedIndex += 1;

                return;
            }
            if (event.key === Qt.Key_Down) {
                if (sessionPickerBtn.selectedIndex > 0)
                    sessionPickerBtn.selectedIndex -= 1;

                return;
            }
            if (event.key === Qt.Key_Backspace) {
                root.buffer = root.buffer.slice(0, -1);
                return;
            }
            if (event.key === Qt.Key_Enter || event.key === Qt.Key_Return) {
                sddm.login(userPicker.currentText, root.buffer, root.sessionIndex);
                root.buffer = "";
                root.loading = true;
                return;
            }
            root.buffer += event.text;
        }
    }

    MultiEffect {
        blurEnabled: true
        source: background
        blur: root.firstInput ? 0 : 1
        autoPaddingEnabled: false
        blurMultiplier: 1
        blurMax: 64
        anchors.fill: background

        Behavior on blur {
            NumberAnimation {
                duration: 400
                easing: Easing.InOutCubic
            }
        }
    }

    Greeting {
        visible: !root.isSecondaryScreen
        anchors.centerIn: parent
        firstInput: root.firstInput
        mainCardRadius: root.midRadius
        rootHeight: root.height
        rootWidth: root.width
        greetingText: greeting.welcomeString
        username: userPicker.currentText
        blurAmount: root.welcomeBgBlurAmount
        blurEnabled: root.welcomeBgBlur
        videoSourceItem: videoLoader.item ? (videoLoader.item as VideoBackground).activeVideoItem : null
    }

    Rectangle {
        id: mainCard

        property date currentTime: new Date()
        // Qt.formatDate with a format string always writes English day and month names;
        // toLocaleDateString uses the names of the system language.
        property string day: currentTime.toLocaleDateString(Qt.locale(), "dddd").toUpperCase()
        property string date: currentTime.toLocaleDateString(Qt.locale(), "d MMM").toUpperCase()
        readonly property var fontAxesTitle: ({
                "wght": 500,
                "wdth": 30,
                "ROND": 25,
                "opsz": 224
            })

        width: 1350
        height: 750
        visible: !root.isSecondaryScreen
        scale: (root.firstInput ? 0.5 : 1) * Math.min(1.0, (root.width * 0.94) / 1350)
        opacity: root.firstInput ? 0 : 1
        anchors.centerIn: parent
        radius: 70
        color: "transparent"

        BlurWrapper {
            anchors.centerIn: parent
            targetWidth: mainCard.width
            targetHeight: mainCard.height
            animDuration: 0
            blurAmount: root.mainCardBlurAmount
            bgColor: config.mainCard
            visibleState: !root.firstInput
            radius: 50
            videoSourceItem: videoLoader.item ? (videoLoader.item as VideoBackground).activeVideoItem : null
        }

        MainClock {
            anchors.horizontalCenter: mainCard.horizontalCenter
            anchors.top: mainCard.top
            anchors.topMargin: 170
            firstInput: root.firstInput
            mainCardComponentsOpacity: root.mainCardComponentsOpacity
            ap: root.ap
        }

        FontLoader {
            id: googleSansFlex

            source: "assets/google-sans-flex/GoogleSansFlex.ttf"
        }

        Text {
            anchors.horizontalCenter: mainCard.horizontalCenter
            anchors.top: mainCard.top
            anchors.topMargin: 267
            anchors.bottom: parent.bottom
            color: config.text
            text: mainCard.day + " • " + mainCard.date
            font.pixelSize: 22
            font.family: googleSansFlex.name
            font.bold: true
            font.variableAxes: mainCard.fontAxesTitle
        }

        RowLayout {
            anchors.fill: parent
            anchors.margins: 15
            spacing: 40

            ColumnLayout {
                spacing: 13
                Layout.alignment: Qt.AlignLeft

                Rectangle {
                    id: topLeftRect

                    width: 390
                    height: 220
                    color: config.subComponents
                    radius: root.midRadius
                    opacity: root.firstInput ? 0 : root.mainCardComponentsOpacity
                    clip: true

                    WelcomeText {
                        id: greeting

                        anchors.centerIn: parent
                        username: userPicker.currentText
                    }

                    Behavior on opacity {
                        NumberAnimation {
                            duration: 300
                            easing.type: Easing.OutBack
                        }
                    }
                }

                Rectangle {
                    id: middleLeftRect

                    width: 390
                    Layout.fillHeight: true
                    color: config.subComponents
                    radius: mainCard.radius / 4
                    opacity: root.firstInput ? 0 : root.mainCardComponentsOpacity
                    clip: true

                    CaelestiaFetch {
                        firstInput: root.firstInput
                        currentUser: userPicker.currentText
                        currentSessionName: sessionPickerBtn.currentText
                        rectHeight: middleLeftRect.height
                    }

                    Behavior on opacity {
                        NumberAnimation {
                            duration: 300
                            easing.type: Easing.OutBack
                        }
                    }
                }

                Rectangle {
                    id: bottomLeftRect

                    width: 390
                    height: 190
                    color: "transparent"
                    bottomLeftRadius: mainCard.radius / 1.9
                    radius: root.midRadius / 1.7
                    opacity: root.firstInput ? 0 : root.mainCardComponentsOpacity

                    SystemButtons {
                        anchors.horizontalCenter: parent.horizontalCenter
                        rectHeight: bottomLeftRect.height
                        rectWidth: bottomLeftRect.height - 1
                        rectRadius: bottomLeftRect.radius
                        rectBigRadius: mainCard.radius / 1.9
                    }

                    Behavior on opacity {
                        NumberAnimation {
                            duration: 300
                            easing.type: Easing.OutBack
                        }
                    }
                }
            }

            ColumnLayout {
                Layout.alignment: Qt.AlignHCenter
                Layout.fillWidth: true
                spacing: 0

                Rectangle {
                    Layout.alignment: Qt.AlignHCenter
                    color: "transparent"
                    width: 300
                    height: 140
                }

                Item {
                    height: 45
                }

                Avatar {
                    avatarShape: root.avatarShape
                    currentUserIndex: userPicker.currentIndex
                    userModel: userModel
                    Layout.alignment: Qt.AlignHCenter
                    Layout.preferredWidth: root.avatarShape === "circle" ? 260 : 330
                    Layout.preferredHeight: root.avatarShape === "circle" ? 260 : 300
                    Layout.leftMargin: root.avatarShape === "circle" ? 0 : 34
                    Layout.topMargin: root.avatarShape === "circle" ? 20 : 0
                    Layout.bottomMargin: root.avatarShape === "circle" ? 20 : 0
                    opacity: root.firstInput ? 0 : root.mainCardComponentsOpacity

                    Behavior on opacity {
                        NumberAnimation {
                            duration: 300
                            easing.type: Easing.OutBack
                        }
                    }
                }

                PasswordInput {
                    id: inputRect

                    Layout.alignment: Qt.AlignHCenter
                    mainCardComponentsOpacity: root.mainCardComponentsOpacity
                    firstInput: root.firstInput
                    isLoading: root.loading
                    buffer: root.buffer
                    currentUser: userPicker.currentText
                    sessionIndex: root.sessionIndex
                }

                Text {
                    Layout.margins: 10
                    Layout.alignment: Qt.AlignHCenter
                    text: "Caps Lock is activated!"
                    font.pointSize: 8
                    font.family: "Roboto"
                    color: config.text
                    opacity: 0 // Its buggy rnm fix later

                    Behavior on opacity {
                        NumberAnimation {
                            duration: 300
                            easing: Easing.InOutCubic
                        }
                    }
                }

                Item {
                    height: 20
                }
            }

            ColumnLayout {
                spacing: 13
                Layout.alignment: Qt.AlignRight

                Rectangle {
                    id: topRightRect

                    width: 390
                    height: 355
                    color: config.subComponents
                    radius: root.smallRadius
                    opacity: root.firstInput ? 0 : root.mainCardComponentsOpacity

                    RandomQuote {
                        maxWidth: topRightRect.width - 40
                        color: config.text
                    }

                    Behavior on opacity {
                        NumberAnimation {
                            duration: 300
                            easing.type: Easing.OutBack
                        }
                    }
                }

                Rectangle {
                    id: bottomRightRect

                    width: 390
                    height: 355
                    color: config.subComponents
                    bottomRightRadius: mainCard.radius / 1.9
                    radius: mainCard.radius / 4
                    opacity: root.firstInput ? 0 : root.mainCardComponentsOpacity

                    Image {
                        id: dino

                        width: 300
                        height: 150
                        source: "assets/dino.png"
                        anchors.centerIn: parent
                        fillMode: Image.PreserveAspectCrop
                        layer.enabled: true

                        layer.effect: ColorOverlay {
                            color: config.inverseOnSurface
                        }
                    }

                    Text {
                        renderType: Text.NativeRendering
                        text: "Unlock for notifications"
                        color: config.inverseOnSurface
                        font.family: "CaskaydiaCove NF"
                        font.pointSize: 12
                        anchors.horizontalCenter: parent.horizontalCenter
                        anchors.bottom: parent.bottom
                        anchors.bottomMargin: 50
                    }

                    Behavior on opacity {
                        NumberAnimation {
                            duration: 300
                            easing.type: Easing.OutBack
                        }
                    }
                }
            }
        }

        SessionPicker {
            id: sessionPickerBtn

            anchors.top: parent.top
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.topMargin: mainCard.height - 100
            opacity: root.firstInput ? 0 : root.mainCardComponentsOpacity
            visible: root.sessionPickerEnabled

            Behavior on opacity {
                NumberAnimation {
                    duration: 300
                    easing.type: Easing.OutBack
                }
            }
        }

        Behavior on scale {
            NumberAnimation {
                duration: 300
                easing.type: Easing.OutBack
            }
        }

        Behavior on opacity {
            NumberAnimation {
                duration: 300
                easing.type: Easing.OutBack
            }
        }
    }

    ComboBox {
        id: userPicker

        width: 190
        height: 50
        anchors.right: parent.right
        anchors.top: parent.top
        model: userModel
        currentIndex: userModel.lastIndex
        textRole: "name"
        font.family: "Rubik"
        font.pixelSize: 20
        visible: false

        background: Rectangle {
            color: "#BF131313"
            radius: 30
            border.color: "#353535"
            border.width: 1
        }

        contentItem: Text {
            renderType: Text.NativeRendering
            text: userPicker.displayText
            font: userPicker.font
            color: "#e2e2e2"
            verticalAlignment: Text.AlignVCenter
            horizontalAlignment: Text.AlignHCenter
            leftPadding: 0
            rightPadding: 0
            topPadding: 0
            bottomPadding: 0
            anchors.fill: parent
        }

        indicator: Canvas {
            x: userPicker.width - 30
            y: (userPicker.height - 6) / 2
            width: 12
            height: 6
            onPaint: {
                var context = getContext("2d");
                context.reset();
                context.moveTo(0, 0);
                context.lineTo(width, 0);
                context.lineTo(width / 2, height);
                context.closePath();
                context.fillStyle = "#4cdadb";
                context.fill();
            }
        }
    }

    // Clean secondary / vertical monitor view: blurred wallpaper + poster clock + weather
    Item {
        id: secondaryClockOverlay

        anchors.fill: parent
        visible: root.isSecondaryScreen

        property date now: new Date()
        property string weatherTemp: ""
        property string weatherDesc: ""
        property string weatherIcon: "cloud"
        property int weatherRetries: 0

        readonly property string hoursText: {
            var h = now.getHours();
            if (root.ap) {
                h = h % 12;
                if (h === 0) h = 12;
            }
            return h < 10 ? "0" + h : "" + h;
        }
        readonly property string minutesText: {
            var m = now.getMinutes();
            return m < 10 ? "0" + m : "" + m;
        }
        readonly property string dateLine: now.toLocaleDateString(Qt.locale(), "dddd • d MMM").toUpperCase()

        function wmoInfo(code, isDay) {
            if (code === 0) return { icon: isDay ? "sunny" : "bedtime", desc: "Ясно" };
            if (code === 1 || code === 2) return { icon: isDay ? "partly_cloudy_day" : "partly_cloudy_night", desc: "Переменная облачность" };
            if (code === 3) return { icon: "cloud", desc: "Пасмурно" };
            if (code === 45 || code === 48) return { icon: "foggy", desc: "Туман" };
            if (code >= 51 && code <= 67) return { icon: "rainy", desc: "Дождь" };
            if (code >= 71 && code <= 77) return { icon: "weather_snowy", desc: "Снег" };
            if (code >= 80 && code <= 82) return { icon: "rainy", desc: "Ливень" };
            if (code >= 85 && code <= 86) return { icon: "weather_snowy", desc: "Снегопад" };
            if (code >= 95) return { icon: "thunderstorm", desc: "Гроза" };
            return { icon: "cloud", desc: "" };
        }

        function fetchWeatherFor(lat, lon) {
            var xhr = new XMLHttpRequest();
            xhr.onreadystatechange = function() {
                if (xhr.readyState !== XMLHttpRequest.DONE) return;
                if (xhr.status === 200) {
                    try {
                        var data = JSON.parse(xhr.responseText);
                        var cur = data.current || data.current_weather;
                        if (cur) {
                            var t = Math.round(cur.temperature_2m !== undefined ? cur.temperature_2m : cur.temperature);
                            var code = cur.weather_code !== undefined ? cur.weather_code : cur.weathercode;
                            var isDay = cur.is_day !== undefined ? cur.is_day === 1 : true;
                            var info = secondaryClockOverlay.wmoInfo(code, isDay);
                            secondaryClockOverlay.weatherTemp = (t > 0 ? "+" : "") + t + "°C";
                            secondaryClockOverlay.weatherIcon = info.icon;
                            secondaryClockOverlay.weatherDesc = info.desc;
                        }
                    } catch (e) {}
                } else if (secondaryClockOverlay.weatherRetries < 3) {
                    secondaryClockOverlay.weatherRetries++;
                    weatherRetryTimer.restart();
                }
            };
            xhr.open("GET", "https://api.open-meteo.com/v1/forecast?latitude=" + lat + "&longitude=" + lon + "&current=temperature_2m,weather_code,is_day&timezone=auto");
            xhr.send();
        }

        function loadWeather() {
            if (!root.isSecondaryScreen)
                return;
            var lat = config.weatherLat || "";
            var lon = config.weatherLon || "";
            if (lat && lon) {
                fetchWeatherFor(lat, lon);
                return;
            }
            var geo = new XMLHttpRequest();
            geo.onreadystatechange = function() {
                if (geo.readyState !== XMLHttpRequest.DONE) return;
                if (geo.status === 200) {
                    try {
                        var g = JSON.parse(geo.responseText);
                        if (g.latitude !== undefined && g.longitude !== undefined) {
                            secondaryClockOverlay.fetchWeatherFor(g.latitude, g.longitude);
                            return;
                        }
                    } catch (e) {}
                }
                if (secondaryClockOverlay.weatherRetries < 3) {
                    secondaryClockOverlay.weatherRetries++;
                    weatherRetryTimer.restart();
                }
            };
            geo.open("GET", "https://ipwho.is/?fields=latitude,longitude");
            geo.send();
        }

        Component.onCompleted: {
            if (root.isSecondaryScreen)
                loadWeather();
        }

        Timer {
            interval: 1000
            repeat: true
            running: root.isSecondaryScreen
            onTriggered: secondaryClockOverlay.now = new Date()
        }

        Timer {
            id: weatherRetryTimer
            interval: 4000
            repeat: false
            onTriggered: secondaryClockOverlay.loadWeather()
        }

        ColumnLayout {
            anchors.centerIn: parent
            spacing: 18

            ColumnLayout {
                Layout.alignment: Qt.AlignHCenter
                spacing: -34

                Text {
                    Layout.alignment: Qt.AlignHCenter
                    text: secondaryClockOverlay.hoursText
                    color: config.text || "#e2e2e2"
                    font.family: googleSansFlex.name
                    font.pixelSize: Math.max(120, Math.round(Math.min(root.width * 0.28, 220)))
                    font.weight: Font.Bold
                    font.variableAxes: ({ "wght": 600, "wdth": 85 })
                }

                Text {
                    Layout.alignment: Qt.AlignHCenter
                    text: secondaryClockOverlay.minutesText
                    color: config.text || "#e2e2e2"
                    opacity: 0.85
                    font.family: googleSansFlex.name
                    font.pixelSize: Math.max(120, Math.round(Math.min(root.width * 0.28, 220)))
                    font.weight: Font.Light
                    font.variableAxes: ({ "wght": 300, "wdth": 85 })
                }
            }

            Text {
                Layout.alignment: Qt.AlignHCenter
                text: secondaryClockOverlay.dateLine
                color: config.text || "#e2e2e2"
                opacity: 0.9
                font.family: "Rubik"
                font.pixelSize: 20
                font.weight: Font.DemiBold
                font.letterSpacing: 3.0
            }

            Rectangle {
                visible: secondaryClockOverlay.weatherTemp.length > 0
                Layout.alignment: Qt.AlignHCenter
                Layout.topMargin: 10
                implicitWidth: secWeatherRow.implicitWidth + 36
                implicitHeight: secWeatherRow.implicitHeight + 20
                radius: implicitHeight / 2
                color: Qt.rgba(0.08, 0.10, 0.10, 0.55)
                border.width: 1
                border.color: Qt.rgba(1, 1, 1, 0.16)

                RowLayout {
                    id: secWeatherRow
                    anchors.centerIn: parent
                    spacing: 10

                    Text {
                        text: secondaryClockOverlay.weatherIcon
                        font.family: "Material Symbols Rounded"
                        font.pixelSize: 24
                        color: config.text || "#e2e2e2"
                    }

                    Text {
                        text: secondaryClockOverlay.weatherTemp
                        color: config.text || "#e2e2e2"
                        font.family: "Rubik"
                        font.pixelSize: 20
                        font.weight: Font.Bold
                    }

                    Text {
                        visible: secondaryClockOverlay.weatherDesc.length > 0
                        text: "·  " + secondaryClockOverlay.weatherDesc
                        color: config.text || "#e2e2e2"
                        opacity: 0.78
                        font.family: "Rubik"
                        font.pixelSize: 16
                    }
                }
            }
        }
    }
}
