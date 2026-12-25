#include <QGuiApplication>
#include <QQmlApplicationEngine>
#include <QQuickStyle>
#include <QPermission>

int main(int argc, char *argv[])
{
    QCoreApplication::setOrganizationName("2lu");
    QCoreApplication::setOrganizationDomain("2lu.local");
    QCoreApplication::setApplicationName("espKeyChain");

    QGuiApplication app(argc, argv);
    QQuickStyle::setStyle("Basic");

    // Request Android 12+ Bluetooth Scan & Connect runtime permission
    QBluetoothPermission btPermission;
    btPermission.setCommunicationModes(QBluetoothPermission::Access);
    if (app.checkPermission(btPermission) != Qt::PermissionStatus::Granted) {
        app.requestPermission(btPermission, [](const QPermission &perm) {
            qDebug() << "[BLE] Permission status:" << perm.status();
        });
    }

    QLocationPermission locPermission;
    locPermission.setAccuracy(QLocationPermission::Precise);
    locPermission.setAvailability(QLocationPermission::WhenInUse);
    if (app.checkPermission(locPermission) != Qt::PermissionStatus::Granted) {
        app.requestPermission(locPermission, [](const QPermission &perm) {
            qDebug() << "[GPS] Location permission status:" << perm.status();
        });
    }

    QCameraPermission camPermission;
    if (app.checkPermission(camPermission) != Qt::PermissionStatus::Granted) {
        app.requestPermission(camPermission, [](const QPermission &perm) {
            qDebug() << "[CAM] Camera permission status:" << perm.status();
        });
    }


    QQmlApplicationEngine engine;
    QObject::connect(
        &engine,
        &QQmlApplicationEngine::objectCreationFailed,
        &app,
        []() { QCoreApplication::exit(-1); },
        Qt::QueuedConnection);
    engine.loadFromModule("espKeyChain", "Main");

    return QGuiApplication::exec();
}
