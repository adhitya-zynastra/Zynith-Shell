#include "account.h"

#include <QBuffer>
#include <QCryptographicHash>
#include <QDBusMessage>
#include <QDBusObjectPath>
#include <QDBusPendingCallWatcher>
#include <QDBusPendingReply>
#include <QDateTime>
#include <QDir>
#include <QFile>
#include <QFileInfo>
#include <QImage>
#include <QImageReader>
#include <QPointer>
#include <QStandardPaths>
#include <QTemporaryFile>
#include <QThreadPool>
#include <QUrl>

#include <unistd.h>

namespace {

const QString kService = QStringLiteral("org.freedesktop.Accounts");
const QString kManagerPath = QStringLiteral("/org/freedesktop/Accounts");
const QString kManagerInterface = QStringLiteral("org.freedesktop.Accounts");
const QString kUserInterface = QStringLiteral("org.freedesktop.Accounts.User");
const QString kPropertiesInterface = QStringLiteral("org.freedesktop.DBus.Properties");

// a polkit dialog may wait on a person: the call is given that long
constexpr int kCallTimeoutMs = 5 * 60 * 1000;

const QList<QByteArray> kFormats = {"png", "jpeg", "jpg", "webp", "bmp", "gif", "tif", "tiff", "avif"};

QString localPath(const QString& path) {
    return path.startsWith(QLatin1String("file:")) ? QUrl(path).toLocalFile() : path;
}

QByteArray digest(const QString& path) {
    QFile f(path);
    if (!f.open(QIODevice::ReadOnly))
        return {};
    QCryptographicHash hash(QCryptographicHash::Sha256);
    hash.addData(&f);
    return hash.result();
}

} // namespace

Account::Account(QObject* parent)
    : QObject(parent) {
    findUser();
}

// the test suite points this at a stand-in service on its own session bus; everywhere else it is the system's
QDBusConnection Account::bus() const {
    return qEnvironmentVariable("ZYNITH_ACCOUNTS_BUS") == QLatin1String("session") ? QDBusConnection::sessionBus()
                                                                                    : QDBusConnection::systemBus();
}

QString Account::iconUrl() const {
    if (m_iconFile.isEmpty() || !QFileInfo(m_iconFile).isFile())
        return {};
    // the query never reaches the file; it only makes the URL new, so the image cache cannot hold the old picture
    QUrl url = QUrl::fromLocalFile(m_iconFile);
    url.setQuery(QStringLiteral("r=%1").arg(m_iconRevision));
    return url.toString();
}

void Account::findUser() {
    if (!bus().isConnected()) {
        setUnavailable(QStringLiteral("The system message bus is not reachable."));
        return;
    }
    QDBusMessage message = QDBusMessage::createMethodCall(kService, kManagerPath, kManagerInterface,
                                                          QStringLiteral("FindUserById"));
    message.setArguments({qint64(::getuid())});
    auto* watcher = new QDBusPendingCallWatcher(bus().asyncCall(message), this);
    connect(watcher, &QDBusPendingCallWatcher::finished, this, [this](QDBusPendingCallWatcher* w) {
        w->deleteLater();
        QDBusPendingReply<QDBusObjectPath> reply = *w;
        if (reply.isError()) {
            setUnavailable(describe(reply.error().name(), reply.error().message()));
            return;
        }
        if (!m_userPath.isEmpty()) {
            bus().disconnect(kService, m_userPath, kPropertiesInterface, QStringLiteral("PropertiesChanged"), this,
                             SLOT(onPropertiesChanged(QString, QVariantMap, QStringList)));
            bus().disconnect(kService, m_userPath, kUserInterface, QStringLiteral("Changed"), this,
                             SLOT(onUserChanged()));
        }
        m_userPath = reply.value().path();
        bus().connect(kService, m_userPath, kPropertiesInterface, QStringLiteral("PropertiesChanged"), this,
                      SLOT(onPropertiesChanged(QString, QVariantMap, QStringList)));
        bus().connect(kService, m_userPath, kUserInterface, QStringLiteral("Changed"), this, SLOT(onUserChanged()));
        readBack();
    });
}

void Account::refresh() {
    if (m_userPath.isEmpty())
        findUser();
    else
        readBack();
}

void Account::onPropertiesChanged(const QString& interface, const QVariantMap&, const QStringList&) {
    if (interface == kUserInterface)
        readBack();
}

