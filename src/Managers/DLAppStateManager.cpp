#include "DLAppStateManager.h"

#include <QDir>
#include <QFile>
#include <QFileInfo>
#include <QUrl>
#include <QSettings>
#include <QSaveFile>
#include <QSqlDatabase>
#include <QSqlQuery>
#include <QTemporaryDir>
#include <QUuid>

#include "Auth/DLClientAuthService.h"
#include "Auth/DLRegistrationValidator.h"
#include "DLDatabaseManager.h"
#include "DLDatabaseExportService.h"
#include "DLGroupService.h"
#include "Repositories/DLLearningDayRepository.h"
#include "DLLogging.h"
#include "DLQuizService.h"
#include "Sync/DLSyncCoordinator.h"
#include "DLWordService.h"

namespace {
// Use the same private snapshot for validation and import, even if the source changes.
bool copyAccountBackup(const QString& source, const QString& snapshot, const QString& userId)
{
    if (!QFile::copy(source, snapshot)) {
        return false;
    }
    const QString connection = QUuid::createUuid().toString();
    bool matches = false;
    {
        auto backup = QSqlDatabase::addDatabase(QStringLiteral("QSQLITE"), connection);
        backup.setConnectOptions(QStringLiteral("QSQLITE_OPEN_READONLY"));
        backup.setDatabaseName(snapshot);
        if (backup.open()) {
            QSqlQuery owner(backup);
            matches = owner.exec(QStringLiteral("SELECT user_id FROM local_account WHERE id=1"))
                && owner.next() && owner.value(0).toString() == userId;
        }
    }
    QSqlDatabase::removeDatabase(connection);
    return matches;
}
}

DLAppStateManager::DLAppStateManager(QObject *parent)
    : QObject{parent}
    , m_wordService(std::make_unique<DLWordService>(DLDatabaseManager::instance()))
    , m_groupService(std::make_unique<DLGroupService>(DLDatabaseManager::instance()))
    , m_quizService(std::make_unique<DLQuizService>(DLDatabaseManager::instance()))
{
    navigateTo(StartupLoadingPage);
}

DLAppStateManager::~DLAppStateManager()
{
    DLDatabaseManager::instance().closeDatabase();
}

void DLAppStateManager::init(const QString& databasePath)
{
    init(databasePath, DLClientAuthService::defaultApiBaseUrl());
}

void DLAppStateManager::init(const QString& databasePath, const QUrl& apiOrigin)
{
    m_apiOrigin = apiOrigin;
    m_databasePath = databasePath;
    qCInfo(dlApp) << "Initializing app state";
    qCInfo(dlAuth).noquote() << "authenticated_startup_initialized"
                             << "api_origin=" + DLDiagnostics::sanitizedApiOrigin(m_apiOrigin)
                             << "local_database_exists=" + QString::number(QFileInfo::exists(databasePath));

    const QString authSessionPath = QStringLiteral("%1.auth.json").arg(databasePath);
    m_authService = std::make_unique<DLClientAuthService>(authSessionPath, m_apiOrigin);
    const bool hasLocalDatabase = QFileInfo::exists(m_databasePath);
    m_syncCoordinator.reset();
    auto& database = DLDatabaseManager::instance();
    database.clearSyncContext();
    database.closeDatabase();
    m_authService->setLocalAccountCheck([this](const QString& userId) {
        auto& db = DLDatabaseManager::instance();
        if (!QFileInfo::exists(m_databasePath)) {
            return QString();
        }
        const bool alreadyOpen = db.databasePath() == m_databasePath;
        const bool verified = db.openDatabase(m_databasePath) && db.verifyOrBindAccount(userId);
        const QString error = db.lastError();
        if (!alreadyOpen) {
            db.closeDatabase();
        }
        if (verified) {
            return QString();
        }
        return error.isEmpty() ? tr("Could not verify local data ownership.") : error;
    });
    connect(m_authService.get(), &DLClientAuthService::authSucceeded, this, [this]() {
        qCInfo(dlAuth) << "authenticated_startup_auth_result" << "success=1";
        if (m_recoveryInProgress) {
            qCInfo(dlAuth) << "same_account_validation_result" << "outcome=success";
        }
        m_recoveryInProgress = false;
        const bool requiresFreshBootstrap = !QFileInfo::exists(m_databasePath);
        setAuthState(QStringLiteral("authenticated_session"));
        if (!openFreeCore()) {
            qCWarning(dlAuth) << "authenticated_startup_terminal_failure"
                              << "phase=open_free_core";
            setAuthBusy(false);
            return;
        }
        if (requiresFreshBootstrap) {
            if (startFreshInstallBootstrap()) {
                return;
            }
            setAuthBusy(false);
            discardFailedFreshInstallBootstrap();
            setAuthState(QStringLiteral("authentication_required"));
            navigateTo(AuthPage);
            return;
        }
        enterFreeCoreAfterAuthenticatedStartup(true);
    });
    connect(m_authService.get(), &DLClientAuthService::authFailed, this, [this](const QString& message) {
        qCWarning(dlAuth).noquote() << "authenticated_startup_terminal_failure"
                                    << "phase=auth_or_device"
                                    << "request_id=" + m_authService->lastRequestId()
                                    << "status=" + QString::number(m_authService->lastHttpStatus())
                                    << "network_error=" + QString::number(m_authService->lastNetworkError())
                                    << "backend_code=" + (m_authService->lastBackendErrorCode().isEmpty()
                                                               ? QStringLiteral("none") : m_authService->lastBackendErrorCode());
        setAuthBusy(false);
        setLastError(message);
        if (m_recoveryInProgress) {
            qCWarning(dlAuth) << "same_account_validation_result" << "outcome=failure";
            m_recoveryInProgress = false;
            setAuthState(QStringLiteral("reauthentication_required"));
        } else {
            setAuthState(QStringLiteral("authentication_required"));
        }
        navigateTo(AuthPage);
    });
    connect(m_authService.get(), &DLClientAuthService::signOutSucceeded, this, [this]() {
        qCInfo(dlAuth) << "session_revocation_result" << "outcome=ready_for_local_cleanup";
        // Edits can arrive while the HTTP request is in flight.
        if (DLDatabaseManager::instance().pendingSyncOutboxCount() != 0) {
            m_authService->recordOnlineSessionRejected();
            setAuthState(QStringLiteral("reauthentication_required"));
            setAuthBusy(false);
            setLastError(tr("Sign in again and sync your saved changes before signing out."));
            return;
        }
        completeLocalSignOut();
    });
    connect(m_authService.get(), &DLClientAuthService::signOutFailed, this, [this](const QString& message) {
        setAuthBusy(false);
        setLastError(message);
    });

    if (!m_authService->hasPriorSuccessfulAuthentication()) {
        setAuthState(QStringLiteral("authentication_required"));
        QSettings uiSettings(m_databasePath + QStringLiteral(".ui.ini"), QSettings::IniFormat);
        navigateTo(uiSettings.value(QStringLiteral("onboarding/completed"), false).toBool()
                       ? AuthPage : OnboardingPage);
        return;
    }

    setAuthState(DLClientAuthService::stateName(m_authService->startupState(m_networkAvailable)));
    if (!openFreeCore()) {
        return;
    }

    if (!hasLocalDatabase) {
        if (m_networkAvailable && m_authService->hasSessionCredentials() && m_authService->hasRegisteredDevice()) {
            setAuthBusy(true);
            if (startFreshInstallBootstrap()) {
                return;
            }
            setAuthBusy(false);
            discardFailedFreshInstallBootstrap();
            setAuthState(QStringLiteral("authentication_required"));
            navigateTo(AuthPage);
            return;
        }

        m_syncCoordinator.reset();
        DLDatabaseManager::instance().clearSyncContext();
        DLDatabaseManager::instance().closeDatabase();
        QFile::remove(m_databasePath);
        setLastError(QStringLiteral("Initial bootstrap requires an authenticated network connection."));
        setAuthState(QStringLiteral("authentication_required"));
        navigateTo(AuthPage);
        return;
    }

    enterFreeCoreAfterAuthenticatedStartup(m_networkAvailable);
}

