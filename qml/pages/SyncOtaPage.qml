pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import QtMultimedia

Flickable {
    id: root
    contentWidth: width
    contentHeight: mainCol.implicitHeight + 32
    clip: true
    boundsBehavior: Flickable.StopAtBounds

    // Mock Sync, Alerts & OTA State (Later bound to C++ BleClient)
    property string currentTimeStr: Qt.formatTime(new Date(), "hh:mm AP")
    property int currentTempC: 21
    property string weatherCond: "Clear Night"
    property bool autoSyncOnConnect: true
    property string syncFeedback: ""

    property bool forwardCalls: true
    property bool forwardVipApps: true
    property string currentFwVersion: BleClient.fwVersion
    property string otaFeedback: ""

    function parseWifiQrPayload(payload) {
        if (!payload) return false
        var upper = payload.trim()
        if (!upper.toUpperCase().startsWith("WIFI:")) {
            root.otaFeedback = "Not a Wi-Fi QR: " + upper.substring(0, 28)
            return false
        }

        var body = upper.substring(5) // strip "WIFI:"
        var parts = body.split(";")
        var ssid = ""
        var pass = ""

        for (var i = 0; i < parts.length; i++) {
            var token = parts[i]
            if (token.startsWith("S:")) {
                ssid = token.substring(2)
            } else if (token.startsWith("P:")) {
                pass = token.substring(2)
            }
        }

        if (ssid.length > 0) {
            wifiSsidField.text = ssid
            wifiPassField.text = pass
            AppSettings.savedWifiSsid = ssid
            AppSettings.savedWifiPass = pass
            root.otaFeedback = "Scanned & saved Wi-Fi: " + ssid
            return true
        }

        root.otaFeedback = "No SSID found in: " + upper.substring(0, 32)
        return false
    }


    function weatherCodeToLabel(code) {
        if (code === 0) return "Clear"
        if (code <= 3) return "Cloudy"
        if (code <= 48) return "Fog"
        if (code <= 67) return "Rain"
        if (code <= 82) return "Showers"
        return "Storm"
    }

    function fetchWeatherAndSync() {
        var lat = BleClient.lastLat.toFixed(4)
        var lng = BleClient.lastLng.toFixed(4)
        var url = "https://api.open-meteo.com/v1/forecast?latitude=" + lat + "&longitude=" + lng + "&current_weather=true"

        var xhr = new XMLHttpRequest()
        xhr.onreadystatechange = function() {
            if (xhr.readyState === XMLHttpRequest.DONE) {
                if (xhr.status === 200) {
                    var json = JSON.parse(xhr.responseText)
                    if (json.current_weather) {
                        root.currentTempC = Math.round(json.current_weather.temperature)
                        root.weatherCond = root.weatherCodeToLabel(json.current_weather.weathercode)
                    }
                }
                root.pushSyncOverBle()
            }
        }
        xhr.open("GET", url)
        xhr.send()
    }

    function pushSyncOverBle() {
        var unixSec = Math.floor(Date.now() / 1000)
        root.currentTimeStr = Qt.formatTime(new Date(), "hh:mm AP")

        if (BleClient.isConnected) {
            // REST command: POST /sync:<unix_ts>:<tempC>:<cond>
            BleClient.post("/sync:" + unixSec + ":" + root.currentTempC + ":" + root.weatherCond)
            root.syncFeedback = "Synced " + root.currentTimeStr + " & " + root.currentTempC + "°C over BLE!"
        } else {
            root.syncFeedback = "Updated local weather (" + root.currentTempC + "°C) — connect BLE to push."
        }
    }

    // Auto-sync immediately when keychain connects
    Connections {
        target: BleClient
        function onStateChanged() {
            if (BleClient.isConnected && root.autoSyncOnConnect) {
                root.fetchWeatherAndSync()
            }
        }
    }


    Timer {
        interval: 15000
        running: true
        repeat: true
        onTriggered: root.currentTimeStr = Qt.formatTime(new Date(), "hh:mm AP")
    }

    ColumnLayout {
        id: mainCol
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.top: parent.top
        anchors.margins: 16
        spacing: 14

        // =========================================================
        // CARD 1: TIME & WEATHER SYNC
        // =========================================================
        Label {
            text: "TIME & WEATHER SYNC"
            font.pixelSize: 11; font.bold: true
            color: Theme.textSecondary
            Layout.leftMargin: 4
        }

        Rectangle {
            Layout.fillWidth: true
            implicitHeight: weatherCol.implicitHeight + 24
            radius: 12
            color: Theme.surface
            border.color: Theme.border
            border.width: 1

            ColumnLayout {
                id: weatherCol
                anchors.fill: parent
                anchors.margins: 12
                spacing: 10

                RowLayout {
                    Layout.fillWidth: true

                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: 2
                        Label {
                            text: root.currentTimeStr + "  •  " + root.currentTempC + "°C"
                            font.pixelSize: 15; font.bold: true; font.family: "Monospace"
                            color: Theme.textPrimary
                        }
                        Label {
                            text: root.weatherCond + " (Open-Meteo Local)"
                            font.pixelSize: 11
                            color: Theme.textMuted
                        }
                    }

                    Rectangle {
                        implicitWidth: 88
                        height: 34; radius: 8
                        color: Theme.accentSubtle
                        border.color: Theme.accent; border.width: 1
                        Label {
                            anchors.centerIn: parent
                            text: "Sync Now"
                            font.pixelSize: 12; font.bold: true
                            color: Theme.accent
                        }
                        MouseArea {
                            anchors.fill: parent
                            onClicked: root.fetchWeatherAndSync()
                        }
                    }
                }

                Rectangle { Layout.fillWidth: true; height: 1; color: Theme.border }

                RowLayout {
                    Layout.fillWidth: true
                    Label {
                        text: "Auto-sync on BLE connect"
                        font.pixelSize: 13
                        color: Theme.textPrimary
                        Layout.fillWidth: true
                    }
                    Switch {
                        checked: root.autoSyncOnConnect
                        onToggled: root.autoSyncOnConnect = checked
                    }
                }

                Label {
                    visible: root.syncFeedback.length > 0
                    text: root.syncFeedback
                    font.pixelSize: 11; font.bold: true
                    color: Theme.success
                }
            }
        }

        // =========================================================
        // CARD 2: PHONE ALERTS -> KEYCHAIN OLED
        // =========================================================
        Label {
            text: "PHONE ALERTS TO KEYCHAIN"
            font.pixelSize: 11; font.bold: true
            color: Theme.textSecondary
            Layout.leftMargin: 4
        }

        Rectangle {
            Layout.fillWidth: true
            implicitHeight: alertCol.implicitHeight + 24
            radius: 12
            color: Theme.surface
            border.color: Theme.border
            border.width: 1

            ColumnLayout {
                id: alertCol
                anchors.fill: parent
                anchors.margins: 12
                spacing: 8

                RowLayout {
                    Layout.fillWidth: true
                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: 1
                        Label { text: "Incoming Call Caller ID"; font.pixelSize: 13; font.bold: true; color: Theme.textPrimary }
                        Label { text: "Flash caller name & vibrate buzzer"; font.pixelSize: 11; color: Theme.textMuted }
                    }
                    Switch {
                        checked: root.forwardCalls
                        onToggled: root.forwardCalls = checked
                    }
                }

                Rectangle { Layout.fillWidth: true; height: 1; color: Theme.border }

                RowLayout {
                    Layout.fillWidth: true
                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: 1
                        Label { text: "VIP App Notifications"; font.pixelSize: 13; font.bold: true; color: Theme.textPrimary }
                        Label { text: "Forward messages & OTP banners"; font.pixelSize: 11; color: Theme.textMuted }
                    }
                    Switch {
                        checked: root.forwardVipApps
                        onToggled: root.forwardVipApps = checked
                    }
                }
            }
        }

        // =========================================================
        // CARD 3: GITHUB OTA FIRMWARE UPDATE
        // =========================================================
        Label {
            text: "FIRMWARE UPDATE (GITHUB OTA)"
            font.pixelSize: 11; font.bold: true
            color: Theme.textSecondary
            Layout.leftMargin: 4
        }

        Rectangle {
            Layout.fillWidth: true
            implicitHeight: otaCol.implicitHeight + 24
            radius: 12
            color: Theme.surface
            border.color: Theme.border
            border.width: 1

            ColumnLayout {
                id: otaCol
                anchors.fill: parent
                anchors.margins: 12
                spacing: 10

                RowLayout {
                    Layout.fillWidth: true
                    Label {
                        text: "Keychain Firmware"
                        font.pixelSize: 13; font.bold: true
                        color: Theme.textPrimary
                        Layout.fillWidth: true
                    }
                    Rectangle {
                        implicitWidth: fwLbl.implicitWidth + 14
                        implicitHeight: 22; radius: 6
                        color: Theme.bg
                        border.color: Theme.border; border.width: 1
                        Label {
                            id: fwLbl
                            anchors.centerIn: parent
                            text: root.currentFwVersion
                            font.pixelSize: 11; font.bold: true; font.family: "Monospace"
                            color: Theme.accent
                        }
                    }
                }

                RowLayout {
                    Layout.fillWidth: true
                    spacing: 8

                    TextField {
                        id: wifiSsidField
                        Layout.fillWidth: true
                        placeholderText: "Wi-Fi SSID (2.4 GHz)"
                        text: AppSettings.savedWifiSsid
                        color: Theme.textPrimary
                        font.pixelSize: 13
                        background: Rectangle {
                            radius: 8; color: Theme.bg
                            border.color: wifiSsidField.activeFocus ? Theme.accent : Theme.border
                        }
                    }

                    Rectangle {
                        implicitWidth: 74
                        height: 40
                        radius: 8
                        color: Theme.accentSubtle
                        border.color: Theme.accent
                        border.width: 1

                        Label {
                            anchors.centerIn: parent
                            text: "📷 QR"
                            font.pixelSize: 12
                            font.bold: true
                            color: Theme.accent
                        }

                        MouseArea {
                            anchors.fill: parent
                            onClicked: qrScanPopup.open()
                        }
                    }
                }

                TextField {
                    id: wifiPassField
                    Layout.fillWidth: true
                    placeholderText: "Wi-Fi Password"
                    echoMode: TextInput.Password
                    text: AppSettings.savedWifiPass
                    color: Theme.textPrimary
                    font.pixelSize: 13
                    background: Rectangle {
                        radius: 8; color: Theme.bg
                        border.color: wifiPassField.activeFocus ? Theme.accent : Theme.border
                    }
                }

                Rectangle {
                    Layout.fillWidth: true
                    height: 42; radius: 8
                    color: Theme.accent
                    Label {
                        anchors.centerIn: parent
                        text: "🚀 Push Wi-Fi & Start GitHub OTA"
                        font.pixelSize: 12; font.bold: true
                        color: Theme.accentText
                    }
                    MouseArea {
                        anchors.fill: parent
                        onClicked: {
                            var ssid = wifiSsidField.text.trim()
                            var pass = wifiPassField.text
                            if (ssid.length === 0) {
                                root.otaFeedback = "Enter a 2.4 GHz Wi-Fi SSID first."
                                return
                            }
                            AppSettings.savedWifiSsid = ssid
                            AppSettings.savedWifiPass = pass

                            if (BleClient.isConnected) {
                                BleClient.post("/wifi:" + ssid + ":" + pass)
                                BleClient.post("/ota/start")
                                root.otaFeedback = "Sent Wi-Fi & OTA trigger to keychain!"
                            } else {
                                root.otaFeedback = "Saved Wi-Fi locally — connect keychain to start OTA."
                            }
                        }

                    }
                }

                Label {
                    visible: root.otaFeedback.length > 0
                    text: root.otaFeedback
                    font.pixelSize: 11; font.bold: true
                    color: wifiSsidField.text.trim().length === 0 ? Theme.warning : Theme.success
                }
            }
        }

    }

    Popup {
        id: qrScanPopup
        anchors.centerIn: Overlay.overlay
        width: Math.min(340, root.width - 32)
        modal: true
        focus: true
        padding: 16

        Timer {
            id: scanStartDelay
            interval: 400
            onTriggered: {
                QrScanner.active = true
                scanTimeoutTimer.start()
            }
        }

        Timer {
            id: scanTimeoutTimer
            interval: 15000 // Scan continuously for 15 seconds before timing out
            onTriggered: {
                QrScanner.active = false
                qrCamera.stop()
                qrScanPopup.close()
                root.otaFeedback = "No QR code found — tap 📷 QR to try again."
            }
        }



        onOpened: {
            QrScanner.videoSink = camOutput.videoSink
            QrScanner.active = false
            qrCamera.start()
            scanStartDelay.start()
        }
        onClosed: {
            scanStartDelay.stop()
            scanTimeoutTimer.stop()
            QrScanner.active = false
            qrCamera.stop()
        }

        Connections {
            target: QrScanner
            function onQrDecoded(payload) {
                scanTimeoutTimer.stop()
                if (root.parseWifiQrPayload(payload)) {
                    qrScanPopup.close()
                }
            }
        }


        CaptureSession {
            id: captureSession
            camera: Camera {
                id: qrCamera
                cameraDevice: MediaDevices.defaultVideoInput
                focusMode: Camera.FocusModeAutoNear
            }
            videoOutput: camOutput
        }

        background: Rectangle {
            radius: 14
            color: Theme.surface
            border.color: Theme.border
            border.width: 1
        }

        ColumnLayout {
            width: parent.width
            spacing: 12

            RowLayout {
                Layout.fillWidth: true
                Label {
                    text: "Scan Android Wi-Fi Share QR"
                    font.pixelSize: 14; font.bold: true
                    color: Theme.textPrimary
                    Layout.fillWidth: true
                }
                Label {
                    text: "✕"
                    font.pixelSize: 15; font.bold: true
                    color: Theme.textSecondary
                    MouseArea {
                        anchors.fill: parent
                        onClicked: qrScanPopup.close()
                    }
                }
            }

            Rectangle {
                Layout.fillWidth: true
                height: 220
                radius: 10
                color: Theme.oledBg
                border.color: Theme.accent
                border.width: 1.5
                clip: true

                VideoOutput {
                    id: camOutput
                    anchors.fill: parent
                    fillMode: VideoOutput.PreserveAspectCrop
                }

                // Target Reticle Overlay
                Rectangle {
                    anchors.centerIn: parent
                    width: 130; height: 130; radius: 10
                    color: "transparent"
                    border.color: Theme.accent
                    border.width: 2
                }
            }

            Label {
                Layout.alignment: Qt.AlignHCenter
                text: "Point camera at the other phone's Wi-Fi QR"
                font.pixelSize: 11
                color: Theme.textSecondary
            }
        }
    }


}