void Account::onUserChanged() { readBack(); }

void Account::readBack(const QString& operation, const QString& expected) {
    QDBusMessage message =
        QDBusMessage::createMethodCall(kService, m_userPath, kPropertiesInterface, QStringLiteral("GetAll"));
    message.setArguments({kUserInterface});
    auto* watcher = new QDBusPendingCallWatcher(bus().asyncCall(message), this);
    connect(watcher, &QDBusPendingCallWatcher::finished, this, [this, operation, expected](QDBusPendingCallWatcher* w) {
        w->deleteLater();
        QDBusPendingReply<QVariantMap> reply = *w;
        if (reply.isError()) {
            if (operation.isEmpty())
                setUnavailable(describe(reply.error().name(), reply.error().message()));
            else
                finish(operation, false, QStringLiteral("The change was sent, but the account could not be read back: ") +
                                             describe(reply.error().name(), reply.error().message()));
            return;
        }
        const QVariantMap props = reply.value();
        // the account must be this session's own (a stand-in or a mix-up never gets written to)
        if (props.value(QStringLiteral("Uid")).toULongLong() != ::getuid()) {
            setUnavailable(QStringLiteral("The account service answered for a different user."));
            return;
        }
        apply(props);
        if (operation == QLatin1String("name")) {
            if (m_realName == expected)
                finish(operation, true, QStringLiteral("Saved to your account."));
            else
                finish(operation, false, QStringLiteral("The account service accepted the name, but your account still reads “%1”.").arg(m_realName));
        } else if (operation == QLatin1String("picture")) {
            if (expected.isEmpty()) {
                if (iconUrl().isEmpty())
                    finish(operation, true, QStringLiteral("Your account has no picture now."));
                else
                    finish(operation, false, QStringLiteral("The account service kept the picture."));
            } else if (!m_iconFile.isEmpty() && digest(m_iconFile) == QByteArray::fromHex(expected.toLatin1())) {
                finish(operation, true, QStringLiteral("Saved to your account."));
            } else {
                finish(operation, false, QStringLiteral("The account service accepted the picture, but your account does not show it."));
            }
        }
    });
}

void Account::apply(const QVariantMap& props) {
    const QString userName = props.value(QStringLiteral("UserName")).toString();
    const QString realName = props.value(QStringLiteral("RealName")).toString();
    const QString iconFile = props.value(QStringLiteral("IconFile")).toString();
    const QFileInfo icon(iconFile);
    const QString signature = icon.isFile() ? QStringLiteral("%1:%2:%3").arg(iconFile).arg(icon.size()).arg(
                                                  icon.lastModified().toMSecsSinceEpoch())
                                            : QString();
    const bool changed = userName != m_userName || realName != m_realName || iconFile != m_iconFile ||
                         signature != m_iconSignature;
    m_userName = userName;
    m_realName = realName;
    m_iconFile = iconFile;
    if (signature != m_iconSignature) {
        m_iconSignature = signature;
        ++m_iconRevision;
    }
    if (m_state != QLatin1String("ready")) {
        m_state = QStringLiteral("ready");
        m_unavailableReason.clear();
        emit stateChanged();
    }
    if (changed)
        emit accountChanged();
}

void Account::setUnavailable(const QString& reason) {
    if (m_state == QLatin1String("unavailable") && m_unavailableReason == reason)
        return;
    m_state = QStringLiteral("unavailable");
    m_unavailableReason = reason;
    emit stateChanged();
}

QString Account::checkName(const QString& name) const {
    const QString n = name.trimmed();
    if (n.isEmpty())
        return QStringLiteral("Enter a name.");
    if (n.size() > 255)
        return QStringLiteral("That name is too long (255 characters at most).");
    // the full name is a field of /etc/passwd: ':' ends the field and ',' starts the next one inside it
    for (const QChar c : n) {
        if (c == u':' || c == u',')
            return QStringLiteral("A name can't contain “:” or “,”.");
        if (c.category() == QChar::Other_Control || c == QChar::LineSeparator || c == QChar::ParagraphSeparator)
            return QStringLiteral("A name can't contain line breaks or control characters.");
    }
    return {};
}