bool DLAppStateManager::finishOnboarding()
{
    if (m_currentScreen != OnboardingPage) {
        return false;
    }

    QDir().mkpath(QFileInfo(m_databasePath).absolutePath());
    QSettings uiSettings(m_databasePath + QStringLiteral(".ui.ini"), QSettings::IniFormat);
    uiSettings.setValue(QStringLiteral("onboarding/completed"), true);
    uiSettings.sync();
    if (uiSettings.status() != QSettings::NoError) {
        setLastError(QStringLiteral("Could not save onboarding progress. Please try again."));
        return false;
    }

    setLastError(QString());
    navigateTo(AuthPage);
    return true;
}

bool DLAppStateManager::openFreeCore()
{
    auto& database = DLDatabaseManager::instance();
    const bool opened = database.openDatabase(m_databasePath);
    if (!opened || !database.verifyOrBindAccount(m_authService->userId())) {
        const QString error = database.lastError();
        m_syncCoordinator.reset();
        database.clearSyncContext();
        database.closeDatabase();
        if (opened && !m_authService->clearSessionSidecar()) {
            qCWarning(dlAuth) << "local_session_sidecar_cleanup_failed";
        }
        setLastError(error);
        setAuthState(QStringLiteral("authentication_required"));
        navigateTo(AuthPage);
        return false;
    }
    if (m_authService->hasRegisteredDevice()) {
        database.setSyncContext(m_authService->userId(), m_authService->deviceId());
    } else {
        database.clearSyncContext();
    }

    m_syncCoordinator.reset();
    if (m_authService && m_authService->hasRegisteredDevice()) {
        m_syncCoordinator = std::make_unique<DLSyncCoordinator>(
            DLDatabaseManager::instance(),
            m_apiOrigin,
            this);
        connect(m_syncCoordinator.get(), &DLSyncCoordinator::syncInProgressChanged,
                this, &DLAppStateManager::syncStatusChanged);
        connect(m_syncCoordinator.get(), &DLSyncCoordinator::userFacingErrorChanged,
                this, &DLAppStateManager::syncStatusChanged);
        connect(m_syncCoordinator.get(), &DLSyncCoordinator::sessionRejected, this, [this]() {
            if (!m_authService) {
                return;
            }
            m_authService->recordOnlineSessionRejected();
            if (!m_authService->lastError().isEmpty()) {
                setLastError(m_authService->lastError());
                qCWarning(dlAuth).noquote() << "online_session_rejection_persistence_failure"
                                            << "technical_error=" + m_authService->lastError();
                return;
            }
            setAuthState(QStringLiteral("reauthentication_required"));
            qCWarning(dlAuth) << "online_session_rejected"
                              << "offline_access_preserved=1 pending_outbox_preserved=1";
            emit syncStatusChanged();
        });
        connect(m_syncCoordinator.get(), &DLSyncCoordinator::syncFinished, this, [this](bool success) {
            handleSyncFinished(success);
        });
    }

    emit syncStatusChanged();
    return true;
}

void DLAppStateManager::enterFreeCoreAfterAuthenticatedStartup(bool requestInitialSync)
{
    setAuthBusy(false);
    setLastError(QString());
    navigateTo(HomePage);
    qCInfo(dlAuth).noquote() << "authenticated_startup_terminal_success"
                             << "initial_sync_requested=" + QString::number(requestInitialSync);
    if (requestInitialSync) {
        requestActiveSync(QStringLiteral("authenticated_startup"));
    }
}

