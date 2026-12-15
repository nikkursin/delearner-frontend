#include "DLClientAuthService.h"

#include <QByteArray>
#include <QJsonDocument>
#include <QJsonObject>
#include <QNetworkAccessManager>
#include <QNetworkReply>
#include <QNetworkRequest>
#include <QSysInfo>
#include <QUrl>
#include <QtGlobal>
#include <QUuid>
#include <utility>

#include "Logging/DLLogging.h"
#include "Auth/DLApiOrigin.h"

namespace {
QString normalizedUuid(const QString& value)
{
    const QUuid uuid(value.trimmed());
    return uuid.isNull() ? QString() : uuid.toString(QUuid::WithoutBraces);
}
}

DLClientAuthService::DLClientAuthService(QString storagePath, QUrl apiBaseUrl, QObject* parent)
    : QObject(parent)
    , m_store(std::move(storagePath))
    , m_deviceIdentityStore(QStringLiteral("%1.device.json").arg(m_store.storagePath()))
    , m_apiBaseUrl(std::move(apiBaseUrl))
    , m_network(std::make_unique<QNetworkAccessManager>())
{
    qCInfo(dlAuth).noquote() << "auth_service_initialized"
                             << "api_origin=" + DLDiagnostics::sanitizedApiOrigin(m_apiBaseUrl)
                             << "saved_session=" + QString::number(m_store.load().has_value());
}

DLClientAuthService::~DLClientAuthService() = default;

QUrl DLClientAuthService::defaultApiBaseUrl()
{
    return DLApiOrigin::configured();
}

QString DLClientAuthService::stateName(StartupState state)
{
    switch (state) {
    case StartupState::AuthenticationRequired:
        return QStringLiteral("authentication_required");
    case StartupState::AuthenticatedSession:
        return QStringLiteral("authenticated_session");
    case StartupState::ReauthenticationRequired:
        return QStringLiteral("reauthentication_required");
    case StartupState::OfflineFreeCore:
        return QStringLiteral("offline_free_core");
    }

    return QStringLiteral("authentication_required");
}

QString DLClientAuthService::lastError() const
{
    return m_lastError;
}

QString DLClientAuthService::sessionToken() const
{
    const std::optional<DLAuthSession> session = currentSession();
    return session.has_value() ? session->sessionToken : QString();
}

QString DLClientAuthService::userId() const
{
    const std::optional<DLAuthSession> session = currentSession();
    return session.has_value() ? session->userId : QString();
}

QString DLClientAuthService::email() const
{
    const std::optional<DLAuthSession> session = currentSession();
    return session.has_value() ? session->email : QString();
}

QString DLClientAuthService::displayName() const
{
    const std::optional<DLAuthSession> session = currentSession();
    return session.has_value() ? session->accountDisplayName : QString();
}

QString DLClientAuthService::deviceId() const
{
    const std::optional<DLAuthSession> session = currentSession();
    return session.has_value() ? session->deviceId : QString();
}

int DLClientAuthService::lastHttpStatus() const
{
    return m_lastHttpStatus;
}

int DLClientAuthService::lastNetworkError() const
{
    return m_lastNetworkError;
}

QString DLClientAuthService::lastBackendErrorCode() const
{
    return m_lastBackendErrorCode;
}

QString DLClientAuthService::lastRequestId() const
{
    return m_lastRequestId;
}

QString DLClientAuthService::lastTechnicalError() const
{
    return m_lastTechnicalError;
}

bool DLClientAuthService::hasPriorSuccessfulAuthentication() const
{
    const std::optional<DLAuthSession> session = currentSession();
    return session.has_value() && session->allowsOfflineFreeCore();
}

bool DLClientAuthService::hasSessionCredentials() const
{
    const std::optional<DLAuthSession> session = currentSession();
    return session.has_value() && session->hasSessionCredentials();
}

bool DLClientAuthService::hasRegisteredDevice() const
{
    const std::optional<DLAuthSession> session = currentSession();
    return session.has_value() && session->hasRegisteredDevice();
}

