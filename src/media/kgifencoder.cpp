#include "kgifencoder.h"
#include <QMovie>
#include <QPainter>
#include <QFont>
#include <QUrlQuery>
#include <QtEndian>
#include <QDebug>
#include "CreateBarcode.h"
#include "WriteBarcode.h"

KgifEncoder::KgifEncoder(QObject *parent) : QObject(parent) {}

QByteArray KgifEncoder::buildKgifHeader(quint16 gifId, quint8 frameCount, quint16 delayMs) {
    QByteArray hdr(12, '\0');
    hdr[0] = 'K'; hdr[1] = 'G'; hdr[2] = 'I'; hdr[3] = 'F';
    hdr[4] = static_cast<char>(128);
    hdr[5] = static_cast<char>(64);
    hdr[6] = static_cast<char>(frameCount);
    qToLittleEndian<quint16>(delayMs, reinterpret_cast<uchar*>(hdr.data() + 7));
    qToLittleEndian<quint16>(gifId,   reinterpret_cast<uchar*>(hdr.data() + 9));
    hdr[11] = 0x00;
    return hdr;
}

// Packs a 128x64 QImage into 1024 bytes (16 bytes per row, MSB first) matching SSD1306 drawBitmap
QByteArray KgifEncoder::packHorizontal1Bit(const QImage &img) {
    QByteArray out(1024, '\0');
    for (int y = 0; y < 64; ++y) {
        for (int x = 0; x < 128; ++x) {
            if (qGray(img.pixel(x, y)) > 127) {
                int byteIdx = y * 16 + (x >> 3);
                out[byteIdx] = static_cast<char>(static_cast<uchar>(out[byteIdx]) | (0x80 >> (x & 7)));
            }
        }
    }
    return out;
}

// Floyd-Steinberg error-diffusion dithering for crisp 128x64 monochrome OLED art
QImage KgifEncoder::ditherTo128x64(const QImage &src) {
    QImage scaled = src.scaled(128, 64, Qt::IgnoreAspectRatio, Qt::SmoothTransformation)
    .convertToFormat(QImage::Format_Grayscale8);

    float err[64][128];
    for (int y = 0; y < 64; ++y) {
        const uchar *line = scaled.constScanLine(y);
        for (int x = 0; x < 128; ++x) err[y][x] = static_cast<float>(line[x]);
    }

    QImage out(128, 64, QImage::Format_Grayscale8);
    for (int y = 0; y < 64; ++y) {
        uchar *dst = out.scanLine(y);
        for (int x = 0; x < 128; ++x) {
            float oldPx = err[y][x];
            float newPx = (oldPx >= 128.0f) ? 255.0f : 0.0f;
            dst[x] = static_cast<uchar>(newPx);
            float quantErr = oldPx - newPx;

            if (x + 1 < 128)                 err[y][x + 1]     += quantErr * (7.0f / 16.0f);
            if (y + 1 < 64 && x > 0)         err[y + 1][x - 1] += quantErr * (3.0f / 16.0f);
            if (y + 1 < 64)                  err[y + 1][x]     += quantErr * (5.0f / 16.0f);
            if (y + 1 < 64 && x + 1 < 128)   err[y + 1][x + 1] += quantErr * (1.0f / 16.0f);
        }
    }
    return out;
}

QByteArray KgifEncoder::encodeMediaFile(const QUrl &fileUrl, quint16 gifId, int maxFrames) {
    const QString localPath = fileUrl.isLocalFile() ? fileUrl.toLocalFile() : fileUrl.toString();
    QMovie movie(localPath);

    QList<QByteArray> frames;
    quint16 delayMs = 80;

    if (movie.isValid() && movie.frameCount() > 1) {
        int total = qMin(movie.frameCount(), maxFrames);
        for (int i = 0; i < total; ++i) {
            if (!movie.jumpToNextFrame()) break;
            if (i == 0 && movie.nextFrameDelay() > 10) {
                delayMs = static_cast<quint16>(qBound(20, movie.nextFrameDelay(), 1000));
            }
            QImage frameImg = movie.currentImage();
            if (!frameImg.isNull()) {
                frames.append(packHorizontal1Bit(ditherTo128x64(frameImg)));
            }
        }
    } else {
        QImage singleImg(localPath);
        if (!singleImg.isNull()) {
            frames.append(packHorizontal1Bit(ditherTo128x64(singleImg)));
            delayMs = 0;
        }
    }

    if (frames.isEmpty()) {
        qWarning() << "[KGIF] Failed to decode media:" << localPath;
        return {};
    }

    QByteArray kgif = buildKgifHeader(gifId, static_cast<quint8>(frames.size()), delayMs);
    for (const QByteArray &f : frames) {
        kgif.append(f);
    }
    qDebug() << "[KGIF] Encoded ID" << gifId << "| frames:" << frames.size() << "| bytes:" << kgif.size();
    return kgif;
}

