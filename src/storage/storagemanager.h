#pragma once

#include <QObject>
#include <QUrl>
#include <QByteArray>
#include <QString>
#include <QQmlEngine>
#include <QSettings>

class StorageManager : public QObject {
    Q_OBJECT
    QML_ELEMENT
    QML_SINGLETON

    Q_PROPERTY(bool hasValidFolder READ hasValidFolder NOTIFY folderChanged)
    Q_PROPERTY(QString folderUri READ folderUri NOTIFY folderChanged)

public:
    explicit StorageManager(QObject *parent = nullptr);

    bool hasValidFolder() const { return m_hasValidFolder; }
    QString folderUri() const { return m_folderUri; }

    // Folder setup & verification
    Q_INVOKABLE bool setBackupFolder(const QUrl &folderUrl);

    // Pure generic file operations inside the chosen folder
    Q_INVOKABLE bool writeFile(const QString &fileName, const QByteArray &data);
    Q_INVOKABLE bool writeTextFile(const QString &fileName, const QString &text);
    Q_INVOKABLE QByteArray readFile(const QString &fileName) const;
    Q_INVOKABLE QString readTextFile(const QString &fileName) const;
    Q_INVOKABLE bool removeFile(const QString &fileName);
    Q_INVOKABLE bool fileExists(const QString &fileName) const;

signals:
    void folderChanged();

private:
    QString m_folderUri;
    bool m_hasValidFolder = false;

    // QString privateConfigFilePath() const;
    // void loadPrivateConfig();
    // void savePrivateConfig() const;
    bool verifyFolderAccess(const QString &uriOrPath) const;
    QString childPath(const QString &fileName) const;

#ifdef Q_OS_ANDROID
    void takeAndroidPersistablePermission(const QUrl &uri);
#endif
};