bool DLClientAuthService::canUseFreeCoreOffline() const
{
    return hasPriorSuccessfulAuthentication();
}

bool DLClientAuthService::clearSavedSession()
{
    if (!m_store.clearAll()) {
        setLastError(m_store.lastError());
        return false;
    }
    if (!m_deviceIdentityStore.clearAll()) {
        setLastError(m_deviceIdentityStore.lastError());
        return false;
    }

    setLastError(QString());
    return true;
}

DLClientAuthService::StartupState DLClientAuthService::startupState(bool networkAvailable) const
{
    const std::optional<DLAuthSession> session = currentSession();
    if (!session.has_value() || !session->allowsOfflineFreeCore()) {
        return StartupState::AuthenticationRequired;
    }

    if (!networkAvailable) {
        return StartupState::OfflineFreeCore;
    }

    return session->hasSessionCredentials()
        ? StartupState::AuthenticatedSession
        : StartupState::ReauthenticationRequired;
}

void DLClientAuthService::signIn(const QString& email, const QString& password)
{
    submitEmailPassword(QStringLiteral("/api/v1/auth/sign-in"), email, password);
}

void DLClientAuthService::registerAccount(const QString& displayName,
                                          const QString& email,
                                          const QString& password)
{
    submitEmailPassword(QStringLiteral("/api/v1/auth/register"), email, password, displayName);
}

void DLClientAuthService::signOut()
{
    resetNetworkDiagnostics();
    const std::optional<DLAuthSession> session = currentSession();
    if (!session.has_value() || !session->hasSessionCredentials()) {
        setLastError(tr("There is no online session to revoke."));
        qCWarning(dlAuth) << "session_revocation_failure" << "code=session_unavailable";
        emit signOutFailed(m_lastError);
        return;
    }

    QNetworkRequest request = DLApiOrigin::request(m_apiBaseUrl, QStringLiteral("/api/v1/auth/sign-out"));
    if (!request.url().isValid()) {
        setLastError(tr("The API origin is missing or unapproved."));
        emit signOutFailed(m_lastError);
        return;
    }
    request.setHeader(QNetworkRequest::ContentTypeHeader, QStringLiteral("application/json"));
    request.setRawHeader("Authorization", session->authorizationHeader().toUtf8());
    const QString requestId = DLDiagnostics::attachRequestId(&request);
    qCInfo(dlAuth).noquote() << "session_revocation_started"
                             << "request_id=" + requestId;
    qCInfo(dlNetwork).noquote() << "http_request_started"
                                << "method=POST route=/api/v1/auth/sign-out"
                                << "request_id=" + requestId;

    QNetworkReply* reply = m_network->post(request, QByteArrayLiteral("{}"));
    DLDiagnostics::markRequestStarted(reply);
    connect(reply, &QNetworkReply::finished, this, [this, reply]() {
        handleSignOutReply(reply);
    });
}

void DLClientAuthService::recordOnlineSessionRejected()
{
    if (!m_store.clearSessionCredentialsPreservingOfflineAccess()) {
        setLastError(m_store.lastError());
        return;
    }

    setLastError(QString());
}

