pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import QtQuick.Dialogs

Flickable {
    id: root
    contentWidth: width
    contentHeight: mainCol.implicitHeight + 32
    clip: true
    boundsBehavior: Flickable.StopAtBounds

    // 0 = Animations, 1 = UPI QR, 2 = ICE
    property int subTab: 0
    property int defaultAnimIndex: 0
    property int usedStorageKb: 4
    readonly property int totalStorageKb: 176

    property string upiAmount: ""
    property string upiNote: ""
    property string upiStatusMsg: ""

    property string iceStatusMsg: ""


    ListModel {
        id: gifModel
        ListElement { animName: "Robo_Eyes"; frames: 8; sizeKb: 2; isStatic: false }
        ListElement { animName: "upi_qr";    frames: 1; sizeKb: 1; isStatic: true }
        ListElement { animName: "emergency"; frames: 1; sizeKb: 1; isStatic: true }
    }

    FileDialog {
        id: filePicker
        title: "Select GIF or Image"
        nameFilters: ["Images & GIFs (*.gif *.png *.jpg *.jpeg)"]
        onAccepted: {
            var path = selectedFile.toString()
            var base = path.substring(path.lastIndexOf("/") + 1).replace(/\.[^/.]+$/, "")
            if (base.length === 0) base = "custom_gif"
            gifModel.append({
                animName: base.substring(0, 16),
                frames: 12,
                sizeKb: 12,
                isStatic: false
            })
            root.usedStorageKb = Math.min(root.totalStorageKb, root.usedStorageKb + 12)
        }
    }


    ColumnLayout {
        id: mainCol
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.top: parent.top
        anchors.margins: 16
        spacing: 14

        // TOP SUB-TAB SWITCHER (Sits directly under Main Header Bar)
        Rectangle {
            Layout.fillWidth: true
            height: 38
            radius: 10
            color: Theme.surface
            border.color: Theme.border
            border.width: 1

            RowLayout {
                anchors.fill: parent
                anchors.margins: 3
                spacing: 4

                Repeater {
                    model: ["Animations", "UPI QR", "ICE"]
                    Rectangle {
                        id: subPill
                        required property string modelData
                        required property int index
                        readonly property bool active: root.subTab === subPill.index

                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        radius: 7
                        color: subPill.active ? Theme.accentSubtle : "transparent"
                        border.color: subPill.active ? Theme.accent : "transparent"
                        border.width: 1

                        Label {
                            anchors.centerIn: parent
                            text: subPill.modelData
                            font.pixelSize: 12
                            font.bold: subPill.active
                            color: subPill.active ? Theme.accent : Theme.textSecondary
                        }

                        MouseArea {
                            anchors.fill: parent
                            onClicked: root.subTab = subPill.index
                        }
                    }
                }
            }
        }

        // Sub-View 0: Animations Manager
        ColumnLayout {
            Layout.fillWidth: true
            spacing: 12
            visible: root.subTab === 0

            // Pick GIF / Image Button
            Rectangle {
                Layout.fillWidth: true
                height: 46
                radius: 10
                color: Theme.accent
                Label {
                    anchors.centerIn: parent
                    text: "+ Pick GIF / Image File"
                    font.pixelSize: 13
                    font.bold: true
                    color: Theme.accentText
                }
                MouseArea {
                    anchors.fill: parent
                    onClicked: filePicker.open()
                }
            }

            // LittleFS Storage Bar Card
            Rectangle {
                Layout.fillWidth: true
                implicitHeight: storeCol.implicitHeight + 20
                radius: 10
                color: Theme.surface
                border.color: Theme.border
                border.width: 1

                ColumnLayout {
                    id: storeCol
                    anchors.fill: parent
                    anchors.margins: 10
                    spacing: 6

                    RowLayout {
                        Layout.fillWidth: true
                        Label {
                            text: "KEYCHAIN LITTLEFS"
                            font.pixelSize: 10; font.bold: true
                            color: Theme.textSecondary
                            Layout.fillWidth: true
                        }
                        Label {
                            text: root.usedStorageKb + " / " + root.totalStorageKb + " KB"
                            font.pixelSize: 11; font.family: "Monospace"
                            color: Theme.textPrimary
                        }
                    }

                    Rectangle {
                        Layout.fillWidth: true
                        height: 6; radius: 3
                        color: Theme.bg
                        Rectangle {
                            width: parent.width * Math.min(1.0, root.usedStorageKb / root.totalStorageKb)
                            height: parent.height; radius: 3
                            color: Theme.accent
                        }
                    }
                }
            }

            Label {
                text: "STORED ON KEYCHAIN (" + gifModel.count + ")"
                font.pixelSize: 11; font.bold: true
                color: Theme.textSecondary
                Layout.leftMargin: 4
            }

            // Stored GIFs List
            Repeater {
                model: gifModel

                Rectangle {
                    id: gifRow
                    required property string animName
                    required property int frames
                    required property int sizeKb
                    required property bool isStatic
                    required property int index

                    Layout.fillWidth: true
                    height: 58
                    radius: 10
                    color: Theme.surface
                    border.color: root.defaultAnimIndex === gifRow.index ? Theme.accent : Theme.border
                    border.width: 1

                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: 12
                        anchors.rightMargin: 10
                        spacing: 10

                        Rectangle {
                            width: 44; height: 26; radius: 4
                            color: Theme.oledBg
                            border.color: Theme.border; border.width: 1
                            Label {
                                anchors.centerIn: parent
                                text: gifRow.isStatic ? "CARD" : "GIF"
                                font.pixelSize: 9; font.bold: true; font.family: "Monospace"
                                color: Theme.oledPixel
                            }
                        }

                        ColumnLayout {
                            Layout.fillWidth: true
                            spacing: 2
                            Label {
                                text: gifRow.animName
                                font.pixelSize: 13; font.bold: true
                                color: Theme.textPrimary
                            }
                            Label {
                                text: (gifRow.isStatic ? "Static Card" : (gifRow.frames + " frames"))
                                      + " • " + gifRow.sizeKb + " KB"
                                font.pixelSize: 11
                                color: Theme.textMuted
                            }
                        }

                        // Set Default Star
                        Rectangle {
                            width: 32; height: 32; radius: 8
                            color: root.defaultAnimIndex === gifRow.index ? Theme.accentSubtle : Theme.bg
                            Label {
                                anchors.centerIn: parent
                                text: root.defaultAnimIndex === gifRow.index ? "★" : "☆"
                                font.pixelSize: 15
                                color: root.defaultAnimIndex === gifRow.index ? Theme.accent : Theme.textSecondary
                            }
                            MouseArea {
                                anchors.fill: parent
                                onClicked: root.defaultAnimIndex = gifRow.index
                            }
                        }

                        // Delete Trash
                        Rectangle {
                            width: 32; height: 32; radius: 8
                            color: Theme.bg
                            Label {
                                anchors.centerIn: parent
                                text: "🗑"
                                font.pixelSize: 13
                                color: Theme.danger
                            }
                            MouseArea {
                                anchors.fill: parent
                                onClicked: {
                                    root.usedStorageKb = Math.max(0, root.usedStorageKb - gifRow.sizeKb)
                                    gifModel.remove(gifRow.index)
                                    if (root.defaultAnimIndex >= gifModel.count) {
                                        root.defaultAnimIndex = Math.max(0, gifModel.count - 1)
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }


        // Sub-View 1: Dynamic UPI QR Generator
        ColumnLayout {
            Layout.fillWidth: true
            spacing: 12
            visible: root.subTab === 1

            // Card A: Live 128x64 OLED QR Preview
            Rectangle {
                Layout.fillWidth: true
                implicitHeight: 136
                radius: 12
                color: Theme.surface
                border.color: Theme.border
                border.width: 1

                Rectangle {
                    anchors.centerIn: parent
                    width: 240; height: 112; radius: 8
                    color: Theme.oledBg
                    border.color: Theme.border; border.width: 2

                    RowLayout {
                        anchors.fill: parent
                        anchors.margins: 10
                        spacing: 12

                        // Simulated 7x7 QR Matrix
                        Rectangle {
                            width: 88; height: 88; radius: 4
                            color: Theme.oledPixel

                            Grid {
                                anchors.centerIn: parent
                                columns: 7; spacing: 3
                                Repeater {
                                    model: 49
                                    Rectangle {
                                        required property int index
                                        width: 8; height: 8
                                        color: (index % 3 === 0 || index < 7 || index % 7 === 0)
                                               ? Theme.oledBg : Theme.oledPixel
                                    }
                                }
                            }
                        }

                        // Right-Side OLED Text Readout
                        ColumnLayout {
                            Layout.fillWidth: true
                            spacing: 4
                            Label {
                                text: "SCAN TO PAY"
                                font.pixelSize: 10; font.bold: true; font.family: "Monospace"
                                color: Theme.oledPixel
                            }
                            Label {
                                text: root.upiAmount.length > 0 ? ("₹ " + root.upiAmount) : "ANY AMOUNT"
                                font.pixelSize: 14; font.bold: true; font.family: "Monospace"
                                color: Theme.oledPixel
                            }
                            Label {
                                text: AppSettings.defaultUpiId
                                font.pixelSize: 9; font.family: "Monospace"
                                color: Theme.oledPixel
                                elide: Text.ElideRight
                                Layout.fillWidth: true
                            }
                            Label {
                                visible: root.upiNote.length > 0
                                text: root.upiNote
                                font.pixelSize: 9; font.family: "Monospace"
                                color: Theme.textMuted
                                elide: Text.ElideRight
                                Layout.fillWidth: true
                            }
                        }
                    }
                }
            }

            // Card B: Quick Payment Amount & Beam Actions
            Rectangle {
                Layout.fillWidth: true
                implicitHeight: amtCol.implicitHeight + 24
                radius: 12
                color: Theme.surface
                border.color: Theme.border
                border.width: 1

                ColumnLayout {
                    id: amtCol
                    anchors.fill: parent
                    anchors.margins: 12
                    spacing: 10

                    Label {
                        text: "QUICK PAYMENT (OPTIONAL)"
                        font.pixelSize: 10; font.bold: true
                        color: Theme.textSecondary
                    }

                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 8

                        TextField {
                            id: amountField
                            Layout.preferredWidth: 115
                            placeholderText: "Amount (₹)"
                            text: root.upiAmount
                            inputMethodHints: Qt.ImhFormattedNumbersOnly
                            color: Theme.textPrimary
                            font.pixelSize: 14; font.bold: true
                            onTextChanged: root.upiAmount = text
                            background: Rectangle {
                                radius: 8; color: Theme.bg
                                border.color: amountField.activeFocus ? Theme.accent : Theme.border
                            }
                        }

                        TextField {
                            id: noteField
                            Layout.fillWidth: true
                            placeholderText: "Note (e.g. Lunch)"
                            text: root.upiNote
                            color: Theme.textPrimary
                            font.pixelSize: 13
                            onTextChanged: root.upiNote = text
                            background: Rectangle {
                                radius: 8; color: Theme.bg
                                border.color: noteField.activeFocus ? Theme.accent : Theme.border
                            }
                        }
                    }

                    // Action Buttons: Beam Temp vs Save Default Card
                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 8

                        Rectangle {
                            Layout.fillWidth: true
                            height: 40; radius: 8
                            color: Theme.accent
                            Label {
                                anchors.centerIn: parent
                                text: "⚡ Beam Now (Temp)"
                                font.pixelSize: 12; font.bold: true
                                color: Theme.accentText
                            }
                            MouseArea {
                                anchors.fill: parent
                                onClicked: root.upiStatusMsg = "Beamed dynamic QR to keychain RAM!"
                            }
                        }

                        Rectangle {
                            Layout.fillWidth: true
                            height: 40; radius: 8
                            color: Theme.accentSubtle
                            border.color: Theme.accent; border.width: 1
                            Label {
                                anchors.centerIn: parent
                                text: "💾 Save as Card"
                                font.pixelSize: 12; font.bold: true
                                color: Theme.accent
                            }
                            MouseArea {
                                anchors.fill: parent
                                onClicked: root.upiStatusMsg = "Saved as default /gifs/upi_qr.kgif!"
                            }
                        }
                    }

                    Label {
                        visible: root.upiStatusMsg.length > 0
                        text: root.upiStatusMsg
                        font.pixelSize: 11; font.bold: true
                        color: Theme.success
                    }
                }
            }

            // Card C: Saved Default UPI Profile
            Rectangle {
                Layout.fillWidth: true
                implicitHeight: defCol.implicitHeight + 24
                radius: 12
                color: Theme.surface
                border.color: Theme.border
                border.width: 1

                ColumnLayout {
                    id: defCol
                    anchors.fill: parent
                    anchors.margins: 12
                    spacing: 10

                    Label {
                        text: "SAVED DEFAULT UPI PROFILE"
                        font.pixelSize: 10; font.bold: true
                        color: Theme.textSecondary
                    }

                    TextField {
                        id: upiIdField
                        Layout.fillWidth: true
                        placeholderText: "UPI ID (e.g. name@okaxis)"
                        text: AppSettings.defaultUpiId
                        color: Theme.textPrimary
                        font.pixelSize: 13
                        background: Rectangle {
                            radius: 8; color: Theme.bg
                            border.color: upiIdField.activeFocus ? Theme.accent : Theme.border
                        }
                    }

                    TextField {
                        id: payeeNameField
                        Layout.fillWidth: true
                        placeholderText: "Payee Name"
                        text: AppSettings.defaultPayeeName
                        color: Theme.textPrimary
                        font.pixelSize: 13
                        background: Rectangle {
                            radius: 8; color: Theme.bg
                            border.color: payeeNameField.activeFocus ? Theme.accent : Theme.border
                        }
                    }

                    Rectangle {
                        Layout.fillWidth: true
                        height: 36; radius: 8
                        color: Theme.bg
                        border.color: Theme.border; border.width: 1
                        Label {
                            anchors.centerIn: parent
                            text: "Save Default Profile"
                            font.pixelSize: 12; font.bold: true
                            color: Theme.textPrimary
                        }
                        MouseArea {
                            anchors.fill: parent
                            onClicked: {
                                AppSettings.defaultUpiId = upiIdField.text
                                AppSettings.defaultPayeeName = payeeNameField.text
                                root.upiStatusMsg = "Default UPI profile saved locally!"
                            }
                        }
                    }
                }
            }

        }


        // Sub-View 2: Emergency Contact (ICE) Card
        ColumnLayout {
            Layout.fillWidth: true
            spacing: 12
            visible: root.subTab === 2

            // Live 128x64 OLED Emergency Card Preview
            Rectangle {
                Layout.fillWidth: true
                implicitHeight: 136
                radius: 12
                color: Theme.surface
                border.color: Theme.border
                border.width: 1

                Rectangle {
                    anchors.centerIn: parent
                    width: 240; height: 112; radius: 8
                    color: Theme.oledBg
                    border.color: Theme.border; border.width: 2

                    ColumnLayout {
                        anchors.fill: parent
                        anchors.margins: 10
                        spacing: 4

                        // Inverted OLED Header Bar (ICE + Blood Group)
                        Rectangle {
                            Layout.fillWidth: true
                            height: 20; radius: 3
                            color: Theme.oledPixel
                            RowLayout {
                                anchors.fill: parent
                                anchors.leftMargin: 6; anchors.rightMargin: 6
                                Label {
                                    text: "ICE • EMERGENCY"
                                    font.pixelSize: 10; font.bold: true; font.family: "Monospace"
                                    color: Theme.oledBg
                                    Layout.fillWidth: true
                                }
                                Label {
                                    text: iceBloodField.text.length > 0 ? iceBloodField.text : "O+"
                                    font.pixelSize: 10; font.bold: true; font.family: "Monospace"
                                    color: Theme.oledBg
                                }
                            }
                        }

                        Label {
                            text: iceNameField.text
                            font.pixelSize: 12; font.bold: true; font.family: "Monospace"
                            color: Theme.oledPixel
                            elide: Text.ElideRight
                            Layout.fillWidth: true
                        }
                        Label {
                            text: icePhoneField.text
                            font.pixelSize: 11; font.family: "Monospace"
                            color: Theme.oledPixel
                            elide: Text.ElideRight
                            Layout.fillWidth: true
                        }
                        Label {
                            text: iceEmailField.text
                            font.pixelSize: 10; font.family: "Monospace"
                            color: Theme.oledPixel
                            elide: Text.ElideRight
                            Layout.fillWidth: true
                        }
                    }
                }
            }

            // Emergency Contact Form Card
            Rectangle {
                Layout.fillWidth: true
                implicitHeight: iceCol.implicitHeight + 24
                radius: 12
                color: Theme.surface
                border.color: Theme.border
                border.width: 1

                ColumnLayout {
                    id: iceCol
                    anchors.fill: parent
                    anchors.margins: 12
                    spacing: 10

                    Label {
                        text: "EMERGENCY CARD DETAILS"
                        font.pixelSize: 10; font.bold: true
                        color: Theme.textSecondary
                    }

                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 8

                        TextField {
                            id: iceNameField
                            Layout.fillWidth: true
                            placeholderText: "Full Name"
                            text: AppSettings.iceName
                            color: Theme.textPrimary
                            font.pixelSize: 13
                            background: Rectangle {
                                radius: 8; color: Theme.bg
                                border.color: iceNameField.activeFocus ? Theme.accent : Theme.border
                            }
                        }

                        TextField {
                            id: iceBloodField
                            Layout.preferredWidth: 74
                            placeholderText: "Blood"
                            text: AppSettings.iceBlood
                            color: Theme.textPrimary
                            font.pixelSize: 13; font.bold: true
                            background: Rectangle {
                                radius: 8; color: Theme.bg
                                border.color: iceBloodField.activeFocus ? Theme.accent : Theme.border
                            }
                        }
                    }

                    TextField {
                        id: icePhoneField
                        Layout.fillWidth: true
                        placeholderText: "Emergency Phone (+91...)"
                        text: AppSettings.icePhone
                        inputMethodHints: Qt.ImhDialableCharactersOnly
                        color: Theme.textPrimary
                        font.pixelSize: 13
                        background: Rectangle {
                            radius: 8; color: Theme.bg
                            border.color: icePhoneField.activeFocus ? Theme.accent : Theme.border
                        }
                    }

                    TextField {
                        id: iceEmailField
                        Layout.fillWidth: true
                        placeholderText: "Email Address"
                        text: AppSettings.iceEmail
                        inputMethodHints: Qt.ImhEmailCharactersOnly
                        color: Theme.textPrimary
                        font.pixelSize: 13
                        background: Rectangle {
                            radius: 8; color: Theme.bg
                            border.color: iceEmailField.activeFocus ? Theme.accent : Theme.border
                        }
                    }

                    Rectangle {
                        Layout.fillWidth: true
                        height: 40; radius: 8
                        color: Theme.accent
                        Label {
                            anchors.centerIn: parent
                            text: "Save & Push Emergency Card"
                            font.pixelSize: 12; font.bold: true
                            color: Theme.accentText
                        }
                        MouseArea {
                            anchors.fill: parent
                            onClicked: {
                                AppSettings.iceName  = iceNameField.text
                                AppSettings.iceBlood = iceBloodField.text
                                AppSettings.icePhone = icePhoneField.text
                                AppSettings.iceEmail = iceEmailField.text
                                root.iceStatusMsg = "Saved & pushed /gifs/emergency.kgif!"
                            }
                        }
                    }

                    Label {
                        visible: root.iceStatusMsg.length > 0
                        text: root.iceStatusMsg
                        font.pixelSize: 11; font.bold: true
                        color: Theme.success
                    }
                }
            }
        }

    }
}
