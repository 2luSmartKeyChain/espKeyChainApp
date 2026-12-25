# 2lu Keychain — Project TODO List

## 📱 Android Companion App (`espKeyChain`)

### Phase 1: Core Reliability & Local Storage
- [ ] **Global Auto-Sync on Connect (`Main.qml`):** Move the Open-Meteo weather + Unix timestamp sync listener into `Main.qml` (bound to `SyncOtaPage`'s auto-sync switch) so `POST /sync:<unixTs>:<tempC>:<cond>` fires automatically on BLE connect without visiting Tab 4 first.
- [ ] **Auto-Reconnect & Device Switch (`BleClient` + `AppSettings`):** Persist the connected keychain's BLE MAC address after first pairing to auto-reconnect in the background on app launch, plus add a **"Forget / Switch Keychain"** action.
- [ ] **SQLite Database & Local `.kgif` Cache (`Qt6::Sql`):**
  - [ ] Create local SQLite table `gifs(id, name, file_path, size_bytes, frame_count, delay_ms, sort_order, is_default)`.
  - [ ] Cache encoded `.kgif` files in `AppDataLocation/kgifs/<id>.kgif` so thumbnails, file sizes (`KB`), and display names persist across sessions and allow instant re-push without re-encoding.
- [ ] **Android Hardware Back Gesture (`Main.qml`):** Intercept the Android Back button so open popups close first, non-Home tabs return to Tab 0 (`Home`), and pressing Back on `Home` minimizes/exits cleanly.
- [ ] **Clean Up QML Layout Warnings:** Replace fixed `width`/`height` inside `RowLayout`/`ColumnLayout` containers with `Layout.preferredWidth`/`Layout.preferredHeight`.

### Phase 2: Background Service & Reverse Alarm
- [ ] **Foreground BLE + GPS Service (`KeychainService.java`):**
  - [ ] Add `FOREGROUND_SERVICE`, `FOREGROUND_SERVICE_CONNECTED_DEVICE`, and `FOREGROUND_SERVICE_LOCATION` permissions + `<service>` declaration in `android/AndroidManifest.xml`.
  - [ ] Implement a low-priority silent persistent notification (*"2lu Keychain: Active"*) started/stopped via JNI from `BleClient` so RSSI polling and adaptive GPS continue running when the app is closed or minimized.
- [ ] **Background Location Permission (`main.cpp`):** Request `QLocationPermission::Always` ("Allow all the time") so background weak-RSSI GPS pin drops work with the screen off.
- [ ] **Reverse "Find My Phone" Alarm & Notifications:**
  - [ ] Request `POST_NOTIFICATIONS` runtime permission on Android 13+.
  - [ ] Trigger a high-priority heads-up notification (`IMPORTANCE_HIGH`) with a **"Stop Ringing"** action button + `RingtoneManager` (`TYPE_ALARM`) + `Vibrator` when `EVENT /ring_phone` arrives (bypassing Silent/DND mode).

### Phase 3: Call & Message Forwarding to Keychain OLED
- [ ] **Incoming Call Forwarding (`TelephonyCallback`):** Detect incoming calls (when `forwardCalls` is enabled) and send `POST /alert/call:<caller>` (or a short-duration 1,024-byte RAM banner) to flash on the keychain OLED for ~8 seconds.
- [ ] **VIP App Notification Forwarding (`NotificationListenerService`):** Implement `KeychainNotifListener.java` to forward selected app banners/OTPs (when `forwardVipApps` is enabled) via `POST /alert/msg:<app>:<text>`.

### Phase 4: Release & Packaging Polish
- [ ] **App Branding & Release Signing:** Set `android:label="2lu Keychain"`, add custom adaptive launcher icons (`android/res/mipmap-*`), and configure release APK/AAB keystore signing.

---

## 🔧 ESP32-C3 Keychain Firmware

### Phase 1: Sync With REST-Style BLE Protocol
- [ ] **REST Command Router (`BleManager.cpp`):**
  - [ ] Handle `GET /info` returning `200 INFO:<bat%>:<fw>:<freeKB>:<id1,id2,...>:<defaultId>:<bright>:<vol>:<timeSec>:<cycle>\n` (chunked at 20 bytes).
  - [ ] Handle `PUT /settings/bright:<v>`, `vol:<v>`, `time:<v>`, `cycle:<v>`, and `default:<id>` with NVS persistence and `200 OK:<route>\n` replies.
  - [ ] Handle `POST /sync:<unixTs>:<tempC>:<cond>`, `POST /alarm/esp:<1|0>`, `POST /wifi:<ssid>:<pass>`, and `POST /ota/start`.
- [ ] **Numeric ID Playlist & `/gifs/order.txt` (`AnimationEngine.cpp`):**
  - [ ] Parse the 12-byte `.kgif` header (`uint16_t id` at bytes `9..10`) and save uploaded animations as `/gifs/<id>.kgif`.
  - [ ] Read `/gifs/order.txt` on boot/reload to order the carousel playlist; support `PUT /gifs/order:<id1,id2,...>` and `DELETE /gifs/<id>`.

### Phase 2: RAM Overlays & Hidden Emergency Card
- [ ] **Dynamic UPI QR & Call/Message RAM Overlay:**
  - [ ] Handle `POST /qr/temp:1024` + `CHAR_DATA` binary stream into a dedicated 1,024-byte RAM buffer, wake OLED immediately, and auto-revert after **60 seconds** (or on any button press).
  - [ ] Handle short-duration (~8s) incoming call/message RAM alert banners (`POST /alert/call:...`, `POST /alert/msg:...`).
- [ ] **Hidden Emergency Contact Card (`/gifs/emergency.kgif`):**
  - [ ] Handle `POST /gifs/emergency:<len>` + `POST /gifs/commit:emergency` to save `/gifs/emergency.kgif` on LittleFS **without** adding it to `order.txt`.
  - [ ] Add a secret hardware button combo on the Home screen (e.g., **Triple-Press `SELECT`** or **`NEXT + PREV` chord**) to display `/gifs/emergency.kgif` until dismissed with `SELECT_LONG`.

### Phase 3: Hardware & OTA Stability
- [ ] **Fix GitHub OTA 90% Timeout (`OtaUpdater.cpp`):** Increase `HTTPClient` stream timeout and yield/feed watchdog during chunked `Update.write()` downloads so firmware updates reach 100% reliably.
- [ ] **Real Battery Voltage ADC Readout:** Replace mock battery percentage in `GET /info` with calibrated LiPo voltage divider readings (`analogReadMilliVolts()`).
- [ ] **BLE HID Media Control Bonding:** Test volume/play-pause HID reports directly on the ESP32-C3 hardware with Android.