void DLClientAuthService::submitEmailPassword(const QString& path,
                                              const QString& email,
                                              const QString& password,
                                              const QString& displayName)
{
    const QString operation = path.endsWith(QStringLiteral("register"))
        ? QStringLiteral("register") : QStringLiteral("sign_in");
    resetNetworkDiagnostics();
    m_deviceClaimRetryAttempted = false;
    const QString trimmedEmail = email.trimmed();
    if (trimmedEmail.isEmpty() || password.isEmpty()) {
        setLastError(QStringLiteral("Email and password are required."));
        qCWarning(dlAuth).noquote() << "auth_terminal_failure"
                                    << "operation=" + operation
                                    << "phase=input_validation"
                                    << "code=missing_credentials";
        emit authFailed(m_lastError);
        return;
    }

    QJsonObject body;
    body.insert(QStringLiteral("email"), trimmedEmail);
    body.insert(QStringLiteral("password"), password);
    if (operation == QStringLiteral("register")) {
        body.insert(QStringLiteral("displayName"), displayName.trimmed());
    }

    QNetworkRequest request = DLApiOrigin::request(m_apiBaseUrl, path);
    if (!request.url().isValid()) {
        setLastError(tr("The API origin is missing or unapproved."));
        emit authFailed(m_lastError);
        return;
    }
    request.setHeader(QNetworkRequest::ContentTypeHeader, QStringLiteral("application/json"));
    const QString requestId = DLDiagnostics::attachRequestId(&request);

    qCInfo(dlAuth).noquote() << "auth_started"
                             << "operation=" + operation
                             << "request_id=" + requestId;
    qCInfo(dlNetwork).noquote() << "http_request_started"
                                << "method=POST"
                                << "route=" + path
                                << "request_id=" + requestId;

    QNetworkReply* reply = m_network->post(request, QJsonDocument(body).toJson(QJsonDocument::Compact));
    DLDiagnostics::markRequestStarted(reply);
    connect(reply, &QNetworkReply::finished, this, [this, reply, trimmedEmail, operation]() {
        handleAuthReply(reply, trimmedEmail, operation);
    });
}

void DLClientAuthService::handleAuthReply(QNetworkReply* reply, const QString& email, const QString& operation)
{
    const std::unique_ptr<QNetworkReply, void (*)(QNetworkReply*)> replyGuard(
        reply,
        [](QNetworkReply* guardedReply) { guardedReply->deleteLater(); });

    const QByteArray responseBody = reply->readAll();
    captureNetworkDiagnostics(reply, responseBody);
    qCInfo(dlNetwork).noquote() << "http_request_finished"
                                << "method=POST"
                                << "phase=authentication"
                                << "request_id=" + m_lastRequestId
                                << "status=" + QString::number(m_lastHttpStatus)
                                << "network_error=" + QString::number(m_lastNetworkError)
                                << "backend_code=" + (m_lastBackendErrorCode.isEmpty() ? QStringLiteral("none") : m_lastBackendErrorCode)
                                << "duration_ms=" + QString::number(DLDiagnostics::requestDurationMs(reply));

    if (reply->error() != QNetworkReply::NoError) {
        setLastError(m_lastHttpStatus == 401 ? tr("Email or password is incorrect. Please try again.")
                     : m_lastBackendErrorCode == QStringLiteral("invalid_display_name")
                         ? tr("Enter a name between 2 and 80 characters.")
                     : m_lastBackendErrorCode == QStringLiteral("invalid_email")
                         ? tr("Enter a valid email address.")
                     : m_lastBackendErrorCode == QStringLiteral("weak_password")
                         ? tr("Use 8 to 128 characters; shorter passwords need two character types.")
                     : m_lastHttpStatus == 409 ? tr("An account with this email already exists. Please sign in.")
                     : m_lastHttpStatus == 400 ? tr("Check your account details and try again.")
                     : tr("Could not sign in. Check your connection and try again."));
        qCWarning(dlAuth).noquote() << "auth_terminal_failure"
                                    << "operation=" + operation
                                    << "phase=authentication"
                                    << "request_id=" + m_lastRequestId
                                    << "status=" + QString::number(m_lastHttpStatus)
                                    << "network_error=" + QString::number(m_lastNetworkError)
                                    << "backend_code=" + (m_lastBackendErrorCode.isEmpty() ? QStringLiteral("none") : m_lastBackendErrorCode)
                                    << "technical_error=" + m_lastTechnicalError;
        emit authFailed(m_lastError);
        return;
    }

    QJsonParseError parseError;
    const QJsonDocument document = QJsonDocument::fromJson(responseBody, &parseError);
    if (parseError.error != QJsonParseError::NoError || !document.isObject()) {
        setLastError(tr("Could not sign in. Please try again."));
        qCWarning(dlAuth).noquote() << "auth_terminal_failure"
                                    << "operation=" + operation
                                    << "phase=response_validation"
                                    << "request_id=" + m_lastRequestId
                                    << "code=invalid_json";
        emit authFailed(m_lastError);
        return;
    }

    const QJsonObject object = document.object();
    DLAuthSession session;
    session.userId = object.value(QStringLiteral("userId")).toString();
    session.email = email;
    session.accountDisplayName = object.value(QStringLiteral("displayName")).toString().trimmed();
    session.sessionToken = object.value(QStringLiteral("sessionToken")).toString();
    session.tokenType = object.value(QStringLiteral("tokenType")).toString(QStringLiteral("Bearer"));
    session.lastAuthenticatedAtUtc = QDateTime::currentDateTimeUtc();
    session.priorSuccessfulAuthentication = true;

    if (!session.hasSessionCredentials()) {
        setLastError(tr("Could not sign in. Please try again."));
        qCWarning(dlAuth).noquote() << "auth_terminal_failure"
                                    << "operation=" + operation
                                    << "phase=response_validation"
                                    << "request_id=" + m_lastRequestId
                                    << "has_user_id=" + QString::number(!session.userId.isEmpty())
                                    << "has_token=" + QString::number(!session.sessionToken.isEmpty())
                                    << "code=missing_session_fields";
        emit authFailed(m_lastError);
        return;
    }

    const std::optional<DLAuthSession> persistedSession = m_store.load();
    if (persistedSession.has_value()
        && persistedSession->allowsOfflineFreeCore()
        && persistedSession->userId.trimmed() != session.userId.trimmed()) {
        setLastError(tr("This device still contains local data for another account. Sign in to that account to keep its pending changes safe."));
        qCWarning(dlAuth).noquote() << "auth_terminal_failure"
                                    << "operation=" + operation
                                    << "phase=account_transition"
                                    << "request_id=" + m_lastRequestId
                                    << "code=local_account_mismatch"
                                    << "pending_data_protected=1";
        emit authFailed(m_lastError);
        return;
    }

    qCInfo(dlAuth).noquote() << "auth_response_validated"
                             << "operation=" + operation
                             << "request_id=" + m_lastRequestId
                             << "has_user_id=1 has_token=1";
    if (m_localAccountCheck) {
        const QString error = m_localAccountCheck(session.userId);
        if (!error.isEmpty()) {
            setLastError(error);
            emit authFailed(error);
            return;
        }
    }
    registerAuthenticatedDevice(session);
}