bool DLAppStateManager::startFreshInstallBootstrap()
{
    if (!m_syncCoordinator || !m_authService || !m_networkAvailable) {
        setLastError(QStringLiteral("Initial bootstrap requires an authenticated network connection."));
        qCWarning(dlSync) << "bootstrap_terminal_failure"
                          << "phase=precondition code=network_or_coordinator_unavailable";
        return false;
    }

    const std::optional<DLAuthSession> session = m_authService->currentSession();
    if (!session.has_value() || !session->hasSessionCredentials() || !session->hasRegisteredDevice()) {
        setLastError(QStringLiteral("Initial bootstrap requires a registered authenticated session."));
        qCWarning(dlSync) << "bootstrap_terminal_failure"
                          << "phase=precondition code=session_or_device_unavailable";
        return false;
    }

    m_freshInstallBootstrapInProgress = true;
    m_freshInstallBootstrapCreatedDatabase = true;
    m_syncRequestedDuringCycle = false;
    setAuthState(QStringLiteral("bootstrapping"));
    navigateTo(StartupLoadingPage);
    qCInfo(dlSync) << "bootstrap_started" << "reason=fresh_install";
    if (!m_syncCoordinator->startBootstrapThenSync(session.value())) {
        const QString bootstrapError = m_syncCoordinator->lastError();
        m_freshInstallBootstrapInProgress = false;
        setLastError(bootstrapError);
        qCWarning(dlSync).noquote() << "bootstrap_terminal_failure"
                                    << "phase=start"
                                    << "technical_error=" + bootstrapError;
        return false;
    }

    return true;
}

void DLAppStateManager::discardFailedFreshInstallBootstrap()
{
    DLDatabaseManager::instance().clearSyncContext();
    DLDatabaseManager::instance().closeDatabase();
    if (m_freshInstallBootstrapCreatedDatabase) {
        QFile::remove(m_databasePath);
    }
    if (m_authService && !m_authService->clearSavedSession() && m_lastError.isEmpty()) {
        setLastError(m_authService->lastError());
    }
    m_freshInstallBootstrapCreatedDatabase = false;
}

DLAppStateManager::DLScreen DLAppStateManager::currentScreen() const
{
    return m_currentScreen;
}

QString DLAppStateManager::lastError() const
{
    return m_lastError;
}

QString DLAppStateManager::selectedWordId() const
{
    return m_selectedWordId;
}

QString DLAppStateManager::authState() const
{
    return m_authState;
}

bool DLAppStateManager::authBusy() const
{
    return m_authBusy;
}

QString DLAppStateManager::accountEmail() const
{
    return m_authService ? m_authService->email() : QString();
}

QString DLAppStateManager::accountDisplayName() const
{
    return m_authService ? m_authService->displayName() : QString();
}

QString DLAppStateManager::authErrorCode() const
{
    return m_authService ? m_authService->lastBackendErrorCode() : QString();
}

void DLAppStateManager::goStartupLoadingPage() { navigateTo(StartupLoadingPage); }
void DLAppStateManager::goHomePage() { navigateTo(HomePage); }
void DLAppStateManager::goWordsPage() { navigateTo(WordsPage); }
void DLAppStateManager::goWordDetails() { navigateTo(WordDetails); }

void DLAppStateManager::goAddEditWordPage()
{
    setSelectedWordId(QString());
    if (!m_selectedGroupId.isEmpty()) {
        m_selectedGroupId.clear();
        emit selectedGroupIdChanged();
    }
    navigateTo(AddEditWordPage);
}

void DLAppStateManager::goAddWordForGroup(const QString& groupSyncId)
{
    const QString trimmedGroupId = groupSyncId.trimmed();
    if (trimmedGroupId.isEmpty()) {
        setLastError(QStringLiteral("Invalid group id."));
        return;
    }

    setSelectedWordId(QString());
    if (m_selectedGroupId != trimmedGroupId) {
        m_selectedGroupId = trimmedGroupId;
        emit selectedGroupIdChanged();
    }
    setLastError(QString());
    navigateTo(AddEditWordPage);
}

void DLAppStateManager::goGroupsPage() { navigateTo(GroupsPage); }
QString DLAppStateManager::selectedGroupId() const { return m_selectedGroupId; }

void DLAppStateManager::goGroupDetailsPage(const QString& syncId)
{
    if (syncId.trimmed().isEmpty()) {
        setLastError(QStringLiteral("Invalid group id."));
        return;
    }

    m_selectedGroupId = syncId.trimmed();
    emit selectedGroupIdChanged();
    setLastError(QString());
    navigateTo(GroupDetailsPage);
}

void DLAppStateManager::goGroupEditPage(const QString& syncId)
{
    m_selectedGroupId = syncId;
    emit selectedGroupIdChanged();
    navigateTo(GroupEditPage);
}
void DLAppStateManager::goQuizHomePage() { navigateTo(QuizHomePage); }

void DLAppStateManager::goQuizSetupPage(const QString& quizType)
{
    if (m_quizService->selectQuizType(quizType)) {
        emit quizStateChanged();
    }
    navigateTo(QuizSetupPage);
}

void DLAppStateManager::goTranslationQuizSessionPage() { navigateTo(TranslationQuizSessionPage); }
void DLAppStateManager::goArticleQuizSessionPage() { navigateTo(ArticleQuizSessionPage); }
void DLAppStateManager::goQuizResults() { navigateTo(QuizResults); }
void DLAppStateManager::goSettingsPage() { navigateTo(SettingsPage); }

void DLAppStateManager::signIn(const QString& email, const QString& password)
{
    if (!m_authService || m_authBusy) {
        qCWarning(dlAuth) << "auth_start_skipped" << "operation=sign_in reason=unavailable_or_busy";
        return;
    }

    setLastError(QString());
    setAuthBusy(true);
    m_recoveryInProgress = m_authState == QStringLiteral("reauthentication_required");
    qCInfo(dlAuth) << "auth_ui_action_started" << "operation=sign_in";
    if (m_recoveryInProgress) {
        qCInfo(dlAuth) << "recovery_action_selected" << "preserved_local_state=1";
        qCInfo(dlAuth) << "same_account_validation_started";
    }
    m_authService->signIn(email, password);
}

QVariantMap DLAppStateManager::registrationValidationErrors(const QString& displayName,
                                                            const QString& email,
                                                            const QString& password,
                                                            const QString& repeatPassword) const
{
    return DLRegistrationValidator::validate(displayName, email, password, repeatPassword);
}

