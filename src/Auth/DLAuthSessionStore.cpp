#include "DLAuthSessionStore.h"

#include "DLCredentialVault.h"

#include <QCryptographicHash>
#include <QDir>
#include <QFile>
#include <QFileInfo>
#include <QJsonDocument>
#include <QJsonObject>
#include <QSaveFile>
#include <QLockFile>
#include <utility>

namespace {
QString credentialKey(const QString& path, const QString& userId)
{
#if defined(Q_OS_ANDROID) || defined(Q_OS_IOS)
    // Mobile app container prefixes may change across app updates.
    const QString profile = QFileInfo(path).fileName();
#else
    const QString profile = QFileInfo(path).absoluteFilePath();
#endif
    return QString::fromLatin1(QCryptographicHash::hash(
        profile.toUtf8() + '\0' + userId.toUtf8(), QCryptographicHash::Sha256).toHex());
}

QString dateToString(const QDateTime& value)
{
    return value.toUTC().toString(Qt::ISODateWithMs);
}

QDateTime dateFromString(const QString& value)
{
    return QDateTime::fromString(value, Qt::ISODateWithMs).toUTC();
}
}

DLAuthSessionStore::DLAuthSessionStore(QString storagePath)
    : m_storagePath(std::move(storagePath))
{
}

QString DLAuthSessionStore::storagePath() const
{
    return m_storagePath;
}

QString DLAuthSessionStore::lastError() const
{
    return m_lastError;
}

std::optional<DLAuthSession> DLAuthSessionStore::load() const
{
    setLastError(QString());

    if (!QFileInfo::exists(m_storagePath)) {
        return std::nullopt;
    }
    QLockFile lock(m_storagePath + QStringLiteral(".lock"));
    if (!lock.tryLock(100)) {
        setLastError(QStringLiteral("Saved authentication session is busy."));
        return std::nullopt;
    }
    return loadLocked();
}

std::optional<DLAuthSession> DLAuthSessionStore::loadLocked() const
{
    QFile file(m_storagePath);
    if (!file.exists()) {
        return std::nullopt;
    }

    if (!file.open(QIODevice::ReadOnly)) {
        setLastError(QStringLiteral("Could not read saved authentication session."));
        return std::nullopt;
    }

    QJsonParseError parseError;
    const QJsonDocument document = QJsonDocument::fromJson(file.readAll(), &parseError);
    if (parseError.error != QJsonParseError::NoError || !document.isObject()) {
        setLastError(QStringLiteral("Saved authentication session is invalid."));
        return std::nullopt;
    }

    const QJsonObject object = document.object();
    DLAuthSession session;
    session.userId = object.value(QStringLiteral("userId")).toString();
    session.email = object.value(QStringLiteral("email")).toString();
    session.accountDisplayName = object.value(QStringLiteral("accountDisplayName")).toString();
    session.sessionToken = object.value(QStringLiteral("sessionToken")).toString();
    session.tokenType = object.value(QStringLiteral("tokenType")).toString(QStringLiteral("Bearer"));
    session.deviceId = object.value(QStringLiteral("deviceId")).toString();
    session.deviceDisplayName = object.value(QStringLiteral("deviceDisplayName")).toString();
    session.lastAuthenticatedAtUtc = dateFromString(object.value(QStringLiteral("lastAuthenticatedAtUtc")).toString());
    session.priorSuccessfulAuthentication =
        object.value(QStringLiteral("priorSuccessfulAuthentication")).toBool(false);

    if (!session.allowsOfflineFreeCore()) {
        setLastError(QStringLiteral("Saved authentication session does not contain prior successful authentication."));
        return std::nullopt;
    }

    if (!session.sessionToken.isEmpty()) {
        // Commit the vault entry before replacing legacy JSON. Retrying after
        // interruption uses the same key and never consumes the only copy.
        if (!writeSession(session)) {
            session.sessionToken.clear();
        }
    } else if (object.value(QStringLiteral("credentialStored")).toBool()) {
        session.sessionToken = DLCredentialVault::read(credentialKey(m_storagePath, session.userId));
        if (session.sessionToken.isEmpty()) {
            setLastError(QStringLiteral("Could not read the saved credential from secure storage."));
        }
    }

    return session;
}

