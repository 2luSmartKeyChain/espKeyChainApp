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
    property string animStatusMsg: ""
    property int usedStorageKb: Math.max(0, totalStorageKb - BleClient.freeStorageKb)
    readonly property int totalStorageKb: 176

    property string upiAmount: ""
    property string upiNote: ""
    property string upiStatusMsg: ""

    property string iceStatusMsg: ""

    property url pendingFileUrl: ""
    property string pendingFileName: ""

    function getLabelForId(idStr) {
        try {
            var map = JSON.parse(AppSettings.gifNamesJson)
            if (map[idStr]) return map[idStr]
        } catch (e) {}
        return idStr === "1" ? "Default UPI QR" : ("Animation #" + idStr)
    }

    function setLabelForId(idStr, label) {
        var map = {}
        try { map = JSON.parse(AppSettings.gifNamesJson) } catch (e) {}
        map[idStr] = label
        AppSettings.gifNamesJson = JSON.stringify(map)
    }

    function nextAvailableId() {
        var maxId = 9
        for (var i = 0; i < BleClient.gifIds.length; i++) {
            var val = parseInt(BleClient.gifIds[i])
            if (!isNaN(val) && val > maxId) maxId = val
        }
        return maxId + 1
    }

    function saveLocalOrderAndDefault(idsArray, defId) {
        if (!StorageManager.hasValidFolder) return
        StorageManager.writeTextFile("order.txt", idsArray.join("\n") + (idsArray.length > 0 ? "\n" : ""))
        if (defId !== undefined && defId !== null) {
            StorageManager.writeTextFile("default.txt", defId.toString())
        }
    }

    function upsertLocalManifest(idNum, userName, origFileUrl, byteSize) {
        if (!StorageManager.hasValidFolder) return
        var items = []
        try {
            var raw = StorageManager.readTextFile("manifest.json")
            if (raw.length > 0) items = JSON.parse(raw)
        } catch (e) {}

        var origPath = origFileUrl.toString()
        var entry = {
            "id": idNum,
            "userName": userName,
            "storedName": idNum + ".kgif",
            "originalPath": origPath,
            "sizeBytes": byteSize
        }

        var replaced = false
        for (var i = 0; i < items.length; i++) {
            if (items[i].id === idNum) {
                items[i] = entry
                replaced = true
                break
            }
        }
        if (!replaced) items.push(entry)
        StorageManager.writeTextFile("manifest.json", JSON.stringify(items, null, 2))
    }

    function removeFromLocalStorage(idNum) {
        if (!StorageManager.hasValidFolder) return
        StorageManager.removeFile(idNum + ".kgif")

        try {
            var raw = StorageManager.readTextFile("manifest.json")
            if (raw.length > 0) {
                var items = JSON.parse(raw).filter(function(item) { return item.id !== idNum })
                StorageManager.writeTextFile("manifest.json", JSON.stringify(items, null, 2))
            }
        } catch (e) {}
    }

    FileDialog {
        id: filePicker
        title: "Select GIF or Image"
        nameFilters: ["Images & GIFs (*.gif *.png *.jpg *.jpeg)"]
        onAccepted: {
            var path = selectedFile.toString()
            var base = path.substring(path.lastIndexOf("/") + 1).replace(/\.[^/.]+$/, "")
            if (base.length === 0) base = "custom_gif"

            root.pendingFileUrl = selectedFile
            root.pendingFileName = base.substring(0, 18)
            gifNameInput.text = root.pendingFileName
            uploadPreviewPopup.open()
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

        // SUB-VIEW 0: ANIMATIONS MANAGER (Numeric IDs + order.txt)
        ColumnLayout {
            Layout.fillWidth: true
            spacing: 12
            visible: root.subTab === 0

            Rectangle {
                Layout.fillWidth: true
                height: 46
                radius: 10
                opacity: BleClient.isConnected ? 1.0 : 0.5
                color: Theme.accent
                Label {
                    anchors.centerIn: parent
                    text: "+ Upload GIF / Image to Keychain"
                    font.pixelSize: 13
                    font.bold: true
                    color: Theme.accentText
                }
                MouseArea {
                    anchors.fill: parent
                    onClicked: filePicker.open()
                }
            }

            Label {
                visible: root.animStatusMsg.length > 0
                text: root.animStatusMsg
                font.pixelSize: 11; font.bold: true
                color: Theme.success
                Layout.leftMargin: 4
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
                text: "CAROUSEL ORDER (" + BleClient.gifIds.length + " ITEMS)"
                font.pixelSize: 11; font.bold: true
                color: Theme.textSecondary
                Layout.leftMargin: 4
            }

            // Live Ordered List from BleClient.gifIds
            Repeater {
                model: BleClient.gifIds

                Rectangle {
                    id: gifRow
                    required property string modelData
                    required property int index
                    readonly property int numericId: parseInt(modelData)
                    readonly property bool isDefault: BleClient.defaultGifId === numericId

                    Layout.fillWidth: true
                    height: 58
                    radius: 10
                    color: Theme.surface
                    border.color: gifRow.isDefault ? Theme.accent : Theme.border
                    border.width: 1

                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: 12
                        anchors.rightMargin: 10
                        spacing: 6

                        Rectangle {
                            width: 44; height: 26; radius: 4
                            color: Theme.oledBg
                            border.color: Theme.border; border.width: 1
                            Label {
                                anchors.centerIn: parent
                                text: "ID " + gifRow.modelData
                                font.pixelSize: 9; font.bold: true; font.family: "Monospace"
                                color: Theme.oledPixel
                            }
                        }

                        ColumnLayout {
                            Layout.fillWidth: true
                            spacing: 2
                            Label {
                                text: root.getLabelForId(gifRow.modelData)
                                font.pixelSize: 13; font.bold: true
                                color: Theme.textPrimary
                                elide: Text.ElideRight
                                Layout.fillWidth: true
                            }
                            Label {
                                text: gifRow.isDefault ? "Default Boot Screen" : ("Slot #" + (gifRow.index + 1))
                                font.pixelSize: 11
                                color: Theme.textMuted
                            }
                        }

                        // Move Up (PUT /gifs/order:...)
                        Rectangle {
                            width: 28; height: 32; radius: 8
                            color: Theme.bg
                            opacity: gifRow.index > 0 ? 1.0 : 0.35
                            Label { anchors.centerIn: parent; text: "↑"; font.pixelSize: 13; font.bold: true; color: Theme.textPrimary }
                            MouseArea {
                                anchors.fill: parent
                                enabled: gifRow.index > 0 && BleClient.isConnected
                                onClicked: {
                                    var arr = BleClient.gifIds.slice()
                                    var tmp = arr[gifRow.index - 1]
                                    arr[gifRow.index - 1] = arr[gifRow.index]
                                    arr[gifRow.index] = tmp
                                    root.saveLocalOrderAndDefault(arr, BleClient.defaultGifId)
                                    BleClient.put("/gifs/order:" + arr.join(","))
                                }
                            }
                        }

                        // Move Down (PUT /gifs/order:...)
                        Rectangle {
                            width: 28; height: 32; radius: 8
                            color: Theme.bg
                            opacity: gifRow.index < BleClient.gifIds.length - 1 ? 1.0 : 0.35
                            Label { anchors.centerIn: parent; text: "↓"; font.pixelSize: 13; font.bold: true; color: Theme.textPrimary }
                            MouseArea {
                                anchors.fill: parent
                                enabled: gifRow.index < BleClient.gifIds.length - 1 && BleClient.isConnected
                                onClicked: {
                                    var arr = BleClient.gifIds.slice()
                                    var tmp = arr[gifRow.index + 1]
                                    arr[gifRow.index + 1] = arr[gifRow.index]
                                    arr[gifRow.index] = tmp
                                    root.saveLocalOrderAndDefault(arr, BleClient.defaultGifId)
                                    BleClient.put("/gifs/order:" + arr.join(","))
                                }
                            }
                        }

                        // Set Default Star (PUT /settings/default:<id>)
                        Rectangle {
                            width: 30; height: 32; radius: 8
                            color: gifRow.isDefault ? Theme.accentSubtle : Theme.bg
                            Label {
                                anchors.centerIn: parent
                                text: gifRow.isDefault ? "★" : "☆"
                                font.pixelSize: 15
                                color: gifRow.isDefault ? Theme.accent : Theme.textSecondary
                            }
                            MouseArea {
                                anchors.fill: parent
                                enabled: BleClient.isConnected
                                onClicked: {
                                    StorageManager.writeTextFile("default.txt", gifRow.modelData)
                                    BleClient.put("/settings/default:" + gifRow.modelData)
                                }
                            }
                        }

                        // Delete Trash (DELETE /gifs/<id>)
                        Rectangle {
                            width: 30; height: 32; radius: 8
                            color: Theme.bg
                            Label { anchors.centerIn: parent; text: "🗑"; font.pixelSize: 13; color: Theme.danger }
                            MouseArea {
                                anchors.fill: parent
                                enabled: BleClient.isConnected
                                onClicked: {
                                    var remaining = BleClient.gifIds.filter(function(x) { return x !== gifRow.modelData })
                                    root.removeFromLocalStorage(gifRow.numericId)
                                    root.saveLocalOrderAndDefault(remaining, BleClient.defaultGifId)
                                    BleClient.del("/gifs/" + gifRow.modelData)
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

                        // Real Live Scannable ZXing QR Code
                        Rectangle {
                            width: 88; height: 88; radius: 4
                            color: "#FFFFFF"

                            Image {
                                anchors.fill: parent
                                anchors.margins: 4
                                smooth: false
                                fillMode: Image.PreserveAspectFit
                                source: KgifEncoder.renderUpiQrPreviewUri(
                                    upiIdField.text,
                                    payeeNameField.text,
                                    root.upiAmount,
                                    root.upiNote
                                )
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

                    // Action Buttons: Beam Temp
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
                                onClicked: {
                                    if (!BleClient.isConnected) {
                                        root.upiStatusMsg = "Connect keychain first!"
                                        return
                                    }
                                    var ramBytes = KgifEncoder.encodeUpiQr(
                                        upiIdField.text, payeeNameField.text,
                                        root.upiAmount, root.upiNote, 1, false
                                    )
                                    BleClient.post("/qr/temp:" + ramBytes.byteLength)
                                    BleClient.sendBinaryChunks(ramBytes)
                                    BleClient.post("/gifs/commit")
                                    root.upiStatusMsg = "Beamed QR to RAM (auto-closes in 60s)!"
                                }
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

                                if (!BleClient.isConnected) {
                                    root.iceStatusMsg = "Saved locally — connect keychain to push!"
                                    return
                                }

                                var iceBytes = KgifEncoder.encodeEmergencyCard(
                                    iceNameField.text, iceBloodField.text,
                                    icePhoneField.text, iceEmailField.text, 2
                                )
                                StorageManager.writeFile("emergency.kgif", iceBytes)
                                BleClient.post("/gifs/emergency:" + iceBytes.byteLength)
                                BleClient.sendBinaryChunks(iceBytes)
                                BleClient.post("/gifs/commit:emergency")
                                root.iceStatusMsg = "Pushed hidden /gifs/emergency.kgif!"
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

    // GIF Preview & Custom Name Modal Sheet
    Popup {
        id: uploadPreviewPopup
        anchors.centerIn: Overlay.overlay
        width: Math.min(340, root.width - 32)
        modal: true
        focus: true
        padding: 16

        onClosed: previewAnim.playing = false
        onOpened: previewAnim.playing = true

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
                    text: "Preview & Name Animation"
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
                        onClicked: uploadPreviewPopup.close()
                    }
                }
            }

            // 128x64 Aspect OLED Preview Box
            Rectangle {
                Layout.fillWidth: true
                height: 130
                radius: 10
                color: Theme.oledBg
                border.color: Theme.border
                border.width: 1.5

                AnimatedImage {
                    id: previewAnim
                    anchors.centerIn: parent
                    width: 216
                    height: 108
                    source: root.pendingFileUrl
                    fillMode: Image.PreserveAspectFit
                    smooth: false
                }
            }

            // Custom GIF Name TextField
            ColumnLayout {
                Layout.fillWidth: true
                spacing: 4

                Label {
                    text: "DISPLAY NAME"
                    font.pixelSize: 10; font.bold: true
                    color: Theme.textSecondary
                }

                TextField {
                    id: gifNameInput
                    Layout.fillWidth: true
                    placeholderText: "Enter animation name..."
                    maximumLength: 20
                    color: Theme.textPrimary
                    font.pixelSize: 13
                    background: Rectangle {
                        radius: 8; color: Theme.bg
                        border.color: gifNameInput.activeFocus ? Theme.accent : Theme.border
                    }
                }
            }

            // Send via Bluetooth Button
            Rectangle {
                Layout.fillWidth: true
                height: 42
                radius: 8
                opacity: BleClient.isConnected ? 1.0 : 0.5
                color: Theme.accent

                Label {
                    anchors.centerIn: parent
                    text: BleClient.isConnected ? "📡 Send via Bluetooth" : "Connect Keychain First"
                    font.pixelSize: 13
                    font.bold: true
                    color: Theme.accentText
                }

                MouseArea {
                    anchors.fill: parent
                    enabled: BleClient.isConnected
                    onClicked: {
                        var customName = gifNameInput.text.trim()
                        if (customName.length === 0) customName = "Custom GIF"

                        var newId = root.nextAvailableId()
                        var kgifBytes = KgifEncoder.encodeMediaFile(root.pendingFileUrl, newId, 24)
                        if (kgifBytes.byteLength === 0) {
                            root.animStatusMsg = "Failed to encode selected file."
                            uploadPreviewPopup.close()
                            return
                        }

                        // 1. Save to local folder (Downloads/2luKeychain)
                        StorageManager.writeFile(newId + ".kgif", kgifBytes)
                        root.upsertLocalManifest(newId, customName, root.pendingFileUrl, kgifBytes.byteLength)
                        var updatedOrder = BleClient.gifIds.slice()
                        if (updatedOrder.indexOf(newId.toString()) === -1) updatedOrder.push(newId.toString())
                        var nextDef = (BleClient.defaultGifId > 0) ? BleClient.defaultGifId : newId
                        root.saveLocalOrderAndDefault(updatedOrder, nextDef)

                        root.setLabelForId(newId.toString(), customName)
                        BleClient.post("/gifs/" + newId + ":" + kgifBytes.byteLength)
                        BleClient.sendBinaryChunks(kgifBytes)
                        BleClient.post("/gifs/commit")

                        root.animStatusMsg = "Sent '" + customName + "' (ID #" + newId + ")"
                        uploadPreviewPopup.close()
                    }
                }
            }
        }
    }


}
