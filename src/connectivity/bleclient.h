#pragma once

#include <QObject>
#include <QBluetoothDeviceDiscoveryAgent>
#include <QBluetoothDeviceInfo>
#include <QLowEnergyController>
#include <QLowEnergyService>
#include <QBluetoothUuid>
#include <QQmlEngine>
#include <QTimer>
#include <QGeoPositionInfoSource>
#include <QSettings>

class BleClient : public QObject {
    Q_OBJECT
    QML_ELEMENT
    QML_SINGLETON

    Q_PROPERTY(bool isScanning READ isScanning NOTIFY stateChanged)
    Q_PROPERTY(bool isConnected READ isConnected NOTIFY stateChanged)
    Q_PROPERTY(QString statusText READ statusText NOTIFY stateChanged)

    Q_PROPERTY(int smoothedRssi READ smoothedRssi NOTIFY rssiChanged)
    Q_PROPERTY(int signalPercent READ signalPercent NOTIFY rssiChanged)
    Q_PROPERTY(bool highAccuracyGps READ highAccuracyGps NOTIFY gpsModeChanged)

    Q_PROPERTY(double lastLat READ lastLat NOTIFY lastLocationChanged)
    Q_PROPERTY(double lastLng READ lastLng NOTIFY lastLocationChanged)
    Q_PROPERTY(int uncertaintyMeters READ uncertaintyMeters NOTIFY lastLocationChanged)
    Q_PROPERTY(QString lastSeenTime READ lastSeenTime NOTIFY lastLocationChanged)

    Q_PROPERTY(int batteryPercent READ batteryPercent NOTIFY infoUpdated)
    Q_PROPERTY(QString fwVersion READ fwVersion NOTIFY infoUpdated)
    Q_PROPERTY(int freeStorageKb READ freeStorageKb NOTIFY infoUpdated)
    Q_PROPERTY(QStringList gifIds READ gifIds NOTIFY infoUpdated)
    Q_PROPERTY(int brightnessLevel READ brightnessLevel NOTIFY infoUpdated)
    Q_PROPERTY(int defaultGifId READ defaultGifId NOTIFY infoUpdated)
    Q_PROPERTY(int volumeLevel READ volumeLevel NOTIFY infoUpdated)
    Q_PROPERTY(int timeoutSec READ timeoutSec NOTIFY infoUpdated)
    Q_PROPERTY(bool autoCycle READ autoCycle NOTIFY infoUpdated)

public:
    explicit BleClient(QObject *parent = nullptr);

    bool isScanning() const { return m_scanning; }
    bool isConnected() const { return m_connected; }
    QString statusText() const { return m_statusText; }

    int smoothedRssi() const { return m_smoothedRssi; }
    int signalPercent() const { return qBound(0, 2 * (m_smoothedRssi + 100), 100); }
    bool highAccuracyGps() const { return m_highAccuracyGps; }

    double lastLat() const { return m_lastLat; }
    double lastLng() const { return m_lastLng; }
    int uncertaintyMeters() const { return m_uncertaintyMeters; }
    QString lastSeenTime() const { return m_lastSeenTime; }

    int batteryPercent() const { return m_batteryPercent; }
    QString fwVersion() const { return m_fwVersion; }
    int freeStorageKb() const { return m_freeStorageKb; }
    QStringList gifIds() const { return m_gifIds; }

    int brightnessLevel() const { return m_brightnessLevel; }
    int volumeLevel() const { return m_volumeLevel; }
    int timeoutSec() const { return m_timeoutSec; }
    bool autoCycle() const { return m_autoCycle; }
    int defaultGifId() const { return m_defaultGifId; }

    // REST-style GATT command helpers
    Q_INVOKABLE void get(const QString &route);
    Q_INVOKABLE void put(const QString &route);
    Q_INVOKABLE void post(const QString &route);
    Q_INVOKABLE void del(const QString &route);
    Q_INVOKABLE void sendRawCommand(const QString &cmd);
    Q_INVOKABLE void sendBinaryChunks(const QByteArray &data);

    Q_INVOKABLE void startScan();
    Q_INVOKABLE void disconnectDevice();
    Q_INVOKABLE void dropManualPin();


signals:
    void stateChanged();
    void eventReceived(const QString &payload);
    void rssiChanged();
    void gpsModeChanged();
    void lastLocationChanged();
    void infoUpdated();
    void ringPhoneRequested();
    void commandFailed(const QString &message);

private slots:
    void onDeviceDiscovered(const QBluetoothDeviceInfo &info);
    void onScanFinished();
    void onConnected();
    void onDisconnected();
    void onServiceDiscovered(const QBluetoothUuid &gatt);
    void onServiceStateChanged(QLowEnergyService::ServiceState newState);

private:
    static inline const QBluetoothUuid SERVICE_UUID{
        QStringLiteral("6E400001-B5A3-F393-E0A9-E50E24DCCA9E")
    };
    static inline const QBluetoothUuid CHAR_CMD_UUID{
        QStringLiteral("6E400002-B5A3-F393-E0A9-E50E24DCCA9E")
    };
    static inline const QBluetoothUuid CHAR_EVENT_UUID{
        QStringLiteral("6E400004-B5A3-F393-E0A9-E50E24DCCA9E")
    };
    static inline const QBluetoothUuid CHAR_DATA_UUID{
        QStringLiteral("6E400003-B5A3-F393-E0A9-E50E24DCCA9E")
    };

    QBluetoothDeviceDiscoveryAgent *m_discovery = nullptr;
    QLowEnergyController *m_controller = nullptr;
    QLowEnergyService *m_service = nullptr;

    bool m_scanning = false;
    bool m_connected = false;
    QString m_statusText = "Disconnected";
    QTimer *m_rssiTimer = nullptr;
    QGeoPositionInfoSource *m_gps = nullptr;
    int m_rssiSamples[3] = {-60, -60, -60};
    int m_sampleIdx = 0;
    int m_smoothedRssi = -60;

    bool m_highAccuracyGps = false;
    double m_liveLat = 22.5726;
    double m_liveLng = 88.3639;
    bool m_hasLiveFix = false;

    double m_lastLat = 22.5726;
    double m_lastLng = 88.3639;
    int m_uncertaintyMeters = 14;
    QString m_lastSeenTime = "Not recorded yet";

    int m_batteryPercent = 100;
    QString m_fwVersion = "v1.0.0";
    int m_freeStorageKb = 176;
    QStringList m_gifIds;
    int m_defaultGifId = 10;
    int m_brightnessLevel = 2;
    int m_volumeLevel = 2;
    int m_timeoutSec = 15;
    bool m_autoCycle = false;

    QString m_rxBuffer;
    qint64 m_lastPersistMs = 0;

    void connectToDevice(const QBluetoothDeviceInfo &info);
    void setStatus(const QString &text, bool scanning, bool connected);
    void parseIncomingEvent(const QString &msg);
    void setGpsAccuracyMode(bool highAccuracy);
    void loadSavedLocation();
    void saveCurrentLocationPin(int rssiForRadius, bool persist = false);
};