void DLClientAuthService::registerAuthenticatedDevice(const DLAuthSession& session)
{
    const QString deviceId = m_deviceIdentityStore.deviceId();
    if (deviceId.isEmpty()) {
        setLastError(m_deviceIdentityStore.lastError());
        qCWarning(dlAuth).noquote() << "auth_terminal_failure"
                                    << "phase=device_identity"
                                    << "code=device_identity_unavailable"
                                    << "technical_error=" + m_lastError;
        emit authFailed(m_lastError);
        return;
    }

    qCInfo(dlAuth) << "device_identity_ready" << "created_or_loaded=1";

    QJsonObject body;
    body.insert(QStringLiteral("deviceId"), deviceId);
    body.insert(QStringLiteral("displayName"), defaultDeviceDisplayName());

    QNetworkRequest request = DLApiOrigin::request(m_apiBaseUrl, QStringLiteral("/api/v1/devices/register"));
    if (!request.url().isValid()) {
        setLastError(tr("The API origin is missing or unapproved."));
        emit authFailed(m_lastError);
        return;
    }
    request.setHeader(QNetworkRequest::ContentTypeHeader, QStringLiteral("application/json"));
    request.setRawHeader("Authorization", session.authorizationHeader().toUtf8());
    const QString requestId = DLDiagnostics::attachRequestId(&request);

    qCInfo(dlAuth).noquote() << "device_registration_started"
                             << "request_id=" + requestId;
    qCInfo(dlNetwork).noquote() << "http_request_started"
                                << "method=POST route=/api/v1/devices/register"
                                << "request_id=" + requestId;

    QNetworkReply* reply = m_network->post(request, QJsonDocument(body).toJson(QJsonDocument::Compact));
    DLDiagnostics::markRequestStarted(reply);
    connect(reply, &QNetworkReply::finished, this, [this, reply, session]() {
        handleDeviceRegistrationReply(reply, session);
    });
}