void DLAppStateManager::registerAccount(const QString& displayName,
                                        const QString& email,
                                        const QString& password)
{
    if (!m_authService || m_authBusy) {
        qCWarning(dlAuth) << "auth_start_skipped" << "operation=register reason=unavailable_or_busy";
        return;
    }

    const QVariantMap validationErrors = DLRegistrationValidator::validate(
        displayName, email, password, password);
    if (!validationErrors.isEmpty()) {
        const QStringList fieldOrder{QStringLiteral("displayName"), QStringLiteral("email"),
                                     QStringLiteral("password")};
        for (const QString& field : fieldOrder) {
            if (validationErrors.contains(field)) {
                setLastError(validationErrors.value(field).toString());
                break;
            }
        }
        qCWarning(dlAuth) << "auth_start_skipped" << "operation=register reason=client_validation";
        return;
    }

    setLastError(QString());
    setAuthBusy(true);
    qCInfo(dlAuth) << "auth_ui_action_started" << "operation=register";
    m_authService->registerAccount(displayName.trimmed(), email, password);
}

void DLAppStateManager::beginReauthentication()
{
    if (m_authState != QStringLiteral("reauthentication_required")) {
        return;
    }
    setLastError(QString());
    qCInfo(dlAuth) << "recovery_action_selected" << "phase=open_auth_form";
    navigateTo(AuthPage);
}

bool DLAppStateManager::signOut()
{
    if (!requireOpenAccountDatabase()) {
        return false;
    }
    if (!m_authService || m_authBusy || syncBusy()) {
        setLastError(tr("Wait for the current account operation to finish before signing out."));
        return false;
    }

    const int pendingCount = DLDatabaseManager::instance().pendingSyncOutboxCount();
    if (pendingCount < 0) {
        setLastError(DLDatabaseManager::instance().lastError());
        return false;
    }
    if (pendingCount > 0) {
        setLastError(tr("Sign in again and sync your saved changes before signing out."));
        qCWarning(dlAuth).noquote() << "sign_out_refused"
                                    << "reason=pending_outbox"
                                    << "pending_count=" + QString::number(pendingCount);
        return false;
    }

    setLastError(QString());
    setAuthBusy(true);
    qCInfo(dlAuth) << "sign_out_started" << "pending_count=0";
    if (!m_authService->hasSessionCredentials()) {
        if (m_authService->credentialStorageFailed()) {
            setAuthBusy(false);
            setLastError(tr("Could not access the saved session. Unlock the device and try again."));
            return false;
        }
        qCInfo(dlAuth) << "session_revocation_skipped" << "reason=session_already_rejected";
        return completeLocalSignOut();
    }

    m_authService->signOut();
    return true;
}

bool DLAppStateManager::completeLocalSignOut()
{
    qCInfo(dlAuth) << "local_account_cleanup_started";
    m_syncCoordinator.reset();
    DLDatabaseManager::instance().clearSyncContext();
    DLDatabaseManager::instance().closeDatabase();

    const QStringList accountDatabaseFiles{
        m_databasePath,
        m_databasePath + QStringLiteral("-wal"),
        m_databasePath + QStringLiteral("-shm"),
        m_databasePath + QStringLiteral("-journal"),
    };
    for (const QString& path : accountDatabaseFiles) {
        if (QFileInfo::exists(path) && !QFile::remove(path)) {
            setAuthBusy(false);
            setLastError(tr("Could not remove this account's local data. Please try again."));
            qCWarning(dlAuth).noquote() << "local_account_cleanup_failure"
                                        << "phase=database_removal";
            return false;
        }
    }

    if (!m_authService->clearSavedSession()) {
        setAuthBusy(false);
        setLastError(m_authService->lastError());
        qCWarning(dlAuth).noquote() << "local_account_cleanup_failure"
                                    << "phase=session_or_device_identity";
        return false;
    }

    m_wordService = std::make_unique<DLWordService>(DLDatabaseManager::instance());
    m_groupService = std::make_unique<DLGroupService>(DLDatabaseManager::instance());
    m_quizService = std::make_unique<DLQuizService>(DLDatabaseManager::instance());
    m_selectedWordId.clear();
    m_selectedGroupId.clear();
    m_wordSavedNotification = false;
    m_syncRequestedDuringCycle = false;
    m_freshInstallBootstrapInProgress = false;
    m_freshInstallBootstrapCreatedDatabase = false;
    m_recoveryInProgress = false;
    setAuthBusy(false);
    setAuthState(QStringLiteral("authentication_required"));
    navigateTo(AuthPage);
    emit selectedWordIdChanged();
    emit selectedGroupIdChanged();
    emit syncStatusChanged();
    qCInfo(dlAuth) << "local_account_cleanup_result"
                   << "outcome=success database_removed=1 session_cleared=1 device_identity_cleared=1";
    return true;
}

bool DLAppStateManager::syncBusy() const
{
    return m_syncCoordinator && m_syncCoordinator->syncInProgress();
}

QString DLAppStateManager::syncError() const
{
    return m_syncCoordinator ? m_syncCoordinator->userFacingError() : QString();
}

QString DLAppStateManager::syncStatus() const
{
    if (syncBusy()) {
        return tr("Syncing…");
    }
    if (!m_networkAvailable) {
        return tr("Offline — sync resumes when connected.");
    }
    if (!m_authService || !m_authService->hasSessionCredentials() || !m_authService->hasRegisteredDevice()) {
        return tr("Sign in to sync. Your changes remain on this device.");
    }
    return tr("Sync runs automatically.");
}

bool DLAppStateManager::requestManualSync()
{
    const bool requested = requestActiveSync(QStringLiteral("manual"));
    if (!requested) {
        setLastError(QStringLiteral("Sync is unavailable while offline, inactive or unauthenticated."));
    }
    return requested;
}

void DLAppStateManager::setApplicationActive(bool active)
{
    if (m_applicationActive == active) {
        return;
    }

    m_applicationActive = active;
    qCInfo(dlSync).noquote() << "application_activity_changed"
                             << "active=" + QString::number(active);
    emit applicationActivityChanged(active);
    if (m_applicationActive) {
        requestActiveSync(QStringLiteral("application_resumed"));
    }
}

void DLAppStateManager::setNetworkAvailable(bool available)
{
    if (m_networkAvailable == available) {
        return;
    }

    m_networkAvailable = available;
    qCInfo(dlNetwork).noquote() << "network_reachability_changed"
                                << "available=" + QString::number(available);
    emit syncStatusChanged();
    if (m_networkAvailable) {
        requestActiveSync(QStringLiteral("network_restored"));
    }
}