QString Account::checkImage(const QString& path) const {
    const QString file = localPath(path);
    if (file.isEmpty())
        return QStringLiteral("Choose a picture.");
    const QFileInfo info(file);
    if (!info.exists())
        return QStringLiteral("That file does not exist.");
    if (!info.isFile())
        return QStringLiteral("That is not a file.");
    if (!info.isReadable())
        return QStringLiteral("That file can't be read.");
    if (info.size() == 0)
        return QStringLiteral("That file is empty.");
    if (info.size() > kMaxSourceBytes)
        return QStringLiteral("That file is too large (32 MB at most).");
    QImageReader reader(file);
    reader.setDecideFormatFromContent(true);
    if (!reader.canRead() || !kFormats.contains(reader.format()))
        return QStringLiteral("That is not a picture Zynith can use (PNG, JPEG, WebP, GIF, BMP, TIFF or AVIF).");
    const QSize size = reader.size();
    if (size.isValid() && (size.width() > kMaxSourceSide || size.height() > kMaxSourceSide))
        return QStringLiteral("That picture is too large (%1 pixels a side at most).").arg(kMaxSourceSide);
    if (size.isValid() && (size.width() < 32 || size.height() < 32))
        return QStringLiteral("That picture is too small (32 pixels a side at least).");
    return {};
}

QByteArray Account::prepareImage(const QString& path, QString* error) {
    QImageReader reader(localPath(path));
    reader.setDecideFormatFromContent(true);
    reader.setAutoTransform(true);
    const QSize size = reader.size();
    if (size.isValid()) {
        // decode no larger than needed: the reader scales while decoding where the format allows it
        const int side = std::min(size.width(), size.height());
        if (side > kPictureSide * 2)
            reader.setScaledSize(size * (double(kPictureSide * 2) / side));
    }
    QImage image = reader.read();
    if (image.isNull()) {
        *error = QStringLiteral("The picture could not be read: ") + reader.errorString();
        return {};
    }
    const int side = std::min(image.width(), image.height());
    image = image.copy((image.width() - side) / 2, (image.height() - side) / 2, side, side)
                .scaled(kPictureSide, kPictureSide, Qt::IgnoreAspectRatio, Qt::SmoothTransformation)
                .convertToFormat(QImage::Format_ARGB32);
    // PNG keeps it exact; a photo that would not fit the service's limit as PNG goes as a high-quality JPEG
    for (const char* format : {"png", "jpeg"}) {
        QByteArray bytes;
        QBuffer buffer(&bytes);
        buffer.open(QIODevice::WriteOnly);
        const QImage out = qstrcmp(format, "jpeg") == 0 ? image.convertToFormat(QImage::Format_RGB32) : image;
        if (out.save(&buffer, format, qstrcmp(format, "jpeg") == 0 ? 92 : -1) && bytes.size() <= kServiceMaxBytes)
            return bytes;
    }
    *error = QStringLiteral("The picture could not be made small enough for your account.");
    return {};
}

QString Account::setRealName(const QString& name) {
    if (!available())
        return m_unavailableReason.isEmpty() ? QStringLiteral("Your account is not loaded yet.") : m_unavailableReason;
    const QString problem = checkName(name);
    if (!problem.isEmpty())
        return problem;
    enqueue({QStringLiteral("name"), name.trimmed()});
    return {};
}

QString Account::setPicture(const QString& path) {
    if (!available())
        return m_unavailableReason.isEmpty() ? QStringLiteral("Your account is not loaded yet.") : m_unavailableReason;
    const QString problem = checkImage(path);
    if (!problem.isEmpty())
        return problem;
    enqueue({QStringLiteral("picture"), localPath(path)});
    return {};
}

QString Account::removePicture() {
    if (!available())
        return m_unavailableReason.isEmpty() ? QStringLiteral("Your account is not loaded yet.") : m_unavailableReason;
    enqueue({QStringLiteral("picture"), QString()});
    return {};
}

// one change in flight; while it is, only the latest of each kind waits
void Account::enqueue(const Request& request) {
    if (request.operation == QLatin1String("name")) {
        m_queuedName = request;
        m_hasQueuedName = true;
    } else {
        m_queuedPicture = request;
        m_hasQueuedPicture = true;
    }
    if (m_inFlight.isEmpty())
        sendNext();
}

