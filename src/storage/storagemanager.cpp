#include "storagemanager.h"
#include <QStandardPaths>
#include <QDir>
#include <QFile>
#include <QJsonDocument>
#include <QJsonObject>
#include <QDebug>

#ifdef Q_OS_ANDROID
#include <QJniObject>
#include <QCoreApplication>
#endif

StorageManager::StorageManager(QObject *parent) : QObject(parent) {
    QSettings prefs;
    const QString saved = prefs.value("storage/backupFolderUri").toString();

    if (!saved.isEmpty() && verifyFolderAccess(saved)) {
        m_folderUri = saved;
        m_hasValidFolder = true;
    } else {
        prefs.remove("storage/backupFolderUri");
        m_hasValidFolder = false;
    }
}

bool StorageManager::verifyFolderAccess(const QString &uriOrPath) const {
    const QString probePath = uriOrPath.endsWith('/')
                                  ? (uriOrPath + ".2lu_probe")
                                  : (uriOrPath + "/.2lu_probe");
    QFile probe(probePath);
    if (!probe.open(QIODevice::WriteOnly | QIODevice::Truncate)) {
        qWarning() << "[Storage] Folder missing or permission lost:" << uriOrPath;
        return false;
    }
    probe.write("ok");
    probe.close();
    probe.remove();
    return true;
}

#ifdef Q_OS_ANDROID
void StorageManager::takeAndroidPersistablePermission(const QUrl &uri) {
    QJniObject context = QNativeInterface::QAndroidApplication::context();
    if (!context.isValid()) return;

    QJniObject resolver = context.callObjectMethod(
        "getContentResolver", "()Landroid/content/ContentResolver;");
    QJniObject jUriStr = QJniObject::fromString(uri.toString());
    QJniObject androidUri = QJniObject::callStaticObjectMethod(
        "android/net/Uri", "parse", "(Ljava/lang/String;)Landroid/net/Uri;",
        jUriStr.object<jstring>());

    resolver.callMethod<void>(
        "takePersistableUriPermission", "(Landroid/net/Uri;I)V",
        androidUri.object(), jint(3));
}
#endif

bool StorageManager::setBackupFolder(const QUrl &folderUrl) {
    if (!folderUrl.isValid()) return false;

#ifdef Q_OS_ANDROID
    takeAndroidPersistablePermission(folderUrl);
#endif

    const QString normalized = folderUrl.isLocalFile()
                                   ? folderUrl.toLocalFile()
                                   : folderUrl.toString();

    if (!verifyFolderAccess(normalized)) {
        m_hasValidFolder = false;
        emit folderChanged();
        return false;
    }

    m_folderUri = normalized;
    m_hasValidFolder = true;
    QSettings().setValue("storage/backupFolderUri", m_folderUri);
    emit folderChanged();
    return true;
}

QString StorageManager::childPath(const QString &fileName) const {
    return m_folderUri.endsWith('/') ? (m_folderUri + fileName)
                                     : (m_folderUri + "/" + fileName);
}

bool StorageManager::writeFile(const QString &fileName, const QByteArray &data) {
    if (!m_hasValidFolder) return false;
    QFile file(childPath(fileName));
    if (!file.open(QIODevice::WriteOnly | QIODevice::Truncate)) return false;
    file.write(data);
    return true;
}

bool StorageManager::writeTextFile(const QString &fileName, const QString &text) {
    return writeFile(fileName, text.toUtf8());
}

QByteArray StorageManager::readFile(const QString &fileName) const {
    if (!m_hasValidFolder) return {};
    QFile file(childPath(fileName));
    if (!file.open(QIODevice::ReadOnly)) return {};
    return file.readAll();
}

QString StorageManager::readTextFile(const QString &fileName) const {
    return QString::fromUtf8(readFile(fileName));
}

bool StorageManager::removeFile(const QString &fileName) {
    if (!m_hasValidFolder) return false;
    return QFile::remove(childPath(fileName));
}

bool StorageManager::fileExists(const QString &fileName) const {
    if (!m_hasValidFolder) return false;
    return QFile::exists(childPath(fileName));
}