QVariantList DLAppStateManager::availableGroups()
{
    const QVariantList groups = m_groupService->availableGroups();
    setLastError(m_groupService->lastError());
    return groups;
}

QString DLAppStateManager::createGroup(const QString& name, const QString& colorHex, const QString& iconKey)
{
    const QString newId = m_groupService->createGroup(name, colorHex, iconKey);
    setLastError(m_groupService->lastError());
    if (!newId.isEmpty()) {
        emit groupsChanged();
        emit wordsChanged();
        requestActiveSync();
    }
    return newId;
}

bool DLAppStateManager::updateGroup(const QString& syncId, const QString& name, const QString& colorHex, const QString& iconKey)
{
    const bool success = m_groupService->updateGroup(syncId, name, colorHex, iconKey);
    setLastError(m_groupService->lastError());
    if (success) {
        emit groupsChanged();
        emit wordsChanged();
        requestActiveSync();
    }
    return success;
}

bool DLAppStateManager::deleteGroup(const QString& syncId)
{
    const bool success = m_groupService->deleteGroup(syncId);
    setLastError(m_groupService->lastError());
    if (success) {
        emit groupsChanged();
        emit wordsChanged();
        requestActiveSync();
    }
    return success;
}

QVariantList DLAppStateManager::loadWords(const QString& sortMode, const QString& groupSyncId)
{
    const QVariantList words = m_wordService->loadWords(sortMode, groupSyncId);
    setLastError(m_wordService->lastError());
    return words;
}

QVariantList DLAppStateManager::searchWords(const QString& query, const QString& sortMode, const QString& groupSyncId)
{
    const QVariantList words = m_wordService->searchWords(query, sortMode, groupSyncId);
    setLastError(m_wordService->lastError());
    return words;
}

int DLAppStateManager::wordCount(const QString& groupSyncId)
{
    const int count = m_wordService->wordCount(groupSyncId);
    setLastError(m_wordService->lastError());
    return count;
}

int DLAppStateManager::groupCount()
{
    const int count = m_groupService->groupCount();
    setLastError(m_groupService->lastError());
    return count;
}

qint64 DLAppStateManager::databaseSize()
{
    return databaseStats().value(QStringLiteral("db_size_bytes"), -1).toLongLong();
}

QVariantMap DLAppStateManager::databaseStats()
{
    const QVariantMap stats = DLDatabaseManager::instance().getDatabaseStats();
    setLastError(QString());
    return stats;
}

QVariantMap DLAppStateManager::wordById(const QString& syncId)
{
    const QVariantMap word = m_wordService->wordById(syncId);
    setLastError(m_wordService->lastError());
    return word;
}

QString DLAppStateManager::createWord(const QVariantMap& wordData)
{
    const QString newId = m_wordService->createWord(wordData);
    setLastError(m_wordService->lastError());
    if (!newId.isEmpty()) {
        emit wordsChanged();
        requestActiveSync();
    }
    return newId;
}

bool DLAppStateManager::updateWord(const QString& syncId, const QVariantMap& wordData)
{
    const bool success = m_wordService->updateWord(syncId, wordData);
    setLastError(m_wordService->lastError());
    if (success) {
        emit wordsChanged();
        requestActiveSync();
    }
    return success;
}

bool DLAppStateManager::deleteWord(const QString& syncId)
{
    const bool success = m_wordService->deleteWord(syncId);
    setLastError(m_wordService->lastError());
    if (success) {
        if (m_selectedWordId == syncId) {
            setSelectedWordId(QString());
        }
        emit wordsChanged();
        requestActiveSync();
    }
    return success;
}

bool DLAppStateManager::removeWordFromGroup(const QString& wordSyncId, const QString& groupSyncId)
{
    const QString wordId = wordSyncId.trimmed();
    const QString groupId = groupSyncId.trimmed();
    QVariantMap word = m_wordService->wordById(wordId);
    if (word.isEmpty() || wordId.isEmpty() || groupId.isEmpty()) {
        setLastError(word.isEmpty() ? m_wordService->lastError() : QStringLiteral("Invalid word or group id."));
        return false;
    }

    QStringList memberships = word.value(QStringLiteral("group_ids")).toStringList();
    if (!memberships.removeOne(groupId)) {
        setLastError(QStringLiteral("Word is not in this group."));
        return false;
    }
    return commitWordGroupMemberships(wordId, memberships);
}

bool DLAppStateManager::addWordToGroup(const QString& wordSyncId, const QString& groupSyncId)
{
    const QString wordId = wordSyncId.trimmed();
    const QString groupId = groupSyncId.trimmed();
    QVariantMap word = m_wordService->wordById(wordId);
    if (word.isEmpty() || wordId.isEmpty() || groupId.isEmpty()) {
        setLastError(word.isEmpty() ? m_wordService->lastError() : QStringLiteral("Invalid word or group id."));
        return false;
    }

    QStringList memberships = word.value(QStringLiteral("group_ids")).toStringList();
    if (memberships.contains(groupId)) {
        setLastError(QString());
        return true;
    }
    if (memberships.size() >= 4) {
        setLastError(QStringLiteral("A word can belong to at most four groups."));
        return false;
    }
    memberships.append(groupId);
    return commitWordGroupMemberships(wordId, memberships);
}

bool DLAppStateManager::moveWordToGroup(const QString& wordSyncId, const QString& fromGroupSyncId,
                                        const QString& toGroupSyncId)
{
    const QString wordId = wordSyncId.trimmed();
    const QString fromId = fromGroupSyncId.trimmed();
    const QString toId = toGroupSyncId.trimmed();
    if (wordId.isEmpty() || fromId.isEmpty() || toId.isEmpty() || fromId == toId) {
        setLastError(QStringLiteral("Choose a different destination group."));
        return false;
    }

    const QVariantMap word = m_wordService->wordById(wordId);
    if (word.isEmpty()) {
        setLastError(m_wordService->lastError());
        return false;
    }

    QStringList memberships = word.value(QStringLiteral("group_ids")).toStringList();
    if (!memberships.removeOne(fromId)) {
        setLastError(QStringLiteral("Word is not in the source group."));
        return false;
    }
    if (!memberships.contains(toId)) {
        memberships.append(toId);
    }
    return commitWordGroupMemberships(wordId, memberships);
}