bool DLAuthSessionStore::saveSuccessfulSession(const DLAuthSession& session)
{
    DLAuthSession sessionToSave = session;
    sessionToSave.priorSuccessfulAuthentication = true;
    sessionToSave.tokenType = sessionToSave.tokenType.trimmed().isEmpty()
        ? QStringLiteral("Bearer")
        : sessionToSave.tokenType.trimmed();

    if (!sessionToSave.hasSessionCredentials()) {
        setLastError(QStringLiteral("Authentication session requires a user id and session token."));
        return false;
    }

    if (!sessionToSave.lastAuthenticatedAtUtc.isValid()) {
        sessionToSave.lastAuthenticatedAtUtc = QDateTime::currentDateTimeUtc();
    }

    if (!QDir().mkpath(QFileInfo(m_storagePath).absolutePath())) {
        setLastError(QStringLiteral("Could not create authentication session directory."));
        return false;
    }
    QLockFile lock(m_storagePath + QStringLiteral(".lock"));
    if (!lock.tryLock(100)) {
        setLastError(QStringLiteral("Saved authentication session is busy."));
        return false;
    }
    return writeSession(sessionToSave);
}

bool DLAuthSessionStore::clearSessionCredentialsPreservingOfflineAccess()
{
    setLastError({});
    if (!QFileInfo::exists(m_storagePath))
        return true;
    QLockFile lock(m_storagePath + QStringLiteral(".lock"));
    if (!lock.tryLock(100)) {
        setLastError(QStringLiteral("Saved authentication session is busy."));
        return false;
    }
    const std::optional<DLAuthSession> current = loadLocked();
    if (!m_lastError.isEmpty()) {
        return false;
    }
    if (!current.has_value()) {
        return true;
    }

    DLAuthSession session = current.value();
    session.sessionToken.clear();
    session.tokenType = QStringLiteral("Bearer");
    session.priorSuccessfulAuthentication = true;
    return writeSession(session);
}

bool DLAuthSessionStore::clearAll()
{
    setLastError(QString());

    QFile file(m_storagePath);
    if (!file.exists()) {
        return true;
    }

    QLockFile lock(m_storagePath + QStringLiteral(".lock"));
    if (!lock.tryLock(100)) {
        setLastError(QStringLiteral("Saved authentication session is busy."));
        return false;
    }
    const auto current = loadLocked();
    if (!current
        || !DLCredentialVault::remove(credentialKey(m_storagePath, current->userId))) {
        setLastError(QStringLiteral("Could not clear the saved credential from secure storage."));
        return false;
    }
    if (!file.remove()) {
        setLastError(QStringLiteral("Could not clear saved authentication session."));
        return false;
    }

    setLastError({});
    return true;
}

bool DLAuthSessionStore::writeSession(const DLAuthSession& session) const
{
    setLastError(QString());

    QJsonObject object;
    object.insert(QStringLiteral("userId"), session.userId);
    object.insert(QStringLiteral("email"), session.email);
    object.insert(QStringLiteral("accountDisplayName"), session.accountDisplayName);
    object.insert(QStringLiteral("credentialStored"), !session.sessionToken.isEmpty());
    object.insert(QStringLiteral("tokenType"), session.tokenType);
    object.insert(QStringLiteral("deviceId"), session.deviceId);
    object.insert(QStringLiteral("deviceDisplayName"), session.deviceDisplayName);
    object.insert(QStringLiteral("lastAuthenticatedAtUtc"), dateToString(session.lastAuthenticatedAtUtc));
    object.insert(QStringLiteral("priorSuccessfulAuthentication"), session.priorSuccessfulAuthentication);

    QSaveFile file(m_storagePath);
    if (!file.open(QIODevice::WriteOnly)) {
        setLastError(QStringLiteral("Could not write authentication session."));
        return false;
    }

    const QByteArray metadata = QJsonDocument(object).toJson(QJsonDocument::Compact);
    if (file.write(metadata) != metadata.size()) {
        setLastError(QStringLiteral("Could not write saved session metadata."));
        return false;
    }
    const QString key = credentialKey(m_storagePath, session.userId);
    const bool stored = session.sessionToken.isEmpty()
        ? DLCredentialVault::remove(key)
        : DLCredentialVault::store(key, session.sessionToken);
    if (!stored) {
        setLastError(QStringLiteral("Could not update secure credential storage."));
        return false;
    }
    if (!file.commit()) {
        setLastError(QStringLiteral("Could not commit authentication session."));
        return false;
    }

    return true;
}

void DLAuthSessionStore::setLastError(const QString& error) const
{
    m_lastError = error;
}
