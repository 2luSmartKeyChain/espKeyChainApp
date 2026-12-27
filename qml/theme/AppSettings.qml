pragma Singleton
import QtQuick
import QtCore

QtObject {
    id: appSettings

    // 1. UI Appearance (0 = System, 1 = Light, 2 = Dark)
    property alias themeMode: uiStore.themeMode

    // 2. Default UPI Profile
    property alias defaultUpiId: upiStore.defaultUpiId
    property alias defaultPayeeName: upiStore.defaultPayeeName

    // 3. Emergency Contact (ICE) Profile
    property alias iceName: iceStore.iceName
    property alias iceBlood: iceStore.iceBlood
    property alias icePhone: iceStore.icePhone
    property alias iceEmail: iceStore.iceEmail

    // 4. Saved Wi-Fi Credentials (for quick OTA updates)
    property alias savedWifiSsid: wifiStore.savedWifiSsid
    property alias savedWifiPass: wifiStore.savedWifiPass

    property alias backupFolderUri: storageStore.backupFolderUri

    // Cursor for next gif ID
    property alias nextGifId: gifStore.nextGifId

    property Settings _gifStore: Settings{
        id: gifStore
        category: "gif_library"
        property int nextGifId: 0
    }

    property Settings _uiStore: Settings {
        id: uiStore
        category: "appearance"
        property int themeMode: 0
    }

    property Settings _upiStore: Settings {
        id: upiStore
        category: "upi_profile"
        property string defaultUpiId: "tulu@okaxis"
        property string defaultPayeeName: "Tulu"
    }

    property Settings _iceStore: Settings {
        id: iceStore
        category: "emergency_card"
        property string iceName: "Tulu"
        property string iceBlood: "B+"
        property string icePhone: "+91 98765 43210"
        property string iceEmail: "tulu@email.com"
    }

    property Settings _wifiStore: Settings {
        id: wifiStore
        category: "ota_wifi"
        property string savedWifiSsid: ""
        property string savedWifiPass: ""
    }

    property Settings _storageStore: Settings {
        id: storageStore
        category: "storage"
        property string backupFolderUri: ""
    }

}
