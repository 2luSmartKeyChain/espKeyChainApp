#include "bleclient.h"
#include <QDebug>

BleClient::BleClient(QObject *parent) : QObject(parent) {
    m_discovery = new QBluetoothDeviceDiscoveryAgent(this);
    m_discovery->setLowEnergyDiscoveryTimeout(8000);

    m_rssiTimer = new QTimer(this);
    m_rssiTimer->setInterval(2000);

    m_gps = QGeoPositionInfoSource::createDefaultSource(this);
    if (m_gps) {
        connect(m_gps, &QGeoPositionInfoSource::positionUpdated,
                this, [this](const QGeoPositionInfo &info) {
                    if (info.isValid()) {
                        m_liveLat = info.coordinate().latitude();
                        m_liveLng = info.coordinate().longitude();
                        m_hasLiveFix = true;
                        qDebug() << "[GPS] Fix:" << m_liveLat << m_liveLng
                                 << "mode:" << (m_highAccuracyGps ? "HIGH(2s)" : "ECO(30s)");
                    }
                });
    }

    connect(m_discovery, &QBluetoothDeviceDiscoveryAgent::deviceDiscovered,
            this, &BleClient::onDeviceDiscovered);
    connect(m_discovery, &QBluetoothDeviceDiscoveryAgent::finished,
            this, &BleClient::onScanFinished);
    connect(m_discovery, &QBluetoothDeviceDiscoveryAgent::errorOccurred,
            this, [this](QBluetoothDeviceDiscoveryAgent::Error err) {
                qWarning() << "[BLE] Scan error:" << err << m_discovery->errorString();
                setStatus("Scan Error: " + m_discovery->errorString(), false, false);
            });

    connect(m_rssiTimer, &QTimer::timeout, this, [this]() {
        if (m_connected && m_controller) {
            m_controller->readRssi();
        }
    });
}

void BleClient::setStatus(const QString &text, bool scanning, bool connected) {
    m_statusText = text;
    m_scanning = scanning;
    m_connected = connected;
    emit stateChanged();
}

void BleClient::setGpsAccuracyMode(bool highAccuracy) {
    if (!m_gps || m_highAccuracyGps == highAccuracy) return;

    m_highAccuracyGps = highAccuracy;
    if (highAccuracy) {
        // Tier 2: Weak BLE signal (< -78 dBm) -> 2s Hardware Satellite GPS
        m_gps->setPreferredPositioningMethods(QGeoPositionInfoSource::AllPositioningMethods);
        m_gps->setUpdateInterval(2000);
        qDebug() << "[GPS] Switched to HIGH-ACCURACY (2s satellite)";
    } else {
        // Tier 1: Strong BLE signal (>= -78 dBm) -> 30s Eco Network/Wi-Fi Location
        m_gps->setPreferredPositioningMethods(QGeoPositionInfoSource::NonSatellitePositioningMethods);
        m_gps->setUpdateInterval(30000);
        qDebug() << "[GPS] Switched to ECO MODE (30s network)";
    }
    emit gpsModeChanged();
}

void BleClient::loadSavedLocation() {
    QSettings prefs;
    prefs.beginGroup("finder");
    m_lastLat           = prefs.value("lat", 22.5726).toDouble();
    m_lastLng           = prefs.value("lng", 88.3639).toDouble();
    m_uncertaintyMeters = prefs.value("radius", 14).toInt();
    m_lastSeenTime      = prefs.value("time", "Not recorded yet").toString();
    prefs.endGroup();
}

void BleClient::saveCurrentLocationPin(int rssiForRadius, bool persist) {
    double exponent = (-62.0 - rssiForRadius) / 25.0;
    m_uncertaintyMeters = qBound(3, static_cast<int>(qPow(10.0, exponent)), 60);
    m_lastSeenTime = QDateTime::currentDateTime().toString("dd MMM, hh:mm AP");

    if(persist){
        QSettings prefs;
        prefs.beginGroup("finder");
        prefs.setValue("lat", m_lastLat);
        prefs.setValue("lng", m_lastLng);
        prefs.setValue("radius", m_uncertaintyMeters);
        prefs.setValue("time", m_lastSeenTime);
        prefs.endGroup();
        m_lastPersistMs = QDateTime::currentMSecsSinceEpoch();
    }

    emit lastLocationChanged();
}

void BleClient::dropManualPin() {
    if (m_gps) m_gps->requestUpdate(5000);
    if (m_hasLiveFix) {
        m_lastLat = m_liveLat;
        m_lastLng = m_liveLng;
    }
    saveCurrentLocationPin(m_smoothedRssi);
}


void BleClient::startScan() {
    if (m_connected) {
        disconnectDevice();
        return;
    }
    if (m_scanning) return;

    qDebug() << "[BLE] Starting scan for 2lu Keychain...";
    setStatus("Scanning...", true, false);
    m_discovery->start(QBluetoothDeviceDiscoveryAgent::LowEnergyMethod);
}