void DLClientAuthService::handleDeviceRegistrationReply(QNetworkReply* reply, DLAuthSession session)
{
    const std::unique_ptr<QNetworkReply, void (*)(QNetworkReply*)> replyGuard(
        reply,
        [](QNetworkReply* guardedReply) { guardedReply->deleteLater(); });

    const QByteArray responseBody = reply->readAll();
    captureNetworkDiagnostics(reply, responseBody);
    qCInfo(dlNetwork).noquote() << "http_request_finished"
                                << "method=POST phase=device_registration"
                                << "request_id=" + m_lastRequestId
                                << "status=" + QString::number(m_lastHttpStatus)
                                << "network_error=" + QString::number(m_lastNetworkError)
                                << "backend_code=" + (m_lastBackendErrorCode.isEmpty() ? QStringLiteral("none") : m_lastBackendErrorCode)
                                << "duration_ms=" + QString::number(DLDiagnostics::requestDurationMs(reply));

    if (reply->error() != QNetworkReply::NoError) {
        const bool orphanedDeviceClaim = m_lastHttpStatus == 409
            && m_lastBackendErrorCode == QStringLiteral("device_claim_conflict")
            && !m_deviceClaimRetryAttempted
            && !m_store.load().has_value();
        if (orphanedDeviceClaim) {
            m_deviceClaimRetryAttempted = true;
            if (!m_deviceIdentityStore.clearAll()) {
                setLastError(m_deviceIdentityStore.lastError());
                qCWarning(dlAuth).noquote() << "device_identity_rotation_failure"
                                            << "request_id=" + m_lastRequestId
                                            << "technical_error=" + m_lastError;
                emit authFailed(m_lastError);
                return;
            }
            qCWarning(dlAuth).noquote() << "device_claim_conflict_recovery"
                                        << "request_id=" + m_lastRequestId
                                        << "action=rotate_orphan_identity_and_retry";
            registerAuthenticatedDevice(session);
            return;
        }

        setLastError(m_lastBackendErrorCode == QStringLiteral("device_claim_conflict")
                         ? tr("This device is linked to another account. Sign in to that account to keep its local data safe.")
                         : tr("Could not authorize this device. Please try signing in again."));
        qCWarning(dlAuth).noquote() << "auth_terminal_failure"
                                    << "phase=device_registration"
                                    << "request_id=" + m_lastRequestId
                                    << "status=" + QString::number(m_lastHttpStatus)
                                    << "network_error=" + QString::number(m_lastNetworkError)
                                    << "backend_code=" + (m_lastBackendErrorCode.isEmpty() ? QStringLiteral("none") : m_lastBackendErrorCode)
                                    << "technical_error=" + m_lastTechnicalError;
        emit authFailed(m_lastError);
        return;
    }

    QJsonParseError parseError;
    const QJsonDocument document = QJsonDocument::fromJson(responseBody, &parseError);
    if (parseError.error != QJsonParseError::NoError || !document.isObject()) {
        setLastError(tr("Could not authorize this device. Please try signing in again."));
        qCWarning(dlAuth).noquote() << "auth_terminal_failure phase=device_response_validation"
                                    << "request_id=" + m_lastRequestId
                                    << "code=invalid_json";
        emit authFailed(m_lastError);
        return;
    }

    const QJsonObject object = document.object();
    const QString registeredDeviceId = normalizedUuid(object.value(QStringLiteral("deviceId")).toString());
    if (registeredDeviceId.isEmpty()) {
        setLastError(tr("Could not authorize this device. Please try signing in again."));
        qCWarning(dlAuth).noquote() << "auth_terminal_failure phase=device_response_validation"
                                    << "request_id=" + m_lastRequestId
                                    << "code=invalid_device_id";
        emit authFailed(m_lastError);
        return;
    }

    session.deviceId = registeredDeviceId;
    session.deviceDisplayName = object.value(QStringLiteral("displayName")).toString();

    if (!m_store.saveSuccessfulSession(session)) {
        setLastError(m_store.lastError());
        qCWarning(dlAuth).noquote() << "auth_terminal_failure phase=session_persistence"
                                    << "request_id=" + m_lastRequestId
                                    << "code=session_save_failed"
                                    << "technical_error=" + m_lastError;
        emit authFailed(m_lastError);
        return;
    }

    setLastError(QString());
    qCInfo(dlAuth).noquote() << "auth_terminal_success"
                             << "phase=session_persistence"
                             << "request_id=" + m_lastRequestId
                             << "session_saved=1 device_registered=1";
    emit authSucceeded();
}

