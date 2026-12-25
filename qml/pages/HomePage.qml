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

    // State Properties (Later bound to C++ BleClient)
    property bool isConnected: BleClient.isConnected
    property int batteryPercent: BleClient.batteryPercent
    property int rssiDbm: BleClient.smoothedRssi
    property int freeStorageKb: BleClient.freeStorageKb
    property string activeAnimName: "ID #" + BleClient.defaultGifId

    property int brightnessLevel: BleClient.brightnessLevel
    property int volumeLevel: BleClient.volumeLevel
    property int timeoutSec: BleClient.timeoutSec
    property bool autoCycle: BleClient.autoCycle
    property bool isBuzzing: false

    ColumnLayout {
        id: mainCol
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.top: parent.top
        anchors.margins: 16
        spacing: 14

        // CARD 1: HERO KEYCHAIN PREVIEW & TELEMETRY
        Rectangle {
            Layout.fillWidth: true
            implicitHeight: heroCol.implicitHeight + 28
            radius: 12
            color: Theme.surface
            border.color: Theme.border
            border.width: 1

            ColumnLayout {
                id: heroCol
                anchors.fill: parent
                anchors.margins: 14
                spacing: 12

                // Top Status Row
                RowLayout {
                    Layout.fillWidth: true

                    Rectangle {
                        implicitWidth: statusRow.implicitWidth + 16
                        implicitHeight: 24
                        radius: 12
                        color: root.isConnected ? Theme.connectedBg : Theme.disconnectedBg

                        RowLayout {
                            id: statusRow
                            anchors.centerIn: parent
                            spacing: 6
                            Rectangle {
                                width: 7; height: 7; radius: 4
                                color: root.isConnected ? Theme.success : Theme.textMuted
                            }
                            Label {
                                text: BleClient.statusText
                                font.pixelSize: 11; font.bold: true
                                color: root.isConnected ? Theme.success : Theme.textMuted
                            }
                        }
                    }

                    Item { Layout.fillWidth: true }

                    Label {
                        text: "Active: " + root.activeAnimName
                        font.pixelSize: 11
                        color: Theme.textSecondary
                    }
                }

                // 128x64 OLED Bezel Preview
                // have to figure out how to retrieve active animation
                Rectangle {
                    Layout.alignment: Qt.AlignHCenter
                    width: 240; height: 120; radius: 8
                    color: Theme.oledBg
                    border.color: Theme.border; border.width: 2

                    Row {
                        anchors.centerIn: parent
                        spacing: 26
                        Repeater {
                            model: 2
                            Rectangle {
                                width: 38; height: 46; radius: 6
                                color: Theme.oledPixel
                                Rectangle {
                                    width: 14; height: 18; radius: 3
                                    color: Theme.oledBg
                                    anchors.centerIn: parent
                                }
                            }
                        }
                    }
                }

                // 3-Column Telemetry Strip (Battery | Signal | Free FS)
                RowLayout {
                    Layout.fillWidth: true
                    spacing: 8

                    Repeater {
                        model: 3

                        Rectangle {
                            required property int index
                            Layout.fillWidth: true
                            height: 44; radius: 8
                            color: Theme.bg
                            border.color: Theme.border; border.width: 1

                            ColumnLayout {
                                anchors.centerIn: parent
                                spacing: 1
                                Label {
                                    Layout.alignment: Qt.AlignHCenter
                                    text: index === 0 ? "BATTERY" : (index === 1 ? "SIGNAL" : "FREE FS")
                                    font.pixelSize: 9; color: Theme.textMuted
                                }
                                Label {
                                    Layout.alignment: Qt.AlignHCenter
                                    text: {
                                        if (!BleClient.isConnected) return "--"
                                        if (index === 0) return root.batteryPercent + "%"
                                        if (index === 1) return BleClient.signalPercent + "%"
                                        return root.freeStorageKb + " KB"
                                    }
                                    font.pixelSize: 13; font.bold: true; font.family: "Monospace"
                                    color: Theme.textPrimary
                                }
                            }
                        }
                    }
                }


                // Quick Action Buttons (Connect/Disconnect & Buzz Keychain)
                RowLayout {
                    Layout.fillWidth: true
                    spacing: 10

                    // Connect / Disconnect Button
                    Rectangle {
                        Layout.fillWidth: true
                        height: 40
                        radius: 8
                        color: root.isConnected ? Theme.bg : Theme.accent
                        border.color: root.isConnected ? Theme.border : Theme.accent
                        border.width: 1

                        Label {
                            anchors.centerIn: parent
                            text: root.isConnected ? "Disconnect" : "Connect Keychain"
                            font.pixelSize: 13
                            font.bold: true
                            color: root.isConnected ? Theme.textPrimary : Theme.accentText
                        }

                        MouseArea {
                            anchors.fill: parent
                            enabled: !BleClient.isScanning
                            onClicked: BleClient.isConnected ? BleClient.disconnectDevice() : BleClient.startScan()
                        }
                    }

                    // Buzz Keychain Alarm Button
                    Rectangle {
                        Layout.fillWidth: true
                        height: 40
                        radius: 8
                        opacity: root.isConnected ? 1.0 : 0.45
                        color: root.isBuzzing ? Theme.warning : Theme.accentSubtle
                        border.color: root.isBuzzing ? Theme.warning : Theme.border
                        border.width: 1

                        Label {
                            anchors.centerIn: parent
                            text: root.isBuzzing ? "Stop Buzzing" : "🔔 Buzz ESP"
                            font.pixelSize: 13
                            font.bold: true
                            color: root.isBuzzing ? "#0D0F12" : Theme.accent
                        }

                        MouseArea {
                            anchors.fill: parent
                            enabled: root.isConnected
                            onClicked: {
                                console.log("[QML] Connect tapped | status:", BleClient.statusText)
                                root.isBuzzing = !root.isBuzzing
                                BleClient.post(root.isBuzzing ? "/alarm/esp:1" : "/alarm/esp:0")
                            }
                        }
                    }
                }
            }
        }

        // CARD 2: HARDWARE CONTROLS
        Label {
            text: "HARDWARE CONTROLS"
            font.pixelSize: 11
            font.bold: true
            color: Theme.textSecondary
            Layout.leftMargin: 4
        }

        Rectangle {
            Layout.fillWidth: true
            implicitHeight: ctrlCol.implicitHeight + 28
            radius: 12
            color: Theme.surface
            border.color: Theme.border
            border.width: 1

            ColumnLayout {
                id: ctrlCol
                anchors.fill: parent
                anchors.margins: 14
                spacing: 14

                // 1. OLED Brightness Segmented Selector
                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 6
                    Label {
                        text: "OLED Brightness"
                        font.pixelSize: 13
                        font.bold: true
                        color: Theme.textPrimary
                    }

                    Rectangle {
                        Layout.fillWidth: true
                        height: 36
                        radius: 8
                        color: Theme.bg
                        border.color: Theme.border
                        border.width: 1

                        RowLayout {
                            anchors.fill: parent
                            anchors.margins: 3
                            spacing: 4

                            Repeater {
                                model: ["Low", "Med", "High"]
                                Rectangle {
                                    id: bPill
                                    required property string modelData
                                    required property int index
                                    readonly property bool active: root.brightnessLevel === bPill.index

                                    Layout.fillWidth: true
                                    Layout.fillHeight: true
                                    radius: 6
                                    color: bPill.active ? Theme.accentSubtle : "transparent"
                                    border.color: bPill.active ? Theme.accent : "transparent"
                                    border.width: 1

                                    Label {
                                        anchors.centerIn: parent
                                        text: bPill.modelData
                                        font.pixelSize: 12
                                        font.bold: bPill.active
                                        color: bPill.active ? Theme.accent : Theme.textSecondary
                                    }

                                    MouseArea {
                                        anchors.fill: parent
                                        enabled: BleClient.isConnected
                                        onClicked: BleClient.put("/settings/bright:" + bPill.index)
                                    }
                                }
                            }
                        }
                    }
                }

                // 2. Buzzer Volume Segmented Selector
                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 6
                    Label {
                        text: "Buzzer Volume"
                        font.pixelSize: 13
                        font.bold: true
                        color: Theme.textPrimary
                    }

                    Rectangle {
                        Layout.fillWidth: true
                        height: 36
                        radius: 8
                        color: Theme.bg
                        border.color: Theme.border
                        border.width: 1

                        RowLayout {
                            anchors.fill: parent
                            anchors.margins: 3
                            spacing: 4

                            Repeater {
                                model: ["Mute", "Low", "Med", "High"]
                                Rectangle {
                                    id: vPill
                                    required property string modelData
                                    required property int index
                                    readonly property bool active: root.volumeLevel === vPill.index

                                    Layout.fillWidth: true
                                    Layout.fillHeight: true
                                    radius: 6
                                    color: vPill.active ? Theme.accentSubtle : "transparent"
                                    border.color: vPill.active ? Theme.accent : "transparent"
                                    border.width: 1

                                    Label {
                                        anchors.centerIn: parent
                                        text: vPill.modelData
                                        font.pixelSize: 12
                                        font.bold: vPill.active
                                        color: vPill.active ? Theme.accent : Theme.textSecondary
                                    }

                                    MouseArea {
                                        anchors.fill: parent
                                        enabled: BleClient.isConnected
                                        onClicked: BleClient.put("/settings/vol:" + vPill.index)
                                    }
                                }
                            }
                        }
                    }
                }

                // 3. Screen Sleep Timeout Chips
                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 6
                    Label {
                        text: "Screen Sleep Timeout"
                        font.pixelSize: 13
                        font.bold: true
                        color: Theme.textPrimary
                    }

                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 6

                        Repeater {
                            model: [5, 10, 15, 30, 60]
                            Rectangle {
                                id: tChip
                                required property int modelData
                                readonly property bool active: root.timeoutSec === tChip.modelData

                                Layout.fillWidth: true
                                height: 32
                                radius: 16
                                color: tChip.active ? Theme.accentSubtle : Theme.bg
                                border.color: tChip.active ? Theme.accent : Theme.border
                                border.width: 1

                                Label {
                                    anchors.centerIn: parent
                                    text: tChip.modelData + "s"
                                    font.pixelSize: 12
                                    font.bold: tChip.active
                                    color: tChip.active ? Theme.accent : Theme.textSecondary
                                }

                                MouseArea {
                                    anchors.fill: parent
                                    enabled: BleClient.isConnected
                                    onClicked: BleClient.put("/settings/time:" + tChip.modelData)
                                }
                            }
                        }
                    }
                }

                // Divider
                Rectangle {
                    Layout.fillWidth: true
                    height: 1
                    color: Theme.border
                }

                // 4. Auto-Cycle GIFs Toggle Row
                RowLayout {
                    Layout.fillWidth: true

                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: 2
                        Label {
                            text: "Auto-Cycle GIFs"
                            font.pixelSize: 13
                            font.bold: true
                            color: Theme.textPrimary
                        }
                        Label {
                            text: "Switch animations every 5s (skips static cards)"
                            font.pixelSize: 11
                            color: Theme.textMuted
                        }
                    }

                    Switch {
                        checked: root.autoCycle
                        enabled: BleClient.isConnected
                        onToggled: BleClient.put("/settings/cycle:" + (checked ? "1" : "0"))
                    }
                }
            }
        }

    }
}
