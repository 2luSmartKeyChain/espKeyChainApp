#pragma once

#include <QObject>
#include <QBluetoothDeviceDiscoveryAgent>
#include <QBluetoothDeviceInfo>
#include <QLowEnergyController>
#include <QLowEnergyService>
#include <QBluetoothUuid>
#include <QQmlEngine>
#include <QTimer>

class BleClient : public QObject {
    Q_OBJECT
    QML_ELEMENT
    QML_SINGLETON

    Q_PROPERTY(bool isScanning READ isScanning NOTIFY stateChanged)
    Q_PROPERTY(bool isConnected READ isConnected NOTIFY stateChanged)
    Q_PROPERTY(QString statusText READ statusText NOTIFY stateChanged)
    Q_PROPERTY(int rssiDbm READ rssiDbm NOTIFY rssiChanged)
    Q_PROPERTY(int signalPercent READ signalPercent NOTIFY rssiChanged)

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
    int rssiDbm() const { return m_rssiDbm; }
    int signalPercent() const { return qBound(0, 2 * (m_rssiDbm + 100), 100); }

    int batteryPercent() const { return m_batteryPercent; }
    QString fwVersion() const { return m_fwVersion; }
    int freeStorageKb() const { return m_freeStorageKb; }
    QStringList gifIds() const { return m_gifIds; }

    // REST-style GATT command helpers
    Q_INVOKABLE void get(const QString &route);
    Q_INVOKABLE void put(const QString &route);
    Q_INVOKABLE void post(const QString &route);
    Q_INVOKABLE void del(const QString &route);
    Q_INVOKABLE void sendRawCommand(const QString &cmd);
    Q_INVOKABLE void sendBinaryChunks(const QByteArray &data);
    int brightnessLevel() const { return m_brightnessLevel; }
    int volumeLevel() const { return m_volumeLevel; }
    int timeoutSec() const { return m_timeoutSec; }
    bool autoCycle() const { return m_autoCycle; }
    int defaultGifId() const { return m_defaultGifId; }

    Q_INVOKABLE void startScan();
    Q_INVOKABLE void disconnectDevice();


signals:
    void stateChanged();
    void eventReceived(const QString &payload);
    void rssiChanged();
    void infoUpdated();
    void ringPhoneRequested();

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
    int m_rssiDbm = -60;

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

    void connectToDevice(const QBluetoothDeviceInfo &info);
    void setStatus(const QString &text, bool scanning, bool connected);
    void parseIncomingEvent(const QString &msg);
};
