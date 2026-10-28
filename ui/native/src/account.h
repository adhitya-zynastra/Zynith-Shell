#pragma once

#include <QDBusConnection>
#include <QObject>
#include <QString>
#include <QtQml/qqmlregistration.h>

class QDBusMessage;

// The signed-in account's own name and picture, as the system keeps them: AccountsService (the same record the
// login screen reads), changed through its D-Bus methods under polkit's "change your own user data". Nothing here
// runs as root or writes a system file itself; AccountsService does the writing, after polkit allows it.
//
// A change is reported done only once the service accepted it and reading the account back shows it; until then
// `busy` holds and `finished(operation, ok, message)` says how it ended. A change asked for while another is in
// flight waits, and only the latest one of each kind is sent. The username, UID, home and credentials are never
// touched (SetUserName and the rest are not called).
class Account : public QObject {
    Q_OBJECT
    QML_ELEMENT
    QML_SINGLETON

    // "loading", "ready", or "unavailable" (no AccountsService, or it does not know this user)
    Q_PROPERTY(QString state READ state NOTIFY stateChanged)
    Q_PROPERTY(bool available READ available NOTIFY stateChanged)
    Q_PROPERTY(QString unavailableReason READ unavailableReason NOTIFY stateChanged)
    Q_PROPERTY(QString userName READ userName NOTIFY accountChanged)
    Q_PROPERTY(QString realName READ realName NOTIFY accountChanged)
    Q_PROPERTY(QString iconFile READ iconFile NOTIFY accountChanged)
    // the picture for an Image: a file URL that changes whenever the picture does, so no cached copy lingers
    Q_PROPERTY(QString iconUrl READ iconUrl NOTIFY accountChanged)
    Q_PROPERTY(bool busy READ busy NOTIFY busyChanged)
    // the operation in flight: "name", "picture" or ""
    Q_PROPERTY(QString pending READ pending NOTIFY busyChanged)

public:
    explicit Account(QObject* parent = nullptr);

    QString state() const { return m_state; }
    bool available() const { return m_state == QLatin1String("ready"); }
    QString unavailableReason() const { return m_unavailableReason; }
    QString userName() const { return m_userName; }
    QString realName() const { return m_realName; }
    QString iconFile() const { return m_iconFile; }
    QString iconUrl() const;
    bool busy() const { return !m_inFlight.isEmpty(); }
    QString pending() const { return m_inFlight; }

    // "" when the name can be the account's full name, or why not
    Q_INVOKABLE QString checkName(const QString& name) const;
    // "" when the file can be the account's picture, or why not (reads its header only)
    Q_INVOKABLE QString checkImage(const QString& path) const;
    // the square picture sent to the service: decoded, cropped to the centre, scaled, re-encoded (so only pixels
    // reach the system, never the original file's metadata). Empty with `error` set when it cannot be made.
    static QByteArray prepareImage(const QString& path, QString* error);

    // each returns "" when the change was sent (or queued), or why it was refused before sending
    Q_INVOKABLE QString setRealName(const QString& name);
    Q_INVOKABLE QString setPicture(const QString& path);
    Q_INVOKABLE QString removePicture();
    Q_INVOKABLE void refresh();

    // the largest file accepted, and the side of the square picture sent to the service
    static constexpr qint64 kMaxSourceBytes = 32 * 1024 * 1024;
    static constexpr int kMaxSourceSide = 12000;
    static constexpr int kPictureSide = 512;
    // AccountsService refuses icons over 1 MiB
    static constexpr qint64 kServiceMaxBytes = 1024 * 1024;

signals:
    void stateChanged();
    void accountChanged();
    void busyChanged();
    // operation: "name" | "picture"; message: what happened, in words for a person
    void finished(const QString& operation, bool ok, const QString& message);

private slots:
    void onPropertiesChanged(const QString& interface, const QVariantMap& changed, const QStringList& invalidated);
    void onUserChanged();

private:
    struct Request {
        QString operation;
        QString argument;   // the name, or the chosen picture's path ("" removes the picture)
    };

    QDBusConnection bus() const;
    void findUser();
    // reads the account; with an operation, also confirms that change is what the account now shows
    void readBack(const QString& operation = QString(), const QString& expected = QString());
    void apply(const QVariantMap& props);
    void setUnavailable(const QString& reason);
    void enqueue(const Request& request);
    void sendNext();
    void call(const QString& operation, const QString& method, const QString& argument, const QString& expected);
    void finish(const QString& operation, bool ok, const QString& message);
    void dropPrepared();
    static QString describe(const QString& errorName, const QString& errorMessage);

    QString m_state = QStringLiteral("loading");
    QString m_unavailableReason;
    QString m_userPath;
    QString m_userName;
    QString m_realName;
    QString m_iconFile;
    QString m_iconSignature;   // size and time of the picture file: a change of either reloads it
    int m_iconRevision = 0;
    QString m_inFlight;
    Request m_queuedName;
    Request m_queuedPicture;
    bool m_hasQueuedName = false;
    bool m_hasQueuedPicture = false;
    QString m_preparedPath;
};
