#pragma once

#include <QObject>
#include <QUrl>
#include <QByteArray>
#include <QImage>
#include <QQmlEngine>
#include <QBuffer>

class KgifEncoder : public QObject {
    Q_OBJECT
    QML_ELEMENT
    QML_SINGLETON

public:
    explicit KgifEncoder(QObject *parent = nullptr);

    // Converts a local .gif / .png / .jpg file into a 12-byte header .kgif byte array
    Q_INVOKABLE QByteArray encodeMediaFile(const QUrl &fileUrl, quint16 gifId, int maxFrames = 24);

    // Renders a 128x64 UPI QR + Amount card (returns 1024B raw OLED buffer OR 1036B .kgif)
    Q_INVOKABLE QByteArray encodeUpiQr(const QString &upiId,
                                       const QString &payeeName,
                                       const QString &amount,
                                       const QString &note,
                                       quint16 gifId,
                                       bool wrapInKgifHeader);

    // Renders a 128x64 Emergency Contact (ICE) card as a 1036B .kgif (ID #2)
    Q_INVOKABLE QByteArray encodeEmergencyCard(const QString &name,
                                               const QString &blood,
                                               const QString &phone,
                                               const QString &email,
                                               quint16 gifId = 2);

    Q_INVOKABLE QString renderUpiQrPreviewUri(const QString &upiId,
                                              const QString &payeeName,
                                              const QString &amount,
                                              const QString &note);


private:
    static QByteArray packHorizontal1Bit(const QImage &monoImg);
    static QImage ditherTo128x64(const QImage &src);
    static QByteArray buildKgifHeader(quint16 gifId, quint8 frameCount, quint16 delayMs);
};