void DLClientAuthService::handleSignOutReply(QNetworkReply* reply)
{
    const std::unique_ptr<QNetworkReply, void (*)(QNetworkReply*)> replyGuard(
        reply,
        [](QNetworkReply* guardedReply) { guardedReply->deleteLater(); });

    const QByteArray responseBody = reply->readAll();
    captureNetworkDiagnostics(reply, responseBody);
    qCInfo(dlNetwork).noquote() << "http_request_finished"
                                << "method=POST phase=session_revocation"
                                << "request_id=" + m_lastRequestId
                                << "status=" + QString::number(m_lastHttpStatus)
                                << "network_error=" + QString::number(m_lastNetworkError)
                                << "backend_code=" + (m_lastBackendErrorCode.isEmpty()
                                                               ? QStringLiteral("none") : m_lastBackendErrorCode)
                                << "duration_ms=" + QString::number(DLDiagnostics::requestDurationMs(reply));

    const bool revoked = reply->error() == QNetworkReply::NoError && m_lastHttpStatus == 200
        && QJsonDocument::fromJson(responseBody).object().value(QStringLiteral("signedOut")).toBool();
    const bool alreadyInvalid = m_lastHttpStatus == 401 && m_lastBackendErrorCode == QStringLiteral("invalid_session");
    if (revoked || alreadyInvalid) {
        setLastError(QString());
        qCInfo(dlAuth).noquote() << "session_revocation_result"
                                 << "request_id=" + m_lastRequestId
                                 << (m_lastHttpStatus == 401
                                         ? QStringLiteral("outcome=already_rejected")
                                         : QStringLiteral("outcome=success"));
        emit signOutSucceeded();
        return;
    }

    setLastError(tr("Could not sign out safely. Check your connection and try again."));
    qCWarning(dlAuth).noquote() << "session_revocation_failure"
                                << "request_id=" + m_lastRequestId
                                << "status=" + QString::number(m_lastHttpStatus)
                                << "network_error=" + QString::number(m_lastNetworkError)
                                << "backend_code=" + (m_lastBackendErrorCode.isEmpty()
                                                               ? QStringLiteral("none") : m_lastBackendErrorCode);
    emit signOutFailed(m_lastError);
}

QString DLClientAuthService::defaultDeviceDisplayName() const
{
    const QString hostName = QSysInfo::machineHostName().trimmed();
    return hostName.isEmpty() ? QStringLiteral("DE Learner device") : hostName;
}

std::optional<DLAuthSession> DLClientAuthService::currentSession() const
{
    return m_store.load();
}

void DLClientAuthService::setLastError(const QString& error)
{
    m_lastError = error;
}

void DLClientAuthService::resetNetworkDiagnostics()
{
    m_lastHttpStatus = 0;
    m_lastNetworkError = 0;
    m_lastBackendErrorCode.clear();
    m_lastRequestId.clear();
    m_lastTechnicalError.clear();
}

void DLClientAuthService::captureNetworkDiagnostics(QNetworkReply* reply, const QByteArray& body)
{
    m_lastHttpStatus = reply ? reply->attribute(QNetworkRequest::HttpStatusCodeAttribute).toInt() : 0;
    m_lastNetworkError = reply ? static_cast<int>(reply->error()) : 0;
    m_lastBackendErrorCode = DLDiagnostics::backendErrorCode(body);
    m_lastRequestId = DLDiagnostics::requestId(reply);
    m_lastTechnicalError = reply ? reply->errorString() : QStringLiteral("Network reply was unavailable.");
}