bool DLAppStateManager::commitWordGroupMemberships(const QString& wordSyncId, const QStringList& groupSyncIds)
{
    QVariantMap word = m_wordService->wordById(wordSyncId);
    if (word.isEmpty()) {
        setLastError(m_wordService->lastError());
        return false;
    }

    QVariantList memberships;
    for (const QString& value : groupSyncIds) {
        const QString id = value.trimmed();
        if (!id.isEmpty() && !memberships.contains(id)) {
            memberships.append(id);
        }
    }
    if (memberships.size() > 4) {
        setLastError(QStringLiteral("A word can belong to at most four groups."));
        return false;
    }

    word.insert(QStringLiteral("group_ids"), memberships);
    word.remove(QStringLiteral("group_id"));
    word.remove(QStringLiteral("group_sync_id"));
    word.remove(QStringLiteral("groupSyncId"));
    const bool success = m_wordService->updateWord(wordSyncId, word);
    setLastError(m_wordService->lastError());
    if (success) {
        emit wordsChanged();
        emit groupsChanged();
        requestActiveSync();
    }
    return success;
}

bool DLAppStateManager::requireOpenAccountDatabase()
{
    if (!m_databasePath.isEmpty() && DLDatabaseManager::instance().databasePath() == m_databasePath) {
        return true;
    }
    setLastError(tr("Sign in to the local account first."));
    return false;
}

bool DLAppStateManager::exportVocabularyDatabase()
{
    if (!requireOpenAccountDatabase()) {
        return false;
    }
    QString exportedPath;
    QString error;
    const bool success = DLDatabaseExportService().exportVocabularyDatabase(m_databasePath, &exportedPath, &error);
    setLastError(success ? QString() : error);
    return success;
}

bool DLAppStateManager::exportDatabase(const QString& targetPath)
{
    if (!requireOpenAccountDatabase()) {
        return false;
    }
    const QString destinationPath = localPathFromUrlOrPath(targetPath);
    if (destinationPath.isEmpty()) {
        setLastError(QStringLiteral("Choose a destination file."));
        qCWarning(dlApp) << "Database export rejected: empty destination";
        return false;
    }

    QString error;
    const bool success = DLDatabaseExportService().exportDatabaseToPath(m_databasePath, destinationPath, &error);
    setLastError(success ? QString() : error);
    return success;
}

bool DLAppStateManager::importDatabaseReplace(const QString& sourcePath)
{
    if (!requireOpenAccountDatabase()) {
        return false;
    }
    const QString importPath = localPathFromUrlOrPath(sourcePath);
    if (importPath.isEmpty()) {
        setLastError(QStringLiteral("Choose a database file to import."));
        qCWarning(dlApp) << "Database replace import rejected: empty source";
        return false;
    }

    const QFileInfo importInfo(importPath);
    if (!importInfo.exists() || !importInfo.isFile()) {
        setLastError(QStringLiteral("Import file not found."));
        qCWarning(dlApp) << "Database replace import failed: source file not found";
        return false;
    }

    if (QDir::cleanPath(importInfo.absoluteFilePath()) == QDir::cleanPath(m_databasePath)) {
        setLastError(QStringLiteral("Choose a different database file to import."));
        qCWarning(dlApp) << "Database replace import rejected: source matches current database";
        return false;
    }

    QTemporaryDir directory;
    const QString snapshot = directory.filePath(QStringLiteral("backup.sqlite"));
    if (!directory.isValid() || !copyAccountBackup(importPath, snapshot, m_authService->userId())) {
        setLastError(tr("Choose a backup belonging to this account."));
        return false;
    }

    QFile source(snapshot);
    QSaveFile replacement(m_databasePath);
    if (!source.open(QIODevice::ReadOnly) || !replacement.open(QIODevice::WriteOnly)) {
        setLastError(tr("Unable to prepare database replacement."));
        return false;
    }
    while (!source.atEnd()) {
        const QByteArray chunk = source.read(64 * 1024);
        if (chunk.isEmpty() || replacement.write(chunk) != chunk.size()) {
            setLastError(tr("Unable to copy imported database."));
            return false;
        }
    }

    auto& database = DLDatabaseManager::instance();
    database.closeDatabase();
    const bool replaced = replacement.commit();
    if (!database.openDatabase(m_databasePath) || !database.verifyOrBindAccount(m_authService->userId())) {
        setLastError(database.lastError());
        database.closeDatabase();
        database.clearSyncContext();
        return false;
    }
    if (!replaced) {
        setLastError(tr("Unable to replace the current database."));
        return false;
    }

    setSelectedWordId(QString());
    setLastError(QString());
    emit wordsChanged();
    emit groupsChanged();
    emit quizStateChanged();
    return true;
}

bool DLAppStateManager::importDatabaseMerge(const QString& sourcePath)
{
    if (!requireOpenAccountDatabase()) {
        return false;
    }
    const QString importPath = localPathFromUrlOrPath(sourcePath);
    if (importPath.isEmpty()) {
        setLastError(QStringLiteral("Choose a database file to merge."));
        qCWarning(dlApp) << "Database merge import rejected: empty source";
        return false;
    }

    if (QFileInfo(importPath) == QFileInfo(m_databasePath)) {
        setLastError(tr("Choose a different database file to merge."));
        return false;
    }
    QTemporaryDir directory;
    const QString snapshot = directory.filePath(QStringLiteral("backup.sqlite"));
    if (!directory.isValid() || !copyAccountBackup(importPath, snapshot, m_authService->userId())) {
        setLastError(tr("Choose a backup belonging to this account."));
        return false;
    }
    const bool success = DLDatabaseManager::instance().importDatabaseMerge(snapshot);
    setLastError(success ? QString() : DLDatabaseManager::instance().lastError());
    if (success) {
        emit wordsChanged();
        emit groupsChanged();
    }
    return success;
}