void Account::sendNext() {
    if (!m_inFlight.isEmpty())
        return;
    if (m_hasQueuedName) {
        m_hasQueuedName = false;
        const QString name = m_queuedName.argument;
        m_inFlight = QStringLiteral("name");
        emit busyChanged();
        call(m_inFlight, QStringLiteral("SetRealName"), name, name);
        return;
    }
    if (!m_hasQueuedPicture)
        return;
    m_hasQueuedPicture = false;
    const QString source = m_queuedPicture.argument;
    m_inFlight = QStringLiteral("picture");
    emit busyChanged();
    if (source.isEmpty()) {
        call(m_inFlight, QStringLiteral("SetIconFile"), QString(), QString());
        return;
    }
    // decoding a large photo takes a moment: off the UI thread
    QPointer<Account> self(this);
    QThreadPool::globalInstance()->start([self, source] {
        QString error;
        const QByteArray bytes = prepareImage(source, &error);
        if (!self)
            return;
        QMetaObject::invokeMethod(self, [self, bytes, error] {
            if (!self)
                return;
            if (bytes.isEmpty()) {
                self->finish(QStringLiteral("picture"), false, error);
                return;
            }
            // a private file the service copies from as this user (it reads it with this user's rights, never root's)
            const QString cache = QStandardPaths::writableLocation(QStandardPaths::GenericCacheLocation);
            const QString dir = (cache.isEmpty() ? QDir::homePath() + QStringLiteral("/.cache") : cache) +
                                QStringLiteral("/zynith");
            QDir().mkpath(dir);
            QTemporaryFile file(dir + QStringLiteral("/account-picture-XXXXXX"));
            file.setAutoRemove(false);
            if (!file.open() || file.write(bytes) != bytes.size() || !file.flush()) {
                file.remove();
                self->finish(QStringLiteral("picture"), false, QStringLiteral("The picture could not be prepared: ") +
                                                              file.errorString());
                return;
            }
            file.close();
            self->m_preparedPath = file.fileName();
            const QString hash = QString::fromLatin1(QCryptographicHash::hash(bytes, QCryptographicHash::Sha256).toHex());
            self->call(QStringLiteral("picture"), QStringLiteral("SetIconFile"), self->m_preparedPath, hash);
        });
    });
}

void Account::call(const QString& operation, const QString& method, const QString& argument, const QString& expected) {
    QDBusMessage message = QDBusMessage::createMethodCall(kService, m_userPath, kUserInterface, method);
    message.setArguments({argument});
    // polkit may ask the person (an administrator's rules can require it): its agent shows the dialog
    message.setInteractiveAuthorizationAllowed(true);
    auto* watcher = new QDBusPendingCallWatcher(bus().asyncCall(message, kCallTimeoutMs), this);
    connect(watcher, &QDBusPendingCallWatcher::finished, this, [this, operation, expected](QDBusPendingCallWatcher* w) {
        w->deleteLater();
        if (w->isError()) {
            finish(operation, false, describe(w->error().name(), w->error().message()));
            return;
        }
        readBack(operation, expected);
    });
}

void Account::finish(const QString& operation, bool ok, const QString& message) {
    if (operation == QLatin1String("picture"))
        dropPrepared();
    m_inFlight.clear();
    emit finished(operation, ok, message);
    sendNext();
    if (m_inFlight.isEmpty())
        emit busyChanged();
}

void Account::dropPrepared() {
    if (!m_preparedPath.isEmpty())
        QFile::remove(m_preparedPath);
    m_preparedPath.clear();
}

QString Account::describe(const QString& name, const QString& message) {
    if (name.endsWith(QLatin1String(".PermissionDenied")) || name.endsWith(QLatin1String(".AccessDenied")) ||
        name.endsWith(QLatin1String(".NotAuthorized")) || name.endsWith(QLatin1String(".InteractiveAuthorizationRequired")))
        return QStringLiteral("Not allowed: the system did not authorize this change, or it was cancelled.");
    if (name == QLatin1String("org.freedesktop.DBus.Error.ServiceUnknown") ||
        name == QLatin1String("org.freedesktop.DBus.Error.NameHasNoOwner") ||
        name == QLatin1String("org.freedesktop.DBus.Error.Spawn.ServiceNotFound"))
        return QStringLiteral("Your system's account service (AccountsService) is not available.");
    if (name == QLatin1String("org.freedesktop.DBus.Error.NoReply") ||
        name == QLatin1String("org.freedesktop.DBus.Error.Timeout"))
        return QStringLiteral("The account service did not answer in time.");
    if (name.endsWith(QLatin1String(".UserDoesNotExist")))
        return QStringLiteral("The account service does not know this account.");
    return QStringLiteral("The account service refused: ") + (message.isEmpty() ? name : message);
}
