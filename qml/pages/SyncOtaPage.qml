pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Controls
import QtQuick.Layouts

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
    property string currentFwVersion: "v1.0.0"
    property string otaFeedback: ""

    function parseWifiQrPayload(payload) {
        if (!payload || !payload.startsWith("WIFI:")) {
            root.otaFeedback = "Invalid Wi-Fi QR code format."
            return false
        }
        // Extract S:<ssid> and P:<password> (ignoring escaped \; or \:)
        var ssidMatch = payload.match(/(?:^|;)S:((?:\\.|[^;])*)/)
        var passMatch = payload.match(/(?:^|;)P:((?:\\.|[^;])*)/)

        if (ssidMatch && ssidMatch[1].length > 0) {
            var cleanSsid = ssidMatch[1].replace(/\\([\\;,:])/g, "$1")
            var cleanPass = passMatch ? passMatch[1].replace(/\\([\\;,:])/g, "$1") : ""

            wifiSsidField.text = cleanSsid
            wifiPassField.text = cleanPass
            AppSettings.savedWifiSsid = cleanSsid
            AppSettings.savedWifiPass = cleanPass
            root.otaFeedback = "Scanned & saved Wi-Fi: " + cleanSsid
            return true
        }
        root.otaFeedback = "Could not find SSID in QR code."
        return false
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
                            onClicked: {
                                root.currentTimeStr = Qt.formatTime(new Date(), "hh:mm AP")
                                root.syncFeedback = "Synced time & " + root.currentTempC + "°C to keychain!"
                            }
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
                            if (wifiSsidField.text.trim().length === 0) {
                                root.otaFeedback = "Enter a 2.4 GHz Wi-Fi SSID first."
                            } else {
                                AppSettings.savedWifiSsid = wifiSsidField.text.trim()
                                AppSettings.savedWifiPass = wifiPassField.text
                                root.otaFeedback = "Saved Wi-Fi & queued OTA:START command!"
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

    // Wi-Fi QR Scanner Modal Sheet
    Popup {
        id: qrScanPopup
        anchors.centerIn: Overlay.overlay
        width: Math.min(340, root.width - 32)
        modal: true
        focus: true
        padding: 16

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

            // Camera Viewfinder Frame (Hooked to QtMultimedia + ZXing in C++ phase)
            Rectangle {
                Layout.fillWidth: true
                height: 190
                radius: 10
                color: Theme.oledBg
                border.color: Theme.accent
                border.width: 1.5

                // Corner reticle guides
                Rectangle {
                    anchors.centerIn: parent
                    width: 120; height: 120; radius: 8
                    color: "transparent"
                    border.color: Theme.accent
                    border.width: 2
                }

                Label {
                    anchors.bottom: parent.bottom
                    anchors.horizontalCenter: parent.horizontalCenter
                    anchors.bottomMargin: 10
                    text: "Point at phone's Wi-Fi Share QR"
                    font.pixelSize: 11
                    color: Theme.textSecondary
                }
            }

            // Desktop / UI Test Button (Simulates scanning a Wi-Fi QR payload)
            Rectangle {
                Layout.fillWidth: true
                height: 38; radius: 8
                color: Theme.accentSubtle
                border.color: Theme.accent; border.width: 1
                Label {
                    anchors.centerIn: parent
                    text: "Simulate Scan (Test Sample QR)"
                    font.pixelSize: 12; font.bold: true
                    color: Theme.accent
                }
                MouseArea {
                    anchors.fill: parent
                    onClicked: {
                        if (root.parseWifiQrPayload("WIFI:T:WPA;S:Tulu_Home_2.4G;P:secret1234;;")) {
                            qrScanPopup.close()
                        }
                    }
                }
            }
        }
    }

}