bool DLAppStateManager::deleteAllData()
{
    const bool success = DLDatabaseManager::instance().deleteAllData();
    setLastError(success ? QString() : DLDatabaseManager::instance().lastError());
    if (success) {
        setSelectedWordId(QString());
        m_quizService->resetQuiz();
        emit wordsChanged();
        emit groupsChanged();
        emit quizStateChanged();
    }
    return success;
}

bool DLAppStateManager::takeWordSavedNotification()
{
    const bool pending = m_wordSavedNotification;
    m_wordSavedNotification = false;
    return pending;
}

void DLAppStateManager::openWordDetails(const QString& syncId, bool changesSaved)
{
    if (syncId.trimmed().isEmpty()) {
        setLastError(QStringLiteral("Invalid word id."));
        return;
    }

    m_wordSavedNotification = changesSaved;
    setSelectedWordId(syncId.trimmed());
    setLastError(QString());
    navigateTo(WordDetails);
}

void DLAppStateManager::openEditWord(const QString& syncId)
{
    if (syncId.trimmed().isEmpty()) {
        setLastError(QStringLiteral("Invalid word id."));
        return;
    }

    setSelectedWordId(syncId.trimmed());
    setLastError(QString());
    navigateTo(AddEditWordPage);
}

QVariantList DLAppStateManager::availableQuizModes()
{
    const QVariantList modes = m_quizService->availableQuizModes();
    setLastError(m_quizService->lastError());
    return modes;
}

QVariantMap DLAppStateManager::quizHomeData()
{
    const QVariantMap data = m_quizService->quizHomeData();
    setLastError(m_quizService->lastError());
    return data;
}

int DLAppStateManager::availableQuizQuestionCount(const QString& type, const QString& groupSyncId, const QString& partOfSpeech)
{
    const int count = m_quizService->availableQuizQuestionCount(type, groupSyncId, partOfSpeech);
    setLastError(m_quizService->lastError());
    return count;
}

int DLAppStateManager::availableTranslationQuizQuestionCount(const QStringList& groupSyncIds,
                                                             const QStringList& partsOfSpeech,
                                                             const QStringList& learningStates)
{
    const int count = m_quizService->availableTranslationQuizQuestionCount(
        groupSyncIds,
        partsOfSpeech,
        learningStates);
    setLastError(m_quizService->lastError());
    return count;
}

int DLAppStateManager::availableArticleQuizQuestionCount(const QStringList& groupSyncIds,
                                                         const QStringList& learningStates)
{
    const int count = m_quizService->availableArticleQuizQuestionCount(groupSyncIds, learningStates);
    setLastError(m_quizService->lastError());
    return count;
}

QString DLAppStateManager::selectedQuizType() const
{
    return m_quizService->selectedQuizType();
}

bool DLAppStateManager::canStartQuiz(const QString& type, const QString& groupSyncId, int questionCount, const QString& partOfSpeech)
{
    const bool success = m_quizService->canStartQuiz(type, groupSyncId, questionCount, partOfSpeech);
    setLastError(m_quizService->lastError());
    return success;
}

bool DLAppStateManager::startQuiz(const QString& type, const QString& groupSyncId, int questionCount, const QString& partOfSpeech)
{
    const bool success = m_quizService->startQuiz(type, groupSyncId, questionCount, partOfSpeech);
    setLastError(m_quizService->lastError());
    if (success) {
        emit quizStateChanged();
        navigateTo(m_quizService->activeQuizType() == QStringLiteral("article")
                       ? ArticleQuizSessionPage
                       : TranslationQuizSessionPage);
    }
    return success;
}

bool DLAppStateManager::canStartTranslationQuiz(const QStringList& groupSyncIds,
                                                const QStringList& partsOfSpeech,
                                                const QStringList& learningStates,
                                                int questionCount,
                                                const QString& direction)
{
    const bool success = m_quizService->canStartTranslationQuiz(
        groupSyncIds,
        partsOfSpeech,
        learningStates,
        questionCount,
        direction);
    setLastError(m_quizService->lastError());
    return success;
}

bool DLAppStateManager::canStartArticleQuiz(const QStringList& groupSyncIds,
                                            const QStringList& learningStates,
                                            int questionCount)
{
    const bool success = m_quizService->canStartArticleQuiz(
        groupSyncIds,
        learningStates,
        questionCount);
    setLastError(m_quizService->lastError());
    return success;
}

bool DLAppStateManager::startTranslationQuiz(const QStringList& groupSyncIds,
                                             const QStringList& partsOfSpeech,
                                             const QStringList& learningStates,
                                             int questionCount,
                                             const QString& direction)
{
    const bool success = m_quizService->startTranslationQuiz(
        groupSyncIds,
        partsOfSpeech,
        learningStates,
        questionCount,
        direction);
    setLastError(m_quizService->lastError());
    if (success) {
        emit quizStateChanged();
        navigateTo(TranslationQuizSessionPage);
    }
    return success;
}

bool DLAppStateManager::startArticleQuiz(const QStringList& groupSyncIds,
                                         const QStringList& learningStates,
                                         int questionCount)
{
    const bool success = m_quizService->startArticleQuiz(
        groupSyncIds,
        learningStates,
        questionCount);
    setLastError(m_quizService->lastError());
    if (success) {
        emit quizStateChanged();
        navigateTo(ArticleQuizSessionPage);
    }
    return success;
}

bool DLAppStateManager::startDefaultQuiz(const QString& type)
{
    const bool success = m_quizService->startDefaultQuiz(type);
    setLastError(m_quizService->lastError());
    if (success) {
        emit quizStateChanged();
        navigateTo(m_quizService->activeQuizType() == QStringLiteral("article")
                       ? ArticleQuizSessionPage
                       : TranslationQuizSessionPage);
    }
    return success;
}

bool DLAppStateManager::clearQuizScore(const QString& wordSyncId)
{
    const bool success = m_quizService->clearReviewStats(wordSyncId);
    setLastError(m_quizService->lastError());
    if (success) {
        emit wordsChanged();
        requestActiveSync();
    }
    return success;
}

QVariantMap DLAppStateManager::currentQuizQuestion() const
{
    return m_quizService->session().currentQuestion();
}

