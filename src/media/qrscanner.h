#pragma once

#include <QObject>
#include <QVideoSink>
#include <QVideoFrame>
#include <QQmlEngine>
#include <atomic>

class QrScanner : public QObject {
    Q_OBJECT
    QML_ELEMENT
    QML_SINGLETON

    Q_PROPERTY(QVideoSink* videoSink READ videoSink WRITE setVideoSink NOTIFY videoSinkChanged)
    Q_PROPERTY(bool active READ active WRITE setActive NOTIFY activeChanged)

public:
    explicit QrScanner(QObject *parent = nullptr);

    QVideoSink* videoSink() const { return m_sink; }
    void setVideoSink(QVideoSink *sink);

    bool active() const { return m_active; }
    void setActive(bool active);

signals:
    void videoSinkChanged();
    void activeChanged();
    void qrDecoded(const QString &payload);

private slots:
    void onVideoFrameChanged(const QVideoFrame &frame);

private:
    QVideoSink *m_sink = nullptr;
    std::atomic<bool> m_active{false};
    std::atomic<bool> m_busy{false};
    int m_frameSkip = 0;
};
