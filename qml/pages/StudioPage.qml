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

    ListModel{
        id: localGifModel
    }

    function reloadLocalLibrary(){
        localGifModel.clear()
        if(!StorageManager.hasValidFolder) return

        var raw = StorageManager.readTextFile("manifest.json")
        if(!raw || raw.length === 0) return

        try{
            let items = JSON.parse(raw)
            if(!Array.isArray(items)) return
            for(let i=0;i<items.length;i++){
                let item = items[i]
                const itemId = item ? Number(item.id) : 0
                if(item && isFinite(itemId) && itemId >0){
                    localGifModel.append({
                                             gifId: itemId,
                                             gifName: item.userName || ("Animation #" + itemId),
                                             sizeBytes: item.sizeBytes || 0
                                         })
                }
            }
        }catch(e){
            root.animStatusMsg = "Local KGIF manifest is invalid"
        }
    }

    function getLabelForId(idStr) {
        // Reading count makes bingdings re-evaluate when the library reloads
        const count = localGifModel.count
        const id = Number(idStr)
        for(let i=0;i<count;i++){
            const row = localGifModel.get(i)
            if(row.gifId === id) return row.gifName;
        }

        return idStr === "1" ? "Default UPI QR" : ("Animation #" + idStr)
    }

    // IDs below 10 are reserved for built-in cards
    readonly property int firstUserGifId: 10
    readonly property int lastUserGifId: 999

    function nextAvailableId() {
        const size = root.lastUserGifId - root.firstUserGifId + 1
        const used = {}
        for(let i=0;i<BleClient.gifIds.length;i++){
            used[parseInt(BleClient.gifIds[i])] = true
        }
        for(let j=0;j<localGifModel.count;j++){
            used[localGifModel.get(j).gifId] = true
        }

        const cursor = Math.max(root.firstUserGifId, Number(AppSettings.nextGifId) || 0)
        const startOffSet = (cursor - root.firstUserGifId) % size
        for(let k = 0;k<size;k++){
            const candidate = root.firstUserGifId + (startOffSet + k)%size
            if(!used[candidate]) return candidate
        }
        return -1
    }

    Connections{
        target: BleClient
        function onCommandFailed(msg){
            root.animStatusMsg = "KeyChain error: " + msg
        }
    }

    function saveLocalOrderAndDefault(idsArray, defId) {
        if (!StorageManager.hasValidFolder) return
        StorageManager.writeTextFile("order.txt", idsArray.join("\n") + (idsArray.length > 0 ? "\n" : ""))
        if (defId !== undefined && defId !== null) {
            StorageManager.writeTextFile("default.txt", defId.toString())
        }
    }

    function writeLocalManifest(items){
        const manifestText = JSON.stringify(items, null, 2)
        if (StorageManager.fileExists("manifest.json") && !StorageManager.removeFile("manifest.json")){
            return false
        }
        return StorageManager.writeTextFile("manifest.json", manifestText)
    }

    function upsertLocalManifest(idNum, userName, origFileUrl, byteSize) {
        if (!StorageManager.hasValidFolder) return false
        var items = []
        const raw = StorageManager.readTextFile("manifest.json")
        if(raw.length > 0){
            try{
                const parsed = JSON.parse(raw)
                if (Array.isArray(parsed)) items = parsed
            }catch(e){
                root.animStatusMsg = "Existing manifest was invalid; rebuilding it."
            }
        }

        var origPath = origFileUrl.toString()
        var entry = {
            "id": idNum,
            "userName": userName,
            "storedName": idNum + ".kgif",
            "originalPath": origPath,
            "sizeBytes": byteSize
        }

        var replaced = false
        for (let i = 0; i < items.length; i++) {
            if (items[i].id === idNum) {
                items[i] = entry
                replaced = true
                break
            }
        }
        if (!replaced) items.push(entry)
        if(!root.writeLocalManifest(items)){
            root.animStatusMsg = "KGIF saved, but manifest.json could not be written."
            return false
        }
        root.reloadLocalLibrary()
        return true
    }

    function removeFromLocalStorage(idNum) {
        if (!StorageManager.hasValidFolder) return
        const fileName = idNum + ".kgif"
        if (StorageManager.fileExists(fileName) && !StorageManager.removeFile(idNum + ".kgif")) return

        const raw = StorageManager.readTextFile("manifest.json")
        if(raw.length === 0){
            root.reloadLocalLibrary()
            return
        }

        try{
            const parsed = JSON.parse(raw)
            if(!Array.isArray(parsed)){
                root.animStatusMsg = "Local KGIF manifest is invalid"
                return
            }
            const items = parsed.filter(function(item) {return Number(item.id) != idNum})

            if(!root.writeLocalManifest(items)){
                root.animStatusMsg = "KGIF deleted, but manifest.json could not be updated"
                return
            }
            root.reloadLocalLibrary()
        }catch(e){
            root.animStatusMsg = "Local KGIF manifest is invalid"
        }
    }

    function pushLocalGif(gifId, gifName){
        if(!BleClient.isConnected){
            root.animStatusMsg = "Connect the keychain before pushing a local KGIF."
            return
        }

        const kgifBytes = StorageManager.readFile(gifId + ".kgif")
        if(!kgifBytes || kgifBytes.byteLength === 0){
            root.animStatusMsg = "Local KGIF file is missing for ID #" + gifId + "."
            return
        }

        BleClient.post("/gifs/" + gifId + ":" + kgifBytes.byteLength)
        BleClient.sendBinaryChunks(kgifBytes)
        BleClient.post("/gifs/commit")
        root.animStatusMsg = "Pushed '" + gifName + "' (ID #" + gifId + ") to the keychain."
    }

    Component.onCompleted: reloadLocalLibrary()

    Connections{
        target: StorageManager
        function onFolderChanged(){
            root.reloadLocalLibrary()
        }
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
                color: Theme.accent
                Label {
                    anchors.centerIn: parent
                    text: "+ Add GIF / Image to Local Library"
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
                text: "ESP32 STORED KGIFS (" + BleClient.gifIds.length + " ITEMS)"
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
                                    root.saveLocalOrderAndDefault(remaining, BleClient.defaultGifId)
                                    BleClient.del("/gifs/" + gifRow.modelData)
                                    root.animStatusMsg = "Removed ID #" + gifRow.numericId + " from the keychain. Local copy kept"
                                }
                            }
                        }
                    }
                }
            }

            Label{
                text: "LOCAL KGIF LIBRARY (" + localGifModel.count + " ITEMS)"
                font.pixelSize: 11; font.bold: true
                color: Theme.textSecondary
                Layout.leftMargin: 4
            }

            Rectangle{
                Layout.fillWidth: true
                implicitHeight: localEmptyLabel.visible ? 58 : 0
                visible: localGifModel.count === 0
                radius: 10
                color: Theme.surface
                border.color: Theme.border
                border.width: 1

                Label{
                    id: localEmptyLabel
                    anchors.centerIn: parent
                    text: StorageManager.hasValidFolder? "No local KGIFs yet. Add one above." : "Choose a storage folder to build your local library."
                    font.pixelSize: 12
                    color: Theme.textMuted
                }
            }

            Repeater{
                model: localGifModel

                Rectangle{
                    id: localGifCard
                    required property int gifId
                    required property string gifName
                    required property int sizeBytes
                    readonly property bool installedOnEsp: BleClient.gifIds.indexOf(String(gifId)) !== -1

                    Layout.fillWidth: true
                    implicitHeight: localCardRow.implicitHeight + 20
                    radius: 10
                    color: localGifCard.installedOnEsp ? Theme.connectedBg : Theme.surface
                    border.color: localGifCard.installedOnEsp ? Theme.success : Theme.border
                    border.width: 1

                    RowLayout{
                        id: localCardRow
                        anchors.fill: parent
                        anchors.margins: 10
                        spacing: 8

                        Rectangle{
                            Layout.preferredHeight: 30
                            Layout.preferredWidth: 40
                            radius: 5
                            color: Theme.oledBg
                            border.color: localGifCard.installedOnEsp ? Theme.success : Theme.border
                            Label{
                                anchors.centerIn: parent
                                text: "ID " + localGifCard.gifId
                                font.pixelSize: 9
                                font.bold: true
                                font.family: "Monospace"
                                color: Theme.oledPixel
                            }
                        }

                        ColumnLayout{
                            Layout.fillWidth: true
                            spacing: 2
                            Label{
                                Layout.fillWidth: true
                                text: localGifCard.gifName
                                font.pixelSize: 13
                                font.bold: true
                                color: Theme.textPrimary
                                elide: Text.ElideRight
                            }

                            Label{
                                text: localGifCard.installedOnEsp ? "Stored on ESP32" : Math.ceil(localGifCard.sizeBytes/1024) + " KB(Local Only)"
                                font.pixelSize: 11
                                color: localGifCard.installedOnEsp ? Theme.success : Theme.textMuted
                            }
                        }

                        Rectangle{
                            visible: !localGifCard.installedOnEsp
                            Layout.preferredWidth: 58
                            Layout.preferredHeight: 32
                            radius: 8
                            color: Theme.accent
                            Label{
                                anchors.centerIn: parent
                                text: "Push"
                                font.pixelSize: 11
                                font.bold: true
                                color: Theme.accentText
                            }
                            MouseArea{
                                anchors.fill: parent
                                enabled: BleClient.isConnected
                                onClicked: root.pushLocalGif(localGifCard.gifId, localGifCard.gifName)
                            }
                        }

                        Rectangle{
                            Layout.preferredWidth: 32
                            Layout.preferredHeight: 32
                            radius: 8
                            color: Theme.bg
                            Label{
                                anchors.centerIn: parent
                                text: "🗑"
                                font.pixelSize: 13
                                color: Theme.danger
                            }

                            MouseArea{
                                anchors.fill: parent
                                onClicked: root.removeFromLocalStorage(localGifCard.gifId)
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

            // Save to the local library? pushing is a seperate action on the local card.
            Rectangle {
                Layout.fillWidth: true
                height: 42
                radius: 8
                color: Theme.accent

                Label {
                    anchors.centerIn: parent
                    text: "Save to Local KGIF Library"
                    font.pixelSize: 13
                    font.bold: true
                    color: Theme.accentText
                }

                MouseArea {
                    anchors.fill: parent
                    onClicked: {
                        var customName = gifNameInput.text.trim()
                        if (customName.length === 0) customName = "Custom GIF"

                        var newId = root.nextAvailableId()
                        for(let i=0;i<localGifModel.count;++i){
                            newId = Math.max(newId, localGifModel.get(i).gifId + 1)
                        }

                        var kgifBytes = KgifEncoder.encodeMediaFile(root.pendingFileUrl, newId, 24)
                        if (kgifBytes.byteLength === 0) {
                            root.animStatusMsg = "Failed to encode selected file."
                            uploadPreviewPopup.close()
                            return
                        }

                        if(!StorageManager.hasValidFolder || !StorageManager.writeFile(newId + ".kgif", kgifBytes)){
                            root.animStatusMsg = "Could not save the KGIF to the selected storage folder."
                            return
                        }

                        if(!root.upsertLocalManifest(newId, customName, root.pendingFileUrl, kgifBytes.byteLength)){
                            return
                        }

                        root.animStatusMsg = "Saved '" + customName + "' (ID #" + newId + ")"
                        uploadPreviewPopup.close()
                    }
                }
            }
        }
    }


}
