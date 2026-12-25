#include "qrscanner.h"
#include <QImage>
#include <QtConcurrent>
#include "ReadBarcode.h"

QrScanner::QrScanner(QObject *parent) : QObject(parent) {}

void QrScanner::setVideoSink(QVideoSink *sink) {
    if (m_sink == sink) return;
    if (m_sink) disconnect(m_sink, nullptr, this, nullptr);

    m_sink = sink;
    if (m_sink) {
        connect(m_sink, &QVideoSink::videoFrameChanged,
                this, &QrScanner::onVideoFrameChanged);
    }
    emit videoSinkChanged();
}

void QrScanner::setActive(bool active) {
    if (m_active.load() == active) return;
    m_active.store(active);
    emit activeChanged();
}

void QrScanner::onVideoFrameChanged(const QVideoFrame &frame) {
    // Drop frame immediately if inactive, already decoding, or skipping frames
    if (!m_active.load() || m_busy.load() || !frame.isValid()) return;
    if (++m_frameSkip % 6 != 0) return;

    m_busy.store(true);
    QVideoFrame frameCopy = frame;

    // Run YUV->Grayscale conversion + downscale + ZXing completely off the UI thread
    (void)QtConcurrent::run([this, frameCopy]() mutable {
        QImage img = frameCopy.toImage();
        if (!img.isNull()) {
            // Downscale to 480px wide (~20x faster decode, plenty sharp for Wi-Fi QR)
            if (img.width() > 480) {
                img = img.scaledToWidth(480, Qt::FastTransformation);
            }
            img = img.convertToFormat(QImage::Format_Grayscale8);

            ZXing::ImageView view(img.constBits(), img.width(), img.height(), ZXing::ImageFormat::Lum);
            ZXing::ReaderOptions opts;
            opts.setFormats(ZXing::BarcodeFormat::QRCode);
            opts.setTryHarder(false);

            auto result = ZXing::ReadBarcode(view, opts);
            if (result.isValid() && m_active.load()) {
                m_active.store(false);
                const QString decoded = QString::fromStdString(result.text());
                QMetaObject::invokeMethod(this, [this, decoded]() {
                    emit activeChanged();
                    emit qrDecoded(decoded);
                }, Qt::QueuedConnection);
            }
        }
        m_busy.store(false);
    });
}