void BleClient::onDeviceDiscovered(const QBluetoothDeviceInfo &info) {
    if (!(info.coreConfigurations() & QBluetoothDeviceInfo::LowEnergyCoreConfiguration)) {
        return;
    }

    bool hasService = info.serviceUuids().contains(SERVICE_UUID);
    bool hasName = info.name().contains("2lu", Qt::CaseInsensitive);

    if (hasService || hasName) {
        qDebug() << "[BLE] Found keychain:" << info.name() << info.address().toString();
        m_discovery->stop();
        connectToDevice(info);
    }
}

void BleClient::onScanFinished() {
    if (m_scanning && !m_connected && !m_controller) {
        setStatus("Keychain not found", false, false);
    }
}

void BleClient::connectToDevice(const QBluetoothDeviceInfo &info) {
    setStatus("Connecting...", false, false);

    if (m_controller) {
        m_controller->deleteLater();
        m_controller = nullptr;
    }

    m_controller = QLowEnergyController::createCentral(info, this);
    connect(m_controller, &QLowEnergyController::connected,
            this, &BleClient::onConnected);
    connect(m_controller, &QLowEnergyController::disconnected,
            this, &BleClient::onDisconnected);
    connect(m_controller, &QLowEnergyController::serviceDiscovered,
            this, &BleClient::onServiceDiscovered);
    connect(m_controller, &QLowEnergyController::discoveryFinished,
            this, [this]() {
                if (!m_service) {
                    setStatus("Service missing", false, false);
                    disconnectDevice();
                }
            });
    connect(m_controller, &QLowEnergyController::errorOccurred,
            this, [this](QLowEnergyController::Error err) {
        qWarning() << "[BLE] Controller error:" << err << (m_controller ? m_controller->errorString(): QString());
        disconnectDevice();
        setStatus("Connection Error - tap Connect to retry", false, false);
            });
    connect(m_controller, &QLowEnergyController::rssiRead,
            this, [this](qint16 rssi) {
                m_rssiSamples[m_sampleIdx] = static_cast<int>(rssi);
                m_sampleIdx = (m_sampleIdx + 1) % 3;
                m_smoothedRssi = (m_rssiSamples[0] + m_rssiSamples[1] + m_rssiSamples[2]) / 3;

                // Two-tier adaptive GPS switching (with 4 dBm hysteresis)
                if (!m_highAccuracyGps && m_smoothedRssi < -78) {
                    setGpsAccuracyMode(true);
                } else if (m_highAccuracyGps && m_smoothedRssi > -74) {
                    setGpsAccuracyMode(false);
                }

                if (m_hasLiveFix) {
                    m_lastLat = m_liveLat;
                    m_lastLng = m_liveLng;
                    // Persist at most once a minute; disconnect always persists
                    const bool persist = QDateTime::currentMSecsSinceEpoch() - m_lastPersistMs > 60000;
                    saveCurrentLocationPin(m_smoothedRssi, persist);
                }
            });


    m_controller->connectToDevice();
}

void BleClient::onConnected() {
    qDebug() << "[BLE] Connected! Negotiated MTU:" << m_controller->mtu();
    m_controller->discoverServices();
}

void BleClient::onServiceDiscovered(const QBluetoothUuid &gatt) {
    if (gatt == SERVICE_UUID) {
        m_service = m_controller->createServiceObject(SERVICE_UUID, this);
        if (m_service) {
            connect(m_service, &QLowEnergyService::stateChanged,
                    this, &BleClient::onServiceStateChanged);
            m_service->discoverDetails();
        }
    }
}

void BleClient::onServiceStateChanged(QLowEnergyService::ServiceState newState) {
    if (newState == QLowEnergyService::RemoteServiceDiscovered) {
        qDebug() << "[BLE] Keychain GATT service ready!";
        setStatus("Connected", false, true);
        m_rssiTimer->start();

        if (m_gps) {
            m_highAccuracyGps = true; // Force transition into Eco mode
            setGpsAccuracyMode(false);
            m_gps->startUpdates();
            m_gps->requestUpdate(5000);
        }

        auto eventChar = m_service->characteristic(CHAR_EVENT_UUID);
        if (eventChar.isValid()) {
            connect(m_service, &QLowEnergyService::characteristicChanged,
                    this, [this](const QLowEnergyCharacteristic &c, const QByteArray &val) {
                        if (c.uuid() == CHAR_EVENT_UUID) {
                            m_rxBuffer += QString::fromUtf8(val);
                            int nlIdx;
                            while ((nlIdx = m_rxBuffer.indexOf('\n')) != -1) {
                                QString line = m_rxBuffer.left(nlIdx).trimmed();
                                m_rxBuffer.remove(0, nlIdx + 1);
                                if (!line.isEmpty()) {
                                    qDebug() << "[BLE <- Complete]" << line;
                                    parseIncomingEvent(line);
                                }
                            }
                        }
                    });


            connect(m_service, &QLowEnergyService::descriptorWritten,
                    this, [this](const QLowEnergyDescriptor &desc, const QByteArray &) {
                        if (desc.uuid() == QBluetoothUuid::DescriptorType::ClientCharacteristicConfiguration) {
                            qDebug() << "[BLE] Notifications enabled, requesting /info...";
                            get("/info");
                        }
                    });

            auto cccd = eventChar.clientCharacteristicConfiguration();
            if (cccd.isValid()) {
                m_service->writeDescriptor(cccd, QLowEnergyCharacteristic::CCCDEnableNotification);
            } else {
                get("/info");
            }
        }
    }
}