QVariantMap DLAppStateManager::submitQuizAnswer(const QString& answer)
{
    const QVariantMap question = m_quizService->session().submitAnswer(answer);
    setLastError(m_quizService->lastError());
    if (!question.isEmpty()) {
        emit wordsChanged();
        emit quizStateChanged();
        requestActiveSync();
    }
    return question;
}

bool DLAppStateManager::nextQuizQuestion()
{
    const bool advanced = m_quizService->session().nextQuestion();
    setLastError(m_quizService->session().lastError().isEmpty()
                     ? m_quizService->lastError()
                     : m_quizService->session().lastError());
    emit quizStateChanged();
    if (!advanced && m_quizService->session().isFinished()) {
        if (m_quizService->session().progress().value(QStringLiteral("answered")).toInt() > 0) {
            requestActiveSync(QStringLiteral("learning_day_completed"));
        }
        navigateTo(QuizResults);
    }
    return advanced;
}

QVariantMap DLAppStateManager::quizProgress() const
{
    return m_quizService->session().progress();
}

QVariantMap DLAppStateManager::quizResult() const
{
    return m_quizService->session().result();
}

QVariantMap DLAppStateManager::learningStreakState(int recentDateLimit) const
{
    return DLLearningDayRepository(DLDatabaseManager::instance()).streakState(recentDateLimit);
}

bool DLAppStateManager::retryQuiz()
{
    const bool success = m_quizService->retryQuiz();
    setLastError(m_quizService->lastError());
    if (!success) {
        return false;
    }

    emit quizStateChanged();
    navigateTo(m_quizService->activeQuizType() == QStringLiteral("article")
                   ? ArticleQuizSessionPage
                   : TranslationQuizSessionPage);
    return true;
}

void DLAppStateManager::resetQuiz()
{
    m_quizService->resetQuiz();
    setLastError(m_quizService->lastError());
    emit quizStateChanged();
}

void DLAppStateManager::navigateTo(const DLScreen &screen)
{
    if (m_currentScreen == screen) {
        return;
    }

    m_currentScreen = screen;
    emit currentScreenChanged();
}

void DLAppStateManager::setLastError(const QString& error)
{
    if (m_lastError == error) {
        return;
    }

    m_lastError = error;
    emit lastErrorChanged();
}

void DLAppStateManager::setSelectedWordId(const QString& syncId)
{
    if (m_selectedWordId == syncId) {
        return;
    }

    m_selectedWordId = syncId;
    emit selectedWordIdChanged();
}

void DLAppStateManager::setAuthState(const QString& authState)
{
    if (m_authState == authState) {
        return;
    }

    m_authState = authState;
    emit authStateChanged();
}

void DLAppStateManager::setAuthBusy(bool authBusy)
{
    if (m_authBusy == authBusy) {
        return;
    }

    m_authBusy = authBusy;
    emit authBusyChanged();
}

bool DLAppStateManager::requestActiveSync(const QString& reason)
{
    if (!m_applicationActive || !m_networkAvailable || !m_authService || !m_syncCoordinator) {
        qCDebug(dlSync).noquote() << "sync_trigger_skipped"
                                  << "reason=" + reason
                                  << "application_active=" + QString::number(m_applicationActive)
                                  << "network_available=" + QString::number(m_networkAvailable)
                                  << "auth_service=" + QString::number(m_authService != nullptr)
                                  << "coordinator=" + QString::number(m_syncCoordinator != nullptr);
        return false;
    }

    const std::optional<DLAuthSession> session = m_authService->currentSession();
    if (!session.has_value() || !session->hasSessionCredentials() || !session->hasRegisteredDevice()) {
        qCWarning(dlSync).noquote() << "sync_trigger_skipped"
                                    << "reason=" + reason
                                    << "code=session_or_device_unavailable";
        return false;
    }

    if (m_syncCoordinator->syncInProgress()) {
        m_syncRequestedDuringCycle = true;
        qCInfo(dlSync).noquote() << "sync_trigger_queued"
                                 << "reason=" + reason;
        return true;
    }

    m_syncRequestedDuringCycle = false;
    qCInfo(dlSync).noquote() << "sync_trigger_started"
                             << "reason=" + reason;
    if (!m_syncCoordinator->startSync(session.value())) {
        setLastError(m_syncCoordinator->lastError());
        qCWarning(dlSync).noquote() << "sync_trigger_terminal_failure"
                                    << "reason=" + reason
                                    << "technical_error=" + m_syncCoordinator->lastError();
        return false;
    }
    return true;
}

void DLAppStateManager::handleSyncFinished(bool success)
{
    if (m_freshInstallBootstrapInProgress) {
        const QString bootstrapError = tr("Signed in, but could not prepare your vocabulary. Check your connection and sign in to try again.");
        m_freshInstallBootstrapInProgress = false;
        m_syncRequestedDuringCycle = false;
        if (success) {
            qCInfo(dlSync) << "bootstrap_terminal_success" << "phase=first_sync";
            m_freshInstallBootstrapCreatedDatabase = false;
            emit groupsChanged();
            emit wordsChanged();
            emit quizStateChanged();
            setAuthState(QStringLiteral("authenticated_session"));
            enterFreeCoreAfterAuthenticatedStartup(false);
            return;
        }

        setAuthBusy(false);
        qCWarning(dlSync).noquote() << "bootstrap_terminal_failure"
                                    << "phase=first_sync"
                                    << "technical_error=" + (m_syncCoordinator ? m_syncCoordinator->lastError() : QString());
        setLastError(bootstrapError);
        discardFailedFreshInstallBootstrap();
        setAuthState(QStringLiteral("authentication_required"));
        navigateTo(AuthPage);
        return;
    }

    if (!success || !m_syncRequestedDuringCycle) {
        m_syncRequestedDuringCycle = false;
        return;
    }

    m_syncRequestedDuringCycle = false;
    requestActiveSync(QStringLiteral("queued_follow_up"));
}

QString DLAppStateManager::localPathFromUrlOrPath(const QString& value) const
{
    const QString trimmedValue = value.trimmed();
    if (trimmedValue.isEmpty()) {
        return QString();
    }

    const QUrl url(trimmedValue);
    if (url.isValid() && url.isLocalFile()) {
        return url.toLocalFile();
    }

    return trimmedValue;
}
