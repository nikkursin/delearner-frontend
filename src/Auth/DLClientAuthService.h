#ifndef DLCLIENTAUTHSERVICE_H
#define DLCLIENTAUTHSERVICE_H

#include <functional>
#include <memory>
#include <optional>

#include <QObject>
#include <QUrl>

#include "DLAuthSession.h"
#include "DLAuthSessionStore.h"
#include "Sync/DLDeviceIdentityStore.h"

class QNetworkAccessManager;
class QNetworkReply;

class DLClientAuthService : public QObject
{
    Q_OBJECT

public:
    enum class StartupState
    {
        AuthenticationRequired,
        AuthenticatedSession,
        ReauthenticationRequired,
        OfflineFreeCore
    };
    Q_ENUM(StartupState)

    explicit DLClientAuthService(QString storagePath,
                                 QUrl apiBaseUrl = defaultApiBaseUrl(),
                                 QObject* parent = nullptr);
    ~DLClientAuthService() override;

    static QUrl defaultApiBaseUrl();
    static QString stateName(StartupState state);

    QString lastError() const;
    QString sessionToken() const;
    QString userId() const;
    QString email() const;
    QString displayName() const;
    QString deviceId() const;
    int lastHttpStatus() const;
    int lastNetworkError() const;
    QString lastBackendErrorCode() const;
    QString lastRequestId() const;
    QString lastTechnicalError() const;
    bool hasPriorSuccessfulAuthentication() const;
    bool hasSessionCredentials() const;
    bool credentialStorageFailed() const { return !m_store.lastError().isEmpty(); }
    bool hasRegisteredDevice() const;
    bool canUseFreeCoreOffline() const;
    std::optional<DLAuthSession> currentSession() const;
    bool clearSavedSession();
    bool clearSessionSidecar() { return m_store.clearAll(); }
    void setLocalAccountCheck(std::function<QString(const QString&)> check) { m_localAccountCheck = std::move(check); }

    StartupState startupState(bool networkAvailable) const;

public slots:
    void signIn(const QString& email, const QString& password);
    void registerAccount(const QString& displayName, const QString& email, const QString& password);
    void signOut();
    void recordOnlineSessionRejected();

signals:
    void authSucceeded();
    void authFailed(const QString& message);
    void signOutSucceeded();
    void signOutFailed(const QString& message);

private:
    void submitEmailPassword(const QString& path,
                             const QString& email,
                             const QString& password,
                             const QString& displayName = QString());
    void handleAuthReply(QNetworkReply* reply, const QString& email, const QString& operation);
    void registerAuthenticatedDevice(const DLAuthSession& session);
    void handleDeviceRegistrationReply(QNetworkReply* reply, DLAuthSession session);
    void handleSignOutReply(QNetworkReply* reply);
    QString defaultDeviceDisplayName() const;
    void setLastError(const QString& error);
    void resetNetworkDiagnostics();
    void captureNetworkDiagnostics(QNetworkReply* reply, const QByteArray& body);

    std::function<QString(const QString&)> m_localAccountCheck;
    DLAuthSessionStore m_store;
    DLDeviceIdentityStore m_deviceIdentityStore;
    QUrl m_apiBaseUrl;
    std::unique_ptr<QNetworkAccessManager> m_network;
    QString m_lastError;
    int m_lastHttpStatus = 0;
    int m_lastNetworkError = 0;
    QString m_lastBackendErrorCode;
    QString m_lastRequestId;
    QString m_lastTechnicalError;
    bool m_deviceClaimRetryAttempted = false;
};

#endif // DLCLIENTAUTHSERVICE_H