QByteArray KgifEncoder::encodeUpiQr(const QString &upiId,
                                    const QString &payeeName,
                                    const QString &amount,
                                    const QString &note,
                                    quint16 gifId,
                                    bool wrapInKgifHeader) {
    QUrlQuery query;
    query.addQueryItem("pa", upiId.trimmed());
    if (!payeeName.trimmed().isEmpty()) query.addQueryItem("pn", payeeName.trimmed());
    if (!amount.trimmed().isEmpty())    query.addQueryItem("am", amount.trimmed());
    query.addQueryItem("cu", "INR");
    if (!note.trimmed().isEmpty())      query.addQueryItem("tn", note.trimmed());

    const QString upiUri = "upi://pay?" + query.toString(QUrl::FullyEncoded);

    // 1. Generate QR image via zxing-cpp v3.2.2 API
    auto barcode = ZXing::CreateBarcodeFromText(
        upiUri.toStdString(),
        ZXing::BarcodeFormat::QRCode
        );
    ZXing::WriterOptions wOpts;
    wOpts.scale(2);
    wOpts.addQuietZones(true);
    auto qrImg = ZXing::WriteBarcodeToImage(barcode, wOpts);

    // 2. Render 128x64 Monochrome OLED Canvas
    QImage canvas(128, 64, QImage::Format_Grayscale8);
    canvas.fill(Qt::black);

    QImage rawQr(qrImg.data(), qrImg.width(), qrImg.height(), qrImg.rowStride(), QImage::Format_Grayscale8);
    QImage scaledQr = rawQr.scaled(60, 60, Qt::KeepAspectRatio, Qt::FastTransformation);

    QPainter p(&canvas);
    p.fillRect(2, 2, 60, 60, Qt::white);
    p.drawImage(2 + (60 - scaledQr.width()) / 2, 2 + (60 - scaledQr.height()) / 2, scaledQr);

    // Draw crisp payment text on right half (x = 66..126)
    p.setPen(Qt::white);
    QFont f("Monospace", 7, QFont::Bold);
    f.setStyleStrategy(QFont::NoAntialias);
    p.setFont(f);
    p.drawText(66, 14, "SCAN UPI");

    QFont amtFont("Monospace", 10, QFont::Bold);
    amtFont.setStyleStrategy(QFont::NoAntialias);
    p.setFont(amtFont);
    p.drawText(66, 33, amount.trimmed().isEmpty() ? "ANY AMT" : ("Rs." + amount.trimmed()));

    QFont subFont("Monospace", 6);
    subFont.setStyleStrategy(QFont::NoAntialias);
    p.setFont(subFont);
    p.drawText(66, 48, upiId.left(12));
    if (!note.trimmed().isEmpty()) {
        p.drawText(66, 59, note.left(12));
    }
    p.end();

    QByteArray frameBytes = packHorizontal1Bit(canvas);
    if (!wrapInKgifHeader) {
        return frameBytes; // 1024 bytes for POST /qr/temp:1024
    }
    return buildKgifHeader(gifId, 1, 0) + frameBytes;
}

QByteArray KgifEncoder::encodeEmergencyCard(const QString &name,
                                            const QString &blood,
                                            const QString &phone,
                                            const QString &email,
                                            quint16 gifId) {
    QImage canvas(128, 64, QImage::Format_Grayscale8);
    canvas.fill(Qt::black);

    QPainter p(&canvas);
    QFont boldFont("Monospace", 8, QFont::Bold);
    boldFont.setStyleStrategy(QFont::NoAntialias);
    QFont regFont("Monospace", 7);
    regFont.setStyleStrategy(QFont::NoAntialias);

    // Inverted top banner
    p.fillRect(0, 0, 128, 14, Qt::white);
    p.setPen(Qt::black);
    p.setFont(boldFont);
    p.drawText(4, 11, "ICE • BLOOD: " + (blood.trimmed().isEmpty() ? "O+" : blood.trimmed()));

    p.setPen(Qt::white);
    p.setFont(boldFont);
    p.drawText(4, 28, name.left(19));

    p.setFont(regFont);
    p.drawText(4, 43, phone.left(20));
    p.drawText(4, 57, email.left(20));
    p.end();

    return buildKgifHeader(gifId, 1, 0) + packHorizontal1Bit(canvas);
}

QString KgifEncoder::renderUpiQrPreviewUri(const QString &upiId,
                                           const QString &payeeName,
                                           const QString &amount,
                                           const QString &note) {
    QUrlQuery query;
    query.addQueryItem("pa", upiId.trimmed().isEmpty() ? "upi@bank" : upiId.trimmed());
    if (!payeeName.trimmed().isEmpty()) query.addQueryItem("pn", payeeName.trimmed());
    if (!amount.trimmed().isEmpty())    query.addQueryItem("am", amount.trimmed());
    query.addQueryItem("cu", "INR");
    if (!note.trimmed().isEmpty())      query.addQueryItem("tn", note.trimmed());

    const QString upiUri = "upi://pay?" + query.toString(QUrl::FullyEncoded);

    auto barcode = ZXing::CreateBarcodeFromText(
        upiUri.toStdString(),
        ZXing::BarcodeFormat::QRCode
        );
    ZXing::WriterOptions wOpts;
    wOpts.scale(3);
    wOpts.addQuietZones(true);
    auto qrImg = ZXing::WriteBarcodeToImage(barcode, wOpts);

    QImage rawQr(qrImg.data(), qrImg.width(), qrImg.height(), qrImg.rowStride(), QImage::Format_Grayscale8);
    QByteArray pngBytes;
    QBuffer buf(&pngBytes);
    buf.open(QIODevice::WriteOnly);
    rawQr.save(&buf, "PNG");

    return "data:image/png;base64," + QString::fromLatin1(pngBytes.toBase64());
}