void BleClient::parseIncomingEvent(const QString &msg) {
    qDebug() << "[BLE <- Keychain]" << msg;
    if (msg.startsWith("200 INFO:")) {
        const QString body = msg.mid(QStringLiteral("200 INFO:").length());
        const QStringList parts = body.split(':');
        if (parts.size() >= 9) {
            m_batteryPercent  = parts[0].toInt();
            m_fwVersion       = parts[1];
            m_freeStorageKb   = parts[2].toInt();
            m_gifIds          = parts[3].isEmpty() ? QStringList() : parts[3].split(',');
            m_defaultGifId    = parts[4].toInt();
            m_brightnessLevel = parts[5].toInt();
            m_volumeLevel     = parts[6].toInt();
            m_timeoutSec      = parts[7].toInt();
            m_autoCycle       = (parts[8].toInt() == 1);
            emit infoUpdated();
        }
    } else if (msg.startsWith("200 OK:/settings/")) {
        const QString kvStr = msg.mid(QStringLiteral("200 OK:/settings/").length());
        const QStringList kv = kvStr.split(':');
        if (kv.size() == 2) {
            if (kv[0] == "bright")       m_brightnessLevel = kv[1].toInt();
            else if (kv[0] == "vol")     m_volumeLevel     = kv[1].toInt();
            else if (kv[0] == "time")    m_timeoutSec      = kv[1].toInt();
            else if (kv[0] == "cycle")   m_autoCycle       = (kv[1].toInt() == 1);
            else if (kv[0] == "default") m_defaultGifId    = kv[1].toInt();
            emit infoUpdated();
        }
    } else if (msg == "EVENT /ring_phone") {
        emit ringPhoneRequested();
    } else if (msg.startsWith("ERR") || msg.startsWith("4") || msg.startsWith("S")){
        emit commandFailed(msg);
    }
    emit eventReceived(msg);
}

void BleClient::disconnectDevice() {
    m_rssiTimer->stop();
    if (m_gps) m_gps->stopUpdates();
    if (m_hasLiveFix) {
        m_lastLat = m_liveLat;
        m_lastLng = m_liveLng;
        saveCurrentLocationPin(m_smoothedRssi);
    }
    if (m_service) {
        m_service->deleteLater();
        m_service = nullptr;
    }
    if (m_controller) {
        m_controller->disconnectFromDevice();
        m_controller->deleteLater();
        m_controller = nullptr;
    }
    setStatus("Disconnected", false, false);
}

void BleClient::onDisconnected() {
    qDebug() << "[BLE] Disconnected.";
    m_rssiTimer->stop();
    m_rxBuffer.clear();
    if (m_gps) m_gps->stopUpdates();
    if (m_hasLiveFix) {
        m_lastLat = m_liveLat;
        m_lastLng = m_liveLng;
        saveCurrentLocationPin(m_smoothedRssi);
    }
    if (m_service) {
        m_service->deleteLater();
        m_service = nullptr;
    }
    if (m_controller){
        m_controller->deleteLater();
        m_controller = nullptr;
    }
    setStatus("Disconnected", false, false);
}

void BleClient::get(const QString &route)  { sendRawCommand("GET " + route); }
void BleClient::put(const QString &route)  { sendRawCommand("PUT " + route); }
void BleClient::post(const QString &route) { sendRawCommand("POST " + route); }
void BleClient::del(const QString &route)  { sendRawCommand("DELETE " + route); }

void BleClient::sendRawCommand(const QString &cmd) {
    if (!m_connected || !m_service) return;

    auto cmdChar = m_service->characteristic(CHAR_CMD_UUID);
    if (cmdChar.isValid()) {
        qDebug() << "[BLE -> Keychain]" << cmd;
        m_service->writeCharacteristic(cmdChar, cmd.toUtf8(), QLowEnergyService::WriteWithResponse);
    }
}

void BleClient::sendBinaryChunks(const QByteArray &data) {
    if (!m_connected || !m_service || data.isEmpty()) return;

    auto dataChar = m_service->characteristic(CHAR_DATA_UUID);
    if (!dataChar.isValid()) return;

    // Leave 3 bytes for ATT header; cap chunk at 500 bytes
    int chunkSize = qBound(20, m_controller ? (m_controller->mtu() - 3) : 240, 500);
    for (int offset = 0; offset < data.size(); offset += chunkSize) {
        QByteArray chunk = data.mid(offset, chunkSize);
        m_service->writeCharacteristic(dataChar, chunk, QLowEnergyService::WriteWithoutResponse);
    }
}
