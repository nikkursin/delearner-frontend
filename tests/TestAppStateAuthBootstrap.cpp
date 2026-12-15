#include <QtTest>
#include <QScopeGuard>

#include <QFile>
#include <QHostAddress>
#include <QJsonArray>
#include <QJsonDocument>
#include <QJsonObject>
#include <QTcpServer>
#include <QTcpSocket>
#include <QTemporaryDir>
#include <QUrl>

#include <memory>

#include "Auth/DLAuthSessionStore.h"
#include "Managers/DLAppStateManager.h"
#include "Managers/DLDatabaseManager.h"
#include "Repositories/DLWordRepository.h"
#include "Repositories/DLReviewStatsRepository.h"

void setTestVaultAvailable(bool);

class TestAppStateAuthBootstrap : public QObject
{
    Q_OBJECT

private slots:
    void syncPresentation_data();
    void syncPresentation();
    void readableSignInFailure_data();
    void readableSignInFailure();

    void homeRouteCanBeSelected();
    void freshInstallRoutesToOnboardingWithoutOpeningDatabase();
    void onboardingCompletionPersistsAcrossLaunches();
    void unfinishedOnboardingReappears();
    void onboardingSaveFailureAllowsRetry();
    void priorSuccessfulAuthenticationOpensFreeCore();
    void freshAuthenticatedInstallBootstrapsBeforeOpeningFreeCore_data();
    void freshAuthenticatedInstallBootstrapsBeforeOpeningFreeCore();
    void failedFreshBootstrapReturnsToRecoverableAuthenticationState();
    void mismatchedCachedSessionKeepsDatabaseLocked();
    void partialRestoreRequiresDatabaseOwner_data();
    void partialRestoreRequiresDatabaseOwner();
    void activeConnectedStartupPullsRemoteChangesWithoutPolling();
    void activeConnectedLocalMutationStartsQueuedSync();
    void resumeStartsOneSyncAfterInactiveStartup();
    void networkRestorationStartsOneSyncAfterOfflineStartup();
    void overlappingResumeAndNetworkRestorationCoalesceOneFollowUpSync();
    void manualDiagnosticSyncUsesExistingCoordinator();
    void offlineManualSyncDoesNotBypassNetworkRestoration();
    void repeatedManualDiagnosticTriggersCoalesceOneFollowUpSync();
    void invalidSessionStopsRetriesAndResumesPreservedOutboxAfterReauthentication();
    void differentAccountRecoveryIsRejectedBeforeDeviceRegistration();
    void pendingOutboxRefusesSignOutWithoutDeletingLocalState();
    void rejectedSessionWithoutPendingWorkSignsOutLocally();
    void vaultFailurePreservesLocalAccount();
    void pendingMutationDuringLogoutSurvivesRevocation();
    void failedRemoteSignOutPreservesLocalAccount_data();
    void failedRemoteSignOutPreservesLocalAccount();
    void safeSignOutClearsLocalAccountAndNextAccountBootstrapsIsolatedState();
    void wordSavedNotificationIsConsumedOnce();
    void wordEditPreservesReviewStatistics();
    void groupEditorPersistsMetadataAndPreservesWordsOnDelete();
    void groupDetailsMembershipActionsAreAtomicAndBounded();
    void groupLoadFailureIsNotReportedAsEmptySuccess();
    void internalExportReplaceRestoresDatabaseState();
    void internalExportMergeRetainsVocabularyRelationships();
    void internalImportRejectsMissingAndSameDatabaseWithoutChanges();

};

namespace {
DLAuthSession registeredSession()
{
    DLAuthSession session;
    session.userId = QStringLiteral("df5cb428-b235-4b56-9a21-137f1169015b");
    session.email = QStringLiteral("learner@example.com");
    session.sessionToken = QStringLiteral("cached-token");
    session.deviceId = QStringLiteral("6a521372-48d8-4fd4-a474-a77a0fc2cdcb");
    session.priorSuccessfulAuthentication = true;
    return session;
}

QByteArray readHttpRequest(QTcpSocket* socket)
{
    QByteArray request;
    int contentLength = 0;
    qsizetype headerEnd = -1;

    for (int attempt = 0; attempt < 100; ++attempt) {
        if (socket->bytesAvailable() == 0) {
            // The in-process client also needs this thread to dispatch network events.
            QTest::qWait(20);
        }
        request.append(socket->readAll());

        headerEnd = request.indexOf("\r\n\r\n");
        if (headerEnd >= 0 && contentLength == 0) {
            const QList<QByteArray> headerLines = request.left(headerEnd).split('\n');
            for (QByteArray line : headerLines) {
                line = line.trimmed();
                if (line.toLower().startsWith("content-length:")) {
                    contentLength = line.mid(QByteArray("content-length:").size()).trimmed().toInt();
                    break;
                }
            }
        }

        if (headerEnd >= 0 && request.size() >= headerEnd + 4 + contentLength) {
            return request;
        }
    }

    return request;
}

QJsonObject httpJsonBody(const QByteArray& request)
{
    const qsizetype headerEnd = request.indexOf("\r\n\r\n");
    return headerEnd >= 0 ? QJsonDocument::fromJson(request.mid(headerEnd + 4)).object() : QJsonObject();
}

void writeJsonResponse(QTcpSocket* socket, int statusCode, const QJsonObject& object)
{
    const QByteArray body = QJsonDocument(object).toJson(QJsonDocument::Compact);
    const QByteArray response = QByteArray("HTTP/1.1 ")
        + QByteArray::number(statusCode)
        + QByteArray(" OK\r\nContent-Type: application/json\r\nContent-Length: ")
        + QByteArray::number(body.size())
        + QByteArray("\r\nConnection: close\r\n\r\n")
        + body;
    socket->write(response);
    socket->flush();
    socket->disconnectFromHost();
}

void writeEmptyPullResponse(QTcpSocket* socket)
{
    writeJsonResponse(socket, 200, QJsonObject{
        { QStringLiteral("events"), QJsonArray{} },
        { QStringLiteral("nextSequence"), 0 },
        { QStringLiteral("hasMore"), false },
        { QStringLiteral("cursorGapDetected"), false },
        { QStringLiteral("firstAvailableSequence"), 0 }
    });
}

bool createExistingLocalDatabase(const QString& databasePath)
{
    DLDatabaseManager::instance().closeDatabase();
    const bool opened = DLDatabaseManager::instance().openDatabase(databasePath);
    DLDatabaseManager::instance().closeDatabase();
    return opened;
}

bool createPopulatedPreAuthenticationDatabase(const QString& databasePath)
{
    constexpr auto groupId = "6c26e34c-c78f-4ccb-a25a-922b37293284";
    constexpr auto wordId = "20d07f3d-5332-4808-9d25-ab7d0fa2232e";
    constexpr qint64 createdAt = 1767268800;

    auto& database = DLDatabaseManager::instance();
    database.clearSyncContext();
    database.closeDatabase();
    if (!database.openDatabase(databasePath)) {
        return false;
    }
    const bool populated = database.executeSqlBatch({
        { QStringLiteral(R"(
            INSERT INTO groups (sync_id, name, color_hex, icon_key, created_at, updated_at)
            VALUES (:sync_id, 'Travel', '#3366CC', 'travel', :created_at, :created_at);
        )"), {{ QStringLiteral(":sync_id"), QString::fromLatin1(groupId) },
              { QStringLiteral(":created_at"), createdAt }} },
        { QStringLiteral(R"(
            INSERT INTO words
                (sync_id, german_word, normalized_german_word, part_of_speech,
                 native_translation, normalized_native_translation, group_id, group_sync_id,
                 created_at, updated_at)
            SELECT :sync_id, 'die Reise', 'die reise', 'noun', 'journey', 'journey',
                   id, groups.sync_id, :created_at, :created_at
            FROM groups WHERE sync_id = :group_sync_id;
        )"), {{ QStringLiteral(":sync_id"), QString::fromLatin1(wordId) },
              { QStringLiteral(":group_sync_id"), QString::fromLatin1(groupId) },
              { QStringLiteral(":created_at"), createdAt }} },
        { QStringLiteral(R"(
            INSERT INTO word_group_memberships (word_id, group_id, group_sync_id)
            SELECT words.id, groups.id, groups.sync_id
            FROM words, groups
            WHERE words.sync_id = :word_sync_id AND groups.sync_id = :group_sync_id;
        )"), {{ QStringLiteral(":word_sync_id"), QString::fromLatin1(wordId) },
              { QStringLiteral(":group_sync_id"), QString::fromLatin1(groupId) }} },
        { QStringLiteral(R"(
            INSERT INTO word_review_stats
                (word_id, word_sync_id, correct_answers, wrong_answers, ease_factor,
                 interval_days, updated_at)
            SELECT id, sync_id, 3, 1, 2.5, 2, :created_at
            FROM words WHERE sync_id = :word_sync_id;
        )"), {{ QStringLiteral(":word_sync_id"), QString::fromLatin1(wordId) },
              { QStringLiteral(":created_at"), createdAt }} },
    });
    database.closeDatabase();
    return populated;
}

QJsonObject emptyBootstrapResponse(qint64 serverSequence)
{
    QJsonObject state;
    state.insert(QStringLiteral("groups"), QJsonArray{});
    state.insert(QStringLiteral("words"), QJsonArray{});
    state.insert(QStringLiteral("reviewStats"), QJsonArray{});
    state.insert(QStringLiteral("learningSettings"), QJsonArray{});
    state.insert(QStringLiteral("learningDays"), QJsonArray{});
    state.insert(QStringLiteral("tombstones"), QJsonArray{});

    QJsonObject response;
    response.insert(QStringLiteral("serverSequence"), serverSequence);
    response.insert(QStringLiteral("state"), state);
    return response;
}
}

void TestAppStateAuthBootstrap::homeRouteCanBeSelected()
{
    DLAppStateManager manager;
    QSignalSpy routeSpy(&manager, &DLAppStateManager::currentScreenChanged);

    manager.goHomePage();
    QCOMPARE(manager.currentScreen(), DLAppStateManager::HomePage);
    QCOMPARE(routeSpy.count(), 1);

    manager.goSettingsPage();
    QCOMPARE(manager.currentScreen(), DLAppStateManager::SettingsPage);
    manager.goHomePage();
    QCOMPARE(manager.currentScreen(), DLAppStateManager::HomePage);
    QCOMPARE(routeSpy.count(), 3);

    manager.goHomePage();
    QCOMPARE(routeSpy.count(), 3);
}

void TestAppStateAuthBootstrap::wordEditPreservesReviewStatistics()
{
    QTemporaryDir dir;
    const QString path = dir.filePath(QStringLiteral("edit.sqlite"));
    QVERIFY(createExistingLocalDatabase(path));
    DLAuthSessionStore store(path + QStringLiteral(".auth.json"));
    QVERIFY(store.saveSuccessfulSession(registeredSession()));
    DLAppStateManager manager;
    manager.setNetworkAvailable(false);
    manager.init(path);
    const QString id = manager.createWord({
        {QStringLiteral("german_word"), QStringLiteral("schön")},
        {QStringLiteral("native_translation"), QStringLiteral("beautiful")},
        {QStringLiteral("part_of_speech"), QStringLiteral("adjective")},
        {QStringLiteral("positive_form"), QStringLiteral("schön")},
        {QStringLiteral("comparative_form"), QStringLiteral("schöner")},
        {QStringLiteral("notes"), QStringLiteral("memo")}
    });
    QVERIFY2(!id.isEmpty(), qPrintable(manager.lastError()));
    auto& database = DLDatabaseManager::instance();
    DLReviewStatsRepository reviews(database);
    QVERIFY(reviews.incrementCorrectAnswer(id));
    QVERIFY(reviews.incrementWrongAnswer(id));
    const auto before = database.selectRows(QStringLiteral("SELECT * FROM word_review_stats ORDER BY word_id"));
    auto edited = manager.wordById(id);
    edited.insert(QStringLiteral("native_translation"), QStringLiteral("beautiful, nice"));
    QVERIFY(manager.updateWord(id, edited));
    manager.openEditWord(id);
    manager.openWordDetails(id, true);
    QCOMPARE(manager.currentScreen(), DLAppStateManager::WordDetails);
    const auto reloaded = manager.wordById(id);
    QCOMPARE(reloaded.value(QStringLiteral("native_translation")).toString(), QStringLiteral("beautiful, nice"));
    QCOMPARE(reloaded.value(QStringLiteral("positive_form")).toString(), QStringLiteral("schön"));
    QCOMPARE(reloaded.value(QStringLiteral("notes")).toString(), QStringLiteral("memo"));
    QCOMPARE(database.selectRows(QStringLiteral("SELECT * FROM word_review_stats ORDER BY word_id")), before);
}

void TestAppStateAuthBootstrap::wordSavedNotificationIsConsumedOnce()
{
    DLAppStateManager manager;
    QVERIFY(!manager.takeWordSavedNotification());
    manager.openWordDetails(QStringLiteral("word"), true);
    QCOMPARE(manager.selectedWordId(), QStringLiteral("word"));
    QVERIFY(manager.takeWordSavedNotification());
    QVERIFY(!manager.takeWordSavedNotification());
    manager.openWordDetails(QStringLiteral("word"), true);
    manager.openWordDetails(QStringLiteral("other-word"));
    QVERIFY(!manager.takeWordSavedNotification());
}

void TestAppStateAuthBootstrap::freshInstallRoutesToOnboardingWithoutOpeningDatabase()
{
    QTemporaryDir dir;
    QVERIFY(dir.isValid());
    const QString databasePath = dir.filePath(QStringLiteral("delearner.sqlite"));
    DLAppStateManager manager;
    QCOMPARE(manager.currentScreen(), DLAppStateManager::StartupLoadingPage);
    manager.init(databasePath);
    QCOMPARE(manager.currentScreen(), DLAppStateManager::OnboardingPage);
    QCOMPARE(manager.authState(), QStringLiteral("authentication_required"));
    QVERIFY(!QFile::exists(databasePath));
}

void TestAppStateAuthBootstrap::onboardingCompletionPersistsAcrossLaunches()
{
    QTemporaryDir dir;
    const QString databasePath = dir.filePath(QStringLiteral("nested/delearner.sqlite"));
    {
        DLAppStateManager manager;
        manager.init(databasePath);
        QVERIFY(manager.finishOnboarding());
        QCOMPARE(manager.currentScreen(), DLAppStateManager::AuthPage);
        QVERIFY(!manager.finishOnboarding());
        QVERIFY(!QFile::exists(databasePath));
        QVERIFY(!QFile::exists(databasePath + QStringLiteral(".auth.json")));
    }
    DLAppStateManager relaunched;
    relaunched.init(databasePath);
    QCOMPARE(relaunched.currentScreen(), DLAppStateManager::AuthPage);
    QCOMPARE(relaunched.authState(), QStringLiteral("authentication_required"));
}

void TestAppStateAuthBootstrap::unfinishedOnboardingReappears()
{
    QTemporaryDir dir;
    const QString databasePath = dir.filePath(QStringLiteral("delearner.sqlite"));
    {
        DLAppStateManager manager;
        manager.init(databasePath);
    }
    DLAppStateManager relaunched;
    relaunched.init(databasePath);
    QCOMPARE(relaunched.currentScreen(), DLAppStateManager::OnboardingPage);
}

void TestAppStateAuthBootstrap::onboardingSaveFailureAllowsRetry()
{
    QTemporaryDir dir;
    const QString databasePath = dir.filePath(QStringLiteral("delearner.sqlite"));
    const QString settingsPath = databasePath + QStringLiteral(".ui.ini");
    QVERIFY(QDir().mkdir(settingsPath));
    DLAppStateManager manager;
    manager.init(databasePath);
    QVERIFY(!manager.finishOnboarding());
    QCOMPARE(manager.currentScreen(), DLAppStateManager::OnboardingPage);
    QVERIFY(!manager.lastError().isEmpty());
    QVERIFY(QDir().rmdir(settingsPath));
    QVERIFY(manager.finishOnboarding());
    QCOMPARE(manager.currentScreen(), DLAppStateManager::AuthPage);
    QVERIFY(manager.lastError().isEmpty());
}

void TestAppStateAuthBootstrap::priorSuccessfulAuthenticationOpensFreeCore()
{
    QTemporaryDir dir;
    QVERIFY(dir.isValid());
    const QString databasePath = dir.filePath(QStringLiteral("delearner.sqlite"));
    QVERIFY2(createExistingLocalDatabase(databasePath), qPrintable(DLDatabaseManager::instance().lastError()));

    DLAuthSession session;
    session.userId = QStringLiteral("df5cb428-b235-4b56-9a21-137f1169015b");
    session.email = QStringLiteral("learner@example.com");
    session.sessionToken = QStringLiteral("cached-token");

    DLAuthSessionStore store(QStringLiteral("%1.auth.json").arg(databasePath));
    QVERIFY2(store.saveSuccessfulSession(session), qPrintable(store.lastError()));

    DLAppStateManager manager;
    manager.init(databasePath);

    QCOMPARE(manager.currentScreen(), DLAppStateManager::HomePage);
    QCOMPARE(manager.authState(), QStringLiteral("authenticated_session"));
    QVERIFY(QFile::exists(databasePath));
}

void TestAppStateAuthBootstrap::freshAuthenticatedInstallBootstrapsBeforeOpeningFreeCore_data()
{
    QTest::addColumn<bool>("registration");
    QTest::newRow("register") << true;
    QTest::newRow("sign-in") << false;
}

void TestAppStateAuthBootstrap::freshAuthenticatedInstallBootstrapsBeforeOpeningFreeCore()
{
    QFETCH(bool, registration);
    QTcpServer server;
    QVERIFY(server.listen(QHostAddress::LocalHost));
    const QUrl origin(QStringLiteral("http://127.0.0.1:%1").arg(server.serverPort()));

    QTemporaryDir dir;
    QVERIFY(dir.isValid());
    const QString databasePath = dir.filePath(QStringLiteral("delearner.sqlite"));

    DLAppStateManager manager;
    manager.init(databasePath, origin);
    QVERIFY(manager.finishOnboarding());
    QCOMPARE(manager.currentScreen(), DLAppStateManager::AuthPage);

    if (registration)
        manager.registerAccount(QStringLiteral("Ada Learner"),
                                QStringLiteral("learner@example.com"),
                                QStringLiteral("correct horse battery staple"));
    else
        manager.signIn(QStringLiteral("learner@example.com"), QStringLiteral("correct horse battery staple"));

    QTRY_VERIFY(server.hasPendingConnections());
    std::unique_ptr<QTcpSocket> authSocket(server.nextPendingConnection());
    const QByteArray authRequest = readHttpRequest(authSocket.get());
    QVERIFY(authRequest.startsWith(registration ? "POST /api/v1/auth/register " : "POST /api/v1/auth/sign-in "));
    if (registration) {
        const QJsonObject body = httpJsonBody(authRequest);
        QCOMPARE(body.value(QStringLiteral("displayName")).toString(), QStringLiteral("Ada Learner"));
        QVERIFY(!body.contains(QStringLiteral("repeatPassword")));
    }
    writeJsonResponse(authSocket.get(), registration ? 201 : 200, QJsonObject{
        { QStringLiteral("userId"), registeredSession().userId },
        { QStringLiteral("sessionToken"), QStringLiteral("fresh-token") },
        { QStringLiteral("tokenType"), QStringLiteral("Bearer") },
        { QStringLiteral("displayName"), registration ? QStringLiteral("Ada Learner") : QString() }
    });

    QTRY_VERIFY(server.hasPendingConnections());
    std::unique_ptr<QTcpSocket> deviceSocket(server.nextPendingConnection());
    const QByteArray deviceRequest = readHttpRequest(deviceSocket.get());
    QVERIFY(deviceRequest.startsWith("POST /api/v1/devices/register "));
    QVERIFY(deviceRequest.toLower().contains("authorization: bearer fresh-token"));
    const QString requestedDeviceId = httpJsonBody(deviceRequest).value(QStringLiteral("deviceId")).toString();
    QVERIFY(!requestedDeviceId.isEmpty());
    writeJsonResponse(deviceSocket.get(), 201, QJsonObject{
        { QStringLiteral("deviceId"), requestedDeviceId },
        { QStringLiteral("displayName"), QStringLiteral("Laptop") }
    });

    QTRY_VERIFY(server.hasPendingConnections());
    std::unique_ptr<QTcpSocket> bootstrapSocket(server.nextPendingConnection());
    const QByteArray bootstrapRequest = readHttpRequest(bootstrapSocket.get());
    QVERIFY(bootstrapRequest.startsWith("GET /bootstrap "));
    QVERIFY(bootstrapRequest.toLower().contains("authorization: bearer fresh-token"));
    QCOMPARE(manager.currentScreen(), DLAppStateManager::StartupLoadingPage);
    QCOMPARE(manager.authState(), QStringLiteral("bootstrapping"));
    QVERIFY(manager.authBusy());
    writeJsonResponse(bootstrapSocket.get(), 200, emptyBootstrapResponse(7));

    QTRY_VERIFY(server.hasPendingConnections());
    std::unique_ptr<QTcpSocket> pullSocket(server.nextPendingConnection());
    const QByteArray pullRequest = readHttpRequest(pullSocket.get());
    QVERIFY(pullRequest.startsWith("GET /events?after=7 "));
    writeJsonResponse(pullSocket.get(), 200, QJsonObject{
        { QStringLiteral("events"), QJsonArray{} },
        { QStringLiteral("nextSequence"), 7 },
        { QStringLiteral("hasMore"), false },
        { QStringLiteral("cursorGapDetected"), false },
        { QStringLiteral("firstAvailableSequence"), 0 }
    });

    QTRY_COMPARE(manager.currentScreen(), DLAppStateManager::HomePage);
    QCOMPARE(manager.authState(), QStringLiteral("authenticated_session"));
    QCOMPARE(manager.accountDisplayName(), registration ? QStringLiteral("Ada Learner") : QString());
    QVERIFY(!manager.authBusy());
    QVERIFY(QFile::exists(databasePath));
    QCOMPARE(DLDatabaseManager::instance().remoteCursor(), qint64(7));
    QVERIFY(!server.waitForNewConnection(100));
}

void TestAppStateAuthBootstrap::failedFreshBootstrapReturnsToRecoverableAuthenticationState()
{
    QTcpServer server;
    QVERIFY(server.listen(QHostAddress::LocalHost));
    const QUrl origin(QStringLiteral("http://127.0.0.1:%1").arg(server.serverPort()));

    QTemporaryDir dir;
    QVERIFY(dir.isValid());
    const QString databasePath = dir.filePath(QStringLiteral("delearner.sqlite"));
    const QString authPath = QStringLiteral("%1.auth.json").arg(databasePath);
    const QString deviceIdentityPath = authPath + QStringLiteral(".device.json");

    DLAppStateManager manager;
    manager.init(databasePath, origin);
    QVERIFY(manager.finishOnboarding());
    manager.signIn(QStringLiteral("learner@example.com"), QStringLiteral("correct horse battery staple"));

    QTRY_VERIFY(server.hasPendingConnections());
    std::unique_ptr<QTcpSocket> authSocket(server.nextPendingConnection());
    QVERIFY(readHttpRequest(authSocket.get()).startsWith("POST /api/v1/auth/sign-in "));
    writeJsonResponse(authSocket.get(), 200, QJsonObject{
        { QStringLiteral("userId"), registeredSession().userId },
        { QStringLiteral("sessionToken"), QStringLiteral("fresh-token") },
        { QStringLiteral("tokenType"), QStringLiteral("Bearer") }
    });

    QTRY_VERIFY(server.hasPendingConnections());
    std::unique_ptr<QTcpSocket> deviceSocket(server.nextPendingConnection());
    const QByteArray deviceRequest = readHttpRequest(deviceSocket.get());
    const QString requestedDeviceId = httpJsonBody(deviceRequest).value(QStringLiteral("deviceId")).toString();
    QVERIFY(QFile::exists(deviceIdentityPath));
    writeJsonResponse(deviceSocket.get(), 201, QJsonObject{
        { QStringLiteral("deviceId"), requestedDeviceId },
        { QStringLiteral("displayName"), QStringLiteral("Laptop") }
    });

    QTRY_VERIFY(server.hasPendingConnections());
    std::unique_ptr<QTcpSocket> bootstrapSocket(server.nextPendingConnection());
    QVERIFY(readHttpRequest(bootstrapSocket.get()).startsWith("GET /bootstrap "));
    writeJsonResponse(bootstrapSocket.get(), 500, QJsonObject{
        { QStringLiteral("message"), QStringLiteral("Bootstrap unavailable.") }
    });

    QTRY_COMPARE(manager.currentScreen(), DLAppStateManager::AuthPage);
    QCOMPARE(manager.authState(), QStringLiteral("authentication_required"));
    QVERIFY(!manager.authBusy());
    QCOMPARE(manager.lastError(), QStringLiteral("Signed in, but could not prepare your vocabulary. Check your connection and sign in to try again."));
    QVERIFY(!QFile::exists(databasePath));
    QVERIFY(!QFile::exists(authPath));
    QVERIFY(!QFile::exists(deviceIdentityPath));
}

void TestAppStateAuthBootstrap::mismatchedCachedSessionKeepsDatabaseLocked()
{
    QTemporaryDir dir;
    const QString path = dir.filePath(QStringLiteral("owned.sqlite"));
    DLAuthSessionStore store(path + QStringLiteral(".auth.json"));
    const auto account = registeredSession();
    QVERIFY(createExistingLocalDatabase(path));
    QVERIFY(store.saveSuccessfulSession(account));
    {
        DLAppStateManager first;
        first.setNetworkAvailable(false);
        first.init(path);
        QVERIFY(!first.createGroup(QStringLiteral("Private")).isEmpty());
    }
    auto second = account;
    second.userId = QStringLiteral("630b91d2-8b48-47db-8910-7ee998b90221");
    QVERIFY(store.saveSuccessfulSession(second));
    DLAppStateManager manager;
    manager.setNetworkAvailable(false);
    manager.init(path);
    QCOMPARE(manager.currentScreen(), DLAppStateManager::AuthPage);
    QVERIFY(DLDatabaseManager::instance().databasePath().isEmpty());
    QVERIFY(!manager.signOut());
    QVERIFY(!store.load().has_value());
    QVERIFY(QFileInfo::exists(path));
}

void TestAppStateAuthBootstrap::partialRestoreRequiresDatabaseOwner_data()
{
    QTest::addColumn<bool>("corrupt");
    QTest::addColumn<bool>("legacy");
    QTest::addColumn<bool>("ambiguous");
    QTest::addColumn<bool>("mixed");
    QTest::newRow("missing session") << false << false << false << false;
    QTest::newRow("corrupt session") << true << false << false << false;
    QTest::newRow("migrate 1.5 with pending work") << false << true << false << false;
    QTest::newRow("unattributed legacy vocabulary") << true << true << true << false;
    QTest::newRow("partially attributed legacy vocabulary") << false << true << true << true;
}

void TestAppStateAuthBootstrap::partialRestoreRequiresDatabaseOwner()
{
    QFETCH(bool, corrupt);
    QFETCH(bool, legacy);
    QFETCH(bool, ambiguous);
    QFETCH(bool, mixed);
    QTemporaryDir dir;
    QTcpServer server;
    QVERIFY(server.listen(QHostAddress::LocalHost));
    const QUrl origin(QStringLiteral("http://127.0.0.1:%1").arg(server.serverPort()));
    const QString path = dir.filePath(QStringLiteral("restore.sqlite"));
    const QString sidecar = path + QStringLiteral(".auth.json");
    auto& db = DLDatabaseManager::instance();
    const auto account = registeredSession();
    QString groupId;
    QVariantList pending;

    if (ambiguous) {
        QVERIFY(createPopulatedPreAuthenticationDatabase(path));
    } else {
        QVERIFY(createExistingLocalDatabase(path));
        QVERIFY(DLAuthSessionStore(sidecar).saveSuccessfulSession(account));
        DLAppStateManager original;
        original.setNetworkAvailable(false);
        original.init(path);
        groupId = original.createGroup(QStringLiteral("Private group"));
        QVERIFY(!groupId.isEmpty());
        pending = db.selectRows(QStringLiteral("SELECT * FROM sync_outbox_events"));
        QCOMPARE(pending.size(), 1);
        QVERIFY(QFile::remove(sidecar));
    }
    if (legacy) {
        QVERIFY(db.openDatabase(path));
        if (mixed) {
            db.setSyncContext(account.userId, account.deviceId);
            QVERIFY(!db.insertGroup(QStringLiteral("Attributed edit")).isEmpty());
            db.clearSyncContext();
        }
        QVERIFY(db.executeSql(QStringLiteral("DROP TABLE local_account")));
        QVERIFY(db.executeSql(QStringLiteral("UPDATE schema_version SET minor=5 WHERE component='sqlite'")));
        QVERIFY(db.executeSql(QStringLiteral("PRAGMA user_version=1005")));
        db.closeDatabase();
    }
    if (corrupt) {
        QFile broken(sidecar);
        QVERIFY(broken.open(QIODevice::WriteOnly));
        QVERIFY(broken.write("{broken") > 0);
    }

    DLAppStateManager manager;
    manager.setApplicationActive(false);
    manager.init(path, origin);
    QVERIFY(manager.finishOnboarding());
    auto authenticate = [&](const QString& userId) {
        manager.signIn(QStringLiteral("test@example.com"), QStringLiteral("synthetic password"));
        QTRY_VERIFY(server.hasPendingConnections());
        std::unique_ptr<QTcpSocket> socket(server.nextPendingConnection());
        QVERIFY(readHttpRequest(socket.get()).startsWith("POST /api/v1/auth/sign-in "));
        writeJsonResponse(socket.get(), 200, QJsonObject{
            { QStringLiteral("userId"), userId },
            { QStringLiteral("sessionToken"), QStringLiteral("test-session") }
        });
    };
    authenticate(QStringLiteral("630b91d2-8b48-47db-8910-7ee998b90221"));
    QTRY_VERIFY(!manager.authBusy());
    QCOMPARE(manager.currentScreen(), DLAppStateManager::AuthPage);
    QVERIFY(db.databasePath().isEmpty());
    QVERIFY(manager.availableGroups().isEmpty());
    QVERIFY(manager.createGroup(QStringLiteral("Denied")).isEmpty());
    QVERIFY(!manager.exportDatabase(dir.filePath(QStringLiteral("denied.sqlite"))));
    QVERIFY(!server.hasPendingConnections());

    authenticate(account.userId);
    if (ambiguous) {
        QTRY_VERIFY(!manager.authBusy());
        QVERIFY(!server.hasPendingConnections());
        QVERIFY(db.databasePath().isEmpty());
        QVERIFY(db.openDatabase(path));
        QCOMPARE(db.selectInt(QStringLiteral("SELECT count(*) FROM words")), 1);
        QCOMPARE(db.pendingSyncOutboxCount(), mixed ? 1 : 0);
        QCOMPARE(db.selectInt(QStringLiteral("SELECT count(*) FROM local_account")), 0);
        return;
    }
    QTRY_VERIFY(server.hasPendingConnections());
    std::unique_ptr<QTcpSocket> device(server.nextPendingConnection());
    const QByteArray request = readHttpRequest(device.get());
    QVERIFY(request.startsWith("POST /api/v1/devices/register "));
    writeJsonResponse(device.get(), 201, QJsonObject{
        {QStringLiteral("deviceId"), httpJsonBody(request).value(QStringLiteral("deviceId"))}
    });
    QTRY_COMPARE(manager.currentScreen(), DLAppStateManager::HomePage);
    QCOMPARE(db.selectRows(QStringLiteral("SELECT * FROM sync_outbox_events")), pending);
    QCOMPARE(db.selectOneRow(QStringLiteral("SELECT user_id FROM local_account")).value("user_id").toString(), account.userId);
    DLAppStateManager offline;
    offline.setNetworkAvailable(false);
    offline.init(path);
    QCOMPARE(offline.currentScreen(), DLAppStateManager::HomePage);
    QCOMPARE(db.fetchGroupById(groupId).value("name").toString(), QStringLiteral("Private group"));
    QCOMPARE(db.selectRows(QStringLiteral("SELECT * FROM sync_outbox_events")), pending);
}

void TestAppStateAuthBootstrap::activeConnectedStartupPullsRemoteChangesWithoutPolling()
{
    QTcpServer server;
    QVERIFY(server.listen(QHostAddress::LocalHost));
    const QUrl origin(QStringLiteral("http://127.0.0.1:%1").arg(server.serverPort()));

    QTemporaryDir dir;
    QVERIFY(dir.isValid());
    const QString databasePath = dir.filePath(QStringLiteral("delearner.sqlite"));

    DLAuthSessionStore store(QStringLiteral("%1.auth.json").arg(databasePath));
    QVERIFY2(store.saveSuccessfulSession(registeredSession()), qPrintable(store.lastError()));
    QVERIFY2(createExistingLocalDatabase(databasePath), qPrintable(DLDatabaseManager::instance().lastError()));

    DLAppStateManager manager;
    manager.init(databasePath, origin);

    QTRY_VERIFY(server.hasPendingConnections());
    std::unique_ptr<QTcpSocket> pullSocket(server.nextPendingConnection());
    const QByteArray pullRequest = readHttpRequest(pullSocket.get());
    QVERIFY(pullRequest.startsWith("GET /events?after=0 "));
    QVERIFY(pullRequest.toLower().contains("authorization: bearer cached-token"));
    writeEmptyPullResponse(pullSocket.get());

    QVERIFY(!server.waitForNewConnection(100));
}

void TestAppStateAuthBootstrap::activeConnectedLocalMutationStartsQueuedSync()
{
    QTcpServer server;
    QVERIFY(server.listen(QHostAddress::LocalHost));
    const QUrl origin(QStringLiteral("http://127.0.0.1:%1").arg(server.serverPort()));

    QTemporaryDir dir;
    QVERIFY(dir.isValid());
    const QString databasePath = dir.filePath(QStringLiteral("delearner.sqlite"));

    DLAuthSessionStore store(QStringLiteral("%1.auth.json").arg(databasePath));
    QVERIFY2(store.saveSuccessfulSession(registeredSession()), qPrintable(store.lastError()));
    QVERIFY2(createExistingLocalDatabase(databasePath), qPrintable(DLDatabaseManager::instance().lastError()));

    DLAppStateManager manager;
    manager.init(databasePath, origin);

    QTRY_VERIFY(server.hasPendingConnections());
    std::unique_ptr<QTcpSocket> startupPullSocket(server.nextPendingConnection());
    QVERIFY(readHttpRequest(startupPullSocket.get()).startsWith("GET /events?after=0 "));
    writeEmptyPullResponse(startupPullSocket.get());

    const QString groupId = manager.createGroup(QStringLiteral("Travel"));
    QVERIFY(!groupId.isEmpty());

    QTRY_VERIFY(server.hasPendingConnections());
    std::unique_ptr<QTcpSocket> uploadSocket(server.nextPendingConnection());
    const QByteArray uploadRequest = readHttpRequest(uploadSocket.get());
    QVERIFY(uploadRequest.startsWith("POST /events "));

    const QJsonArray uploadedEvents = httpJsonBody(uploadRequest).value(QStringLiteral("events")).toArray();
    QCOMPARE(uploadedEvents.size(), 1);
    const QString eventId = uploadedEvents.at(0).toObject().value(QStringLiteral("eventId")).toString();
    QVERIFY(!eventId.isEmpty());

    QJsonObject acceptedEvent;
    acceptedEvent.insert(QStringLiteral("eventId"), eventId);
    acceptedEvent.insert(QStringLiteral("serverSequence"), 1);
    acceptedEvent.insert(QStringLiteral("replayed"), false);
    acceptedEvent.insert(QStringLiteral("canonical"), QJsonObject{{QStringLiteral("accepted"), true}});
    writeJsonResponse(uploadSocket.get(), 200, QJsonObject{
        { QStringLiteral("accepted"), QJsonArray{acceptedEvent} },
        { QStringLiteral("rejected"), QJsonArray{} }
    });

    QTRY_VERIFY(server.hasPendingConnections());
    std::unique_ptr<QTcpSocket> followUpPullSocket(server.nextPendingConnection());
    QVERIFY(readHttpRequest(followUpPullSocket.get()).startsWith("GET /events?after=0 "));
    writeEmptyPullResponse(followUpPullSocket.get());
}

void TestAppStateAuthBootstrap::resumeStartsOneSyncAfterInactiveStartup()
{
    QTcpServer server;
    QVERIFY(server.listen(QHostAddress::LocalHost));
    const QUrl origin(QStringLiteral("http://127.0.0.1:%1").arg(server.serverPort()));

    QTemporaryDir dir;
    QVERIFY(dir.isValid());
    const QString databasePath = dir.filePath(QStringLiteral("delearner.sqlite"));

    DLAuthSessionStore store(QStringLiteral("%1.auth.json").arg(databasePath));
    QVERIFY2(store.saveSuccessfulSession(registeredSession()), qPrintable(store.lastError()));
    QVERIFY2(createExistingLocalDatabase(databasePath), qPrintable(DLDatabaseManager::instance().lastError()));

    DLAppStateManager manager;
    manager.setApplicationActive(false);
    manager.init(databasePath, origin);

    QVERIFY(!server.waitForNewConnection(100));

    manager.setApplicationActive(true);
    manager.setApplicationActive(true);

    QTRY_VERIFY(server.hasPendingConnections());
    std::unique_ptr<QTcpSocket> pullSocket(server.nextPendingConnection());
    const QByteArray pullRequest = readHttpRequest(pullSocket.get());
    QVERIFY(pullRequest.startsWith("GET /events?after=0 "));
    writeEmptyPullResponse(pullSocket.get());

    QVERIFY(!server.waitForNewConnection(100));
}

void TestAppStateAuthBootstrap::networkRestorationStartsOneSyncAfterOfflineStartup()
{
    QTcpServer server;
    QVERIFY(server.listen(QHostAddress::LocalHost));
    const QUrl origin(QStringLiteral("http://127.0.0.1:%1").arg(server.serverPort()));

    QTemporaryDir dir;
    QVERIFY(dir.isValid());
    const QString databasePath = dir.filePath(QStringLiteral("delearner.sqlite"));

    DLAuthSessionStore store(QStringLiteral("%1.auth.json").arg(databasePath));
    QVERIFY2(store.saveSuccessfulSession(registeredSession()), qPrintable(store.lastError()));
    QVERIFY2(createExistingLocalDatabase(databasePath), qPrintable(DLDatabaseManager::instance().lastError()));

    DLAppStateManager manager;
    manager.setNetworkAvailable(false);
    manager.init(databasePath, origin);

    QVERIFY(!server.waitForNewConnection(100));

    manager.setNetworkAvailable(true);
    manager.setNetworkAvailable(true);

    QTRY_VERIFY(server.hasPendingConnections());
    std::unique_ptr<QTcpSocket> pullSocket(server.nextPendingConnection());
    const QByteArray pullRequest = readHttpRequest(pullSocket.get());
    QVERIFY(pullRequest.startsWith("GET /events?after=0 "));
    writeEmptyPullResponse(pullSocket.get());

    QVERIFY(!server.waitForNewConnection(100));
}

void TestAppStateAuthBootstrap::overlappingResumeAndNetworkRestorationCoalesceOneFollowUpSync()
{
    QTcpServer server;
    QVERIFY(server.listen(QHostAddress::LocalHost));
    const QUrl origin(QStringLiteral("http://127.0.0.1:%1").arg(server.serverPort()));

    QTemporaryDir dir;
    QVERIFY(dir.isValid());
    const QString databasePath = dir.filePath(QStringLiteral("delearner.sqlite"));

    DLAuthSessionStore store(QStringLiteral("%1.auth.json").arg(databasePath));
    QVERIFY2(store.saveSuccessfulSession(registeredSession()), qPrintable(store.lastError()));
    QVERIFY2(createExistingLocalDatabase(databasePath), qPrintable(DLDatabaseManager::instance().lastError()));

    DLAppStateManager manager;
    manager.init(databasePath, origin);

    QTRY_VERIFY(server.hasPendingConnections());
    std::unique_ptr<QTcpSocket> firstPullSocket(server.nextPendingConnection());
    const QByteArray firstPullRequest = readHttpRequest(firstPullSocket.get());
    QVERIFY(firstPullRequest.startsWith("GET /events?after=0 "));

    manager.setApplicationActive(false);
    manager.setApplicationActive(true);
    manager.setApplicationActive(true);
    manager.setNetworkAvailable(false);
    manager.setNetworkAvailable(true);
    manager.setNetworkAvailable(true);

    QVERIFY(!server.waitForNewConnection(100));

    writeEmptyPullResponse(firstPullSocket.get());

    QTRY_VERIFY(server.hasPendingConnections());
    std::unique_ptr<QTcpSocket> followUpPullSocket(server.nextPendingConnection());
    const QByteArray followUpPullRequest = readHttpRequest(followUpPullSocket.get());
    QVERIFY(followUpPullRequest.startsWith("GET /events?after=0 "));
    writeEmptyPullResponse(followUpPullSocket.get());

    QVERIFY(!server.waitForNewConnection(100));
}

void TestAppStateAuthBootstrap::manualDiagnosticSyncUsesExistingCoordinator()
{
    QTcpServer server;
    QVERIFY(server.listen(QHostAddress::LocalHost));
    const QUrl origin(QStringLiteral("http://127.0.0.1:%1").arg(server.serverPort()));

    QTemporaryDir dir;
    QVERIFY(dir.isValid());
    const QString databasePath = dir.filePath(QStringLiteral("delearner.sqlite"));

    DLAuthSessionStore store(QStringLiteral("%1.auth.json").arg(databasePath));
    QVERIFY2(store.saveSuccessfulSession(registeredSession()), qPrintable(store.lastError()));
    QVERIFY2(createExistingLocalDatabase(databasePath), qPrintable(DLDatabaseManager::instance().lastError()));

    DLAppStateManager manager;
    manager.init(databasePath, origin);

    QTRY_VERIFY(server.hasPendingConnections());
    std::unique_ptr<QTcpSocket> startupPullSocket(server.nextPendingConnection());
    QVERIFY(readHttpRequest(startupPullSocket.get()).startsWith("GET /events?after=0 "));
    writeEmptyPullResponse(startupPullSocket.get());

    QVERIFY(manager.requestManualSync());

    QTRY_VERIFY(server.hasPendingConnections());
    std::unique_ptr<QTcpSocket> manualPullSocket(server.nextPendingConnection());
    const QByteArray manualPullRequest = readHttpRequest(manualPullSocket.get());
    QVERIFY(manualPullRequest.startsWith("GET /events?after=0 "));
    QVERIFY(manualPullRequest.toLower().contains("authorization: bearer cached-token"));
    writeEmptyPullResponse(manualPullSocket.get());

    QVERIFY(!server.waitForNewConnection(100));
}

void TestAppStateAuthBootstrap::offlineManualSyncDoesNotBypassNetworkRestoration()
{
    QTcpServer server;
    QVERIFY(server.listen(QHostAddress::LocalHost));
    const QUrl origin(QStringLiteral("http://127.0.0.1:%1").arg(server.serverPort()));

    QTemporaryDir dir;
    QVERIFY(dir.isValid());
    const QString databasePath = dir.filePath(QStringLiteral("delearner.sqlite"));

    DLAuthSessionStore store(QStringLiteral("%1.auth.json").arg(databasePath));
    QVERIFY2(store.saveSuccessfulSession(registeredSession()), qPrintable(store.lastError()));
    QVERIFY2(createExistingLocalDatabase(databasePath), qPrintable(DLDatabaseManager::instance().lastError()));

    DLAppStateManager manager;
    manager.setNetworkAvailable(false);
    manager.init(databasePath, origin);

    QVERIFY(!manager.requestManualSync());
    QCOMPARE(manager.lastError(), QStringLiteral("Sync is unavailable while offline, inactive or unauthenticated."));
    QVERIFY(!server.waitForNewConnection(100));

    manager.setNetworkAvailable(true);

    QTRY_VERIFY(server.hasPendingConnections());
    std::unique_ptr<QTcpSocket> pullSocket(server.nextPendingConnection());
    const QByteArray pullRequest = readHttpRequest(pullSocket.get());
    QVERIFY(pullRequest.startsWith("GET /events?after=0 "));
    writeEmptyPullResponse(pullSocket.get());

    QVERIFY(!server.waitForNewConnection(100));
}

void TestAppStateAuthBootstrap::repeatedManualDiagnosticTriggersCoalesceOneFollowUpSync()
{
    QTcpServer server;
    QVERIFY(server.listen(QHostAddress::LocalHost));
    const QUrl origin(QStringLiteral("http://127.0.0.1:%1").arg(server.serverPort()));

    QTemporaryDir dir;
    QVERIFY(dir.isValid());
    const QString databasePath = dir.filePath(QStringLiteral("delearner.sqlite"));

    DLAuthSessionStore store(QStringLiteral("%1.auth.json").arg(databasePath));
    QVERIFY2(store.saveSuccessfulSession(registeredSession()), qPrintable(store.lastError()));
    QVERIFY2(createExistingLocalDatabase(databasePath), qPrintable(DLDatabaseManager::instance().lastError()));

    DLAppStateManager manager;
    manager.init(databasePath, origin);

    QTRY_VERIFY(server.hasPendingConnections());
    std::unique_ptr<QTcpSocket> firstPullSocket(server.nextPendingConnection());
    const QByteArray firstPullRequest = readHttpRequest(firstPullSocket.get());
    QVERIFY(firstPullRequest.startsWith("GET /events?after=0 "));

    QVERIFY(manager.requestManualSync());
    QVERIFY(manager.requestManualSync());
    QVERIFY(!server.waitForNewConnection(100));

    writeEmptyPullResponse(firstPullSocket.get());

    QTRY_VERIFY(server.hasPendingConnections());
    std::unique_ptr<QTcpSocket> followUpPullSocket(server.nextPendingConnection());
    const QByteArray followUpPullRequest = readHttpRequest(followUpPullSocket.get());
    QVERIFY(followUpPullRequest.startsWith("GET /events?after=0 "));
    writeEmptyPullResponse(followUpPullSocket.get());

    QVERIFY(!server.waitForNewConnection(100));
}

void TestAppStateAuthBootstrap::syncPresentation_data()
{
    QTest::addColumn<int>("status");
    QTest::addColumn<QString>("code");
    QTest::addColumn<QString>("message");
    QTest::newRow("network/server") << 503 << "unavailable"
        << "Could not sync. Your changes remain on this device.";
    QTest::newRow("unconfirmed authentication failure") << 401 << "unauthorized"
        << "Sign in again to sync. Your changes remain on this device.";
    QTest::newRow("authentication") << 401 << "invalid_session"
        << "Sign in again to sync. Your changes remain on this device.";
    QTest::newRow("revoked device") << 403 << "device_revoked"
        << "This device is no longer authorized to sync. Your changes remain on this device.";
    QTest::newRow("revoked cursor") << 409 << "device_revoked"
        << "This device is no longer authorized to sync. Your changes remain on this device.";
    QTest::newRow("other forbidden") << 403 << "forbidden"
        << "Sync access was denied. Your changes remain on this device.";
}

void TestAppStateAuthBootstrap::syncPresentation()
{
    QFETCH(int, status);
    QFETCH(QString, code);
    QFETCH(QString, message);
    QTcpServer server;
    QVERIFY(server.listen(QHostAddress::LocalHost));
    const QUrl origin(QStringLiteral("http://127.0.0.1:%1").arg(server.serverPort()));
    QTemporaryDir dir;
    const QString databasePath = dir.filePath(QStringLiteral("delearner.sqlite"));
    DLAuthSessionStore store(databasePath + QStringLiteral(".auth.json"));
    QVERIFY(store.saveSuccessfulSession(registeredSession()));
    QVERIFY(createExistingLocalDatabase(databasePath));
    DLAppStateManager manager;
    manager.setNetworkAvailable(false);
    manager.init(databasePath, origin);
    QCOMPARE(manager.syncStatus(), QStringLiteral("Offline — sync resumes when connected."));
    QVERIFY(manager.syncError().isEmpty());
    QVERIFY(!manager.syncBusy());
    QSignalSpy statusSpy(&manager, &DLAppStateManager::syncStatusChanged);
    manager.setNetworkAvailable(true);
    QCOMPARE(manager.syncStatus(), QStringLiteral("Syncing…"));
    QVERIFY(manager.syncBusy());
    QTRY_VERIFY(server.hasPendingConnections());
    std::unique_ptr<QTcpSocket> failed(server.nextPendingConnection());
    readHttpRequest(failed.get());
    writeJsonResponse(failed.get(), status, QJsonObject{
        {QStringLiteral("error"), code}, {QStringLiteral("message"), QStringLiteral("raw internal diagnostic")}});
    QTRY_VERIFY(!manager.syncBusy());
    QCOMPARE(manager.syncError(), message);
    QCOMPARE(manager.currentScreen(), DLAppStateManager::HomePage);
    manager.loadWords();
    QCOMPARE(manager.syncError(), message); // Ordinary local reads cannot erase sync errors.
    manager.setNetworkAvailable(false);
    QCOMPARE(manager.syncError(), message);
    manager.setNetworkAvailable(true);
    if (code == QStringLiteral("invalid_session")) {
        QCOMPARE(manager.syncStatus(), QStringLiteral("Sign in to sync. Your changes remain on this device."));
        QCOMPARE(manager.authState(), QStringLiteral("reauthentication_required"));
        QVERIFY(!server.waitForNewConnection(100));
        return;
    }
    QCOMPARE(manager.syncStatus(), QStringLiteral("Syncing…"));
    QCOMPARE(manager.syncError(), message); // Retain the error until recovery succeeds.
    QTRY_VERIFY(server.hasPendingConnections());
    std::unique_ptr<QTcpSocket> recovered(server.nextPendingConnection());
    readHttpRequest(recovered.get());
    writeEmptyPullResponse(recovered.get());
    QTRY_VERIFY(!manager.syncBusy());
    QVERIFY(manager.syncError().isEmpty());
    QCOMPARE(manager.syncStatus(), QStringLiteral("Sync runs automatically."));
    QVERIFY(statusSpy.count() >= 6);
}

void TestAppStateAuthBootstrap::invalidSessionStopsRetriesAndResumesPreservedOutboxAfterReauthentication()
{
    QTcpServer server;
    QVERIFY(server.listen(QHostAddress::LocalHost));
    const QUrl origin(QStringLiteral("http://127.0.0.1:%1").arg(server.serverPort()));

    QTemporaryDir dir;
    QVERIFY(dir.isValid());
    const QString databasePath = dir.filePath(QStringLiteral("delearner.sqlite"));
    const QString authPath = databasePath + QStringLiteral(".auth.json");
    DLAuthSessionStore store(authPath);
    QVERIFY2(store.saveSuccessfulSession(registeredSession()), qPrintable(store.lastError()));
    QVERIFY2(createExistingLocalDatabase(databasePath), qPrintable(DLDatabaseManager::instance().lastError()));

    DLAppStateManager manager;
    manager.setNetworkAvailable(false);
    manager.init(databasePath, origin);
    const QString groupId = manager.createGroup(QStringLiteral("Pending while session expires"));
    QVERIFY2(!groupId.isEmpty(), qPrintable(manager.lastError()));
    QCOMPARE(DLDatabaseManager::instance().selectInt(
                 QStringLiteral("SELECT COUNT(*) FROM sync_outbox_events")), 1);

    manager.setNetworkAvailable(true);
    QTRY_VERIFY(server.hasPendingConnections());
    std::unique_ptr<QTcpSocket> rejectedUpload(server.nextPendingConnection());
    const QByteArray rejectedRequest = readHttpRequest(rejectedUpload.get());
    QVERIFY(rejectedRequest.startsWith("POST /events "));
    QCOMPARE(httpJsonBody(rejectedRequest).value(QStringLiteral("events")).toArray().size(), 1);
    writeJsonResponse(rejectedUpload.get(), 401, QJsonObject{
        {QStringLiteral("error"), QStringLiteral("invalid_session")},
        {QStringLiteral("message"), QStringLiteral("Session is no longer valid.")}
    });

    QTRY_VERIFY(!manager.syncBusy());
    QCOMPARE(manager.authState(), QStringLiteral("reauthentication_required"));
    const std::optional<DLAuthSession> rejectedSession = store.load();
    QVERIFY(rejectedSession.has_value());
    QVERIFY(rejectedSession->sessionToken.isEmpty());
    QCOMPARE(DLDatabaseManager::instance().selectInt(
                 QStringLiteral("SELECT COUNT(*) FROM sync_outbox_events")), 1);
    QCOMPARE(DLDatabaseManager::instance().selectInt(
                 QStringLiteral("SELECT send_attempt_count FROM sync_outbox_events")), 1);

    manager.setNetworkAvailable(false);
    manager.setNetworkAvailable(true);
    QVERIFY(!manager.requestManualSync());
    QVERIFY(!server.waitForNewConnection(150));

    manager.signIn(QStringLiteral("learner@example.com"), QStringLiteral("new password"));
    QTRY_VERIFY(server.hasPendingConnections());
    std::unique_ptr<QTcpSocket> authSocket(server.nextPendingConnection());
    QVERIFY(readHttpRequest(authSocket.get()).startsWith("POST /api/v1/auth/sign-in "));
    writeJsonResponse(authSocket.get(), 200, QJsonObject{
        {QStringLiteral("userId"), registeredSession().userId},
        {QStringLiteral("sessionToken"), QStringLiteral("fresh-token")},
        {QStringLiteral("tokenType"), QStringLiteral("Bearer")}
    });

    QTRY_VERIFY(server.hasPendingConnections());
    std::unique_ptr<QTcpSocket> deviceSocket(server.nextPendingConnection());
    const QJsonObject deviceRequest = httpJsonBody(readHttpRequest(deviceSocket.get()));
    const QString deviceId = deviceRequest.value(QStringLiteral("deviceId")).toString();
    QVERIFY(!deviceId.isEmpty());
    writeJsonResponse(deviceSocket.get(), 200, QJsonObject{
        {QStringLiteral("deviceId"), deviceId},
        {QStringLiteral("displayName"), QStringLiteral("Test device")}
    });

    QTRY_VERIFY(server.hasPendingConnections());
    std::unique_ptr<QTcpSocket> resumedUpload(server.nextPendingConnection());
    const QByteArray resumedRequest = readHttpRequest(resumedUpload.get());
    QVERIFY(resumedRequest.startsWith("POST /events "));
    const QJsonArray resumedEvents = httpJsonBody(resumedRequest).value(QStringLiteral("events")).toArray();
    QCOMPARE(resumedEvents.size(), 1);
    const QString eventId = resumedEvents.at(0).toObject().value(QStringLiteral("eventId")).toString();
    writeJsonResponse(resumedUpload.get(), 200, QJsonObject{
        {QStringLiteral("accepted"), QJsonArray{QJsonObject{
             {QStringLiteral("eventId"), eventId},
             {QStringLiteral("serverSequence"), 1},
             {QStringLiteral("canonical"), QJsonObject{{QStringLiteral("accepted"), true}}}
         }}},
        {QStringLiteral("rejected"), QJsonArray{}}
    });

    QTRY_VERIFY(server.hasPendingConnections());
    std::unique_ptr<QTcpSocket> pullSocket(server.nextPendingConnection());
    QVERIFY(readHttpRequest(pullSocket.get()).startsWith("GET /events?after=0 "));
    writeEmptyPullResponse(pullSocket.get());

    QTRY_VERIFY(!manager.syncBusy());
    QCOMPARE(DLDatabaseManager::instance().selectInt(
                 QStringLiteral("SELECT COUNT(*) FROM sync_outbox_events")), 0);
    QCOMPARE(manager.authState(), QStringLiteral("authenticated_session"));
}

void TestAppStateAuthBootstrap::differentAccountRecoveryIsRejectedBeforeDeviceRegistration()
{
    QTcpServer server;
    QVERIFY(server.listen(QHostAddress::LocalHost));
    const QUrl origin(QStringLiteral("http://127.0.0.1:%1").arg(server.serverPort()));

    QTemporaryDir dir;
    const QString databasePath = dir.filePath(QStringLiteral("delearner.sqlite"));
    DLAuthSessionStore store(databasePath + QStringLiteral(".auth.json"));
    QVERIFY(store.saveSuccessfulSession(registeredSession()));
    QVERIFY(store.clearSessionCredentialsPreservingOfflineAccess());
    QVERIFY(createExistingLocalDatabase(databasePath));

    DLAppStateManager manager;
    manager.init(databasePath, origin);
    QCOMPARE(manager.authState(), QStringLiteral("reauthentication_required"));
    const QString pendingGroup = manager.createGroup(QStringLiteral("Protected pending group"));
    QVERIFY(!pendingGroup.isEmpty());
    QCOMPARE(DLDatabaseManager::instance().pendingSyncOutboxCount(), 1);

    manager.beginReauthentication();
    QCOMPARE(manager.currentScreen(), DLAppStateManager::AuthPage);
    manager.signIn(QStringLiteral("other@example.com"), QStringLiteral("password"));
    QTRY_VERIFY(server.hasPendingConnections());
    std::unique_ptr<QTcpSocket> authSocket(server.nextPendingConnection());
    QVERIFY(readHttpRequest(authSocket.get()).startsWith("POST /api/v1/auth/sign-in "));
    writeJsonResponse(authSocket.get(), 200, QJsonObject{
        {QStringLiteral("userId"), QStringLiteral("906d6537-cef5-4698-8342-6ac87efb53c8")},
        {QStringLiteral("sessionToken"), QStringLiteral("other-account-token")},
        {QStringLiteral("tokenType"), QStringLiteral("Bearer")}
    });

    QTRY_VERIFY(!manager.authBusy());
    QCOMPARE(manager.authState(), QStringLiteral("reauthentication_required"));
    QVERIFY(manager.lastError().contains(QStringLiteral("another account")));
    QVERIFY(!server.waitForNewConnection(150));
    QVERIFY(QFile::exists(databasePath));
    QCOMPARE(DLDatabaseManager::instance().pendingSyncOutboxCount(), 1);
    const std::optional<DLAuthSession> preserved = store.load();
    QVERIFY(preserved.has_value());
    QCOMPARE(preserved->userId, registeredSession().userId);
    QVERIFY(preserved->sessionToken.isEmpty());
}

void TestAppStateAuthBootstrap::pendingOutboxRefusesSignOutWithoutDeletingLocalState()
{
    QTcpServer server;
    QVERIFY(server.listen(QHostAddress::LocalHost));
    const QUrl origin(QStringLiteral("http://127.0.0.1:%1").arg(server.serverPort()));

    QTemporaryDir dir;
    const QString databasePath = dir.filePath(QStringLiteral("delearner.sqlite"));
    DLAuthSessionStore store(databasePath + QStringLiteral(".auth.json"));
    QVERIFY(store.saveSuccessfulSession(registeredSession()));
    QVERIFY(createExistingLocalDatabase(databasePath));

    DLAppStateManager manager;
    manager.setNetworkAvailable(false);
    manager.init(databasePath, origin);
    QVERIFY(!manager.createGroup(QStringLiteral("Unsynced group")).isEmpty());
    QCOMPARE(DLDatabaseManager::instance().pendingSyncOutboxCount(), 1);

    QVERIFY(!manager.signOut());
    QCOMPARE(manager.lastError(),
             QStringLiteral("Sign in again and sync your saved changes before signing out."));
    QVERIFY(QFile::exists(databasePath));
    QVERIFY(store.load().has_value());
    QCOMPARE(DLDatabaseManager::instance().pendingSyncOutboxCount(), 1);
    QVERIFY(!server.waitForNewConnection(150));
}

void TestAppStateAuthBootstrap::rejectedSessionWithoutPendingWorkSignsOutLocally()
{
    QTemporaryDir dir;
    const QString databasePath = dir.filePath(QStringLiteral("delearner.sqlite"));
    const QString authPath = databasePath + QStringLiteral(".auth.json");
    DLAuthSessionStore store(authPath);
    QVERIFY(store.saveSuccessfulSession(registeredSession()));
    QVERIFY(store.clearSessionCredentialsPreservingOfflineAccess());
    QVERIFY(createExistingLocalDatabase(databasePath));

    DLAppStateManager manager;
    manager.init(databasePath);
    QCOMPARE(manager.authState(), QStringLiteral("reauthentication_required"));
    QCOMPARE(DLDatabaseManager::instance().pendingSyncOutboxCount(), 0);

    QVERIFY(manager.signOut());
    QCOMPARE(manager.authState(), QStringLiteral("authentication_required"));
    QCOMPARE(manager.currentScreen(), DLAppStateManager::AuthPage);
    QVERIFY(!QFile::exists(databasePath));
    QVERIFY(!QFile::exists(authPath));
}

void TestAppStateAuthBootstrap::vaultFailurePreservesLocalAccount()
{
    QTemporaryDir dir;
    const QString path = dir.filePath("account.sqlite");
    DLAuthSessionStore store(path + ".auth.json");
    QVERIFY(store.saveSuccessfulSession(registeredSession()));
    QVERIFY(createExistingLocalDatabase(path));
    setTestVaultAvailable(false);
    const auto restoreVault = qScopeGuard([] { setTestVaultAvailable(true); });
    DLAppStateManager manager;
    manager.setNetworkAvailable(false);
    manager.init(path);
    QCOMPARE(manager.currentScreen(), DLAppStateManager::HomePage);
    QVERIFY(!manager.signOut());
    QVERIFY(QFileInfo::exists(path));
    QVERIFY(QFileInfo::exists(store.storagePath()));
    QVERIFY(!manager.createGroup("Saved offline").isEmpty());
    QCOMPARE(DLDatabaseManager::instance().pendingSyncOutboxCount(), 1);
    setTestVaultAvailable(true);
    QCOMPARE(store.load()->sessionToken, "cached-token");
}

void TestAppStateAuthBootstrap::pendingMutationDuringLogoutSurvivesRevocation()
{
    QTemporaryDir dir;
    QTcpServer server;
    QVERIFY(server.listen(QHostAddress::LocalHost));
    const QString path = dir.filePath("account.sqlite");
    DLAuthSessionStore store(path + ".auth.json");
    QVERIFY(store.saveSuccessfulSession(registeredSession()));
    QVERIFY(createExistingLocalDatabase(path));
    DLAppStateManager manager;
    manager.setNetworkAvailable(false);
    manager.init(path, QUrl(QStringLiteral("http://127.0.0.1:%1").arg(server.serverPort())));
    QVERIFY(manager.signOut());
    QTRY_VERIFY(server.hasPendingConnections());
    std::unique_ptr<QTcpSocket> socket(server.nextPendingConnection());
    QVERIFY(readHttpRequest(socket.get()).startsWith("POST /api/v1/auth/sign-out "));
    QVERIFY(!manager.createGroup("Saved during logout").isEmpty());
    writeJsonResponse(socket.get(), 200, QJsonObject{{"signedOut", true}});
    QTRY_VERIFY(!manager.authBusy());
    QCOMPARE(manager.authState(), "reauthentication_required");
    QCOMPARE(DLDatabaseManager::instance().pendingSyncOutboxCount(), 1);
    QVERIFY(QFileInfo::exists(path));
    QVERIFY(store.load()->sessionToken.isEmpty());
}

void TestAppStateAuthBootstrap::failedRemoteSignOutPreservesLocalAccount_data()
{
    QTest::addColumn<int>("statusCode");
    QTest::newRow("malformed-success") << 200;
    QTest::newRow("unconfirmed-unauthorized") << 401;
    QTest::newRow("storage-failure") << 500;
    QTest::newRow("route-not-found") << 404;
    QTest::newRow("network-failure") << 0;
}

void TestAppStateAuthBootstrap::failedRemoteSignOutPreservesLocalAccount()
{
    QFETCH(int, statusCode);

    QTcpServer server;
    QVERIFY(server.listen(QHostAddress::LocalHost));
    const QUrl origin(QStringLiteral("http://127.0.0.1:%1").arg(server.serverPort()));

    QTemporaryDir dir;
    const QString databasePath = dir.filePath(QStringLiteral("delearner.sqlite"));
    const QString authPath = databasePath + QStringLiteral(".auth.json");
    DLAuthSessionStore store(authPath);
    QVERIFY(store.saveSuccessfulSession(registeredSession()));
    QVERIFY(createExistingLocalDatabase(databasePath));

    DLAppStateManager manager;
    manager.setNetworkAvailable(false);
    manager.init(databasePath, origin);
    QVERIFY(DLDatabaseManager::instance().executeSql(QStringLiteral(R"(
        INSERT INTO groups (sync_id, name, color_hex, icon_key, created_at, updated_at)
        VALUES ('166d4f54-8a91-458b-9ac3-e76b91112de4', 'Preserved', '#3366CC', 'default', 1, 1);
    )")));
    QCOMPARE(manager.groupCount(), 1);

    if (statusCode == 0) {
        server.close();
    }
    QVERIFY(manager.signOut());
    if (statusCode != 0) {
        QTRY_VERIFY(server.hasPendingConnections());
        std::unique_ptr<QTcpSocket> signOutSocket(server.nextPendingConnection());
        QVERIFY(readHttpRequest(signOutSocket.get()).startsWith("POST /api/v1/auth/sign-out "));
        writeJsonResponse(signOutSocket.get(), statusCode, QJsonObject{
            {QStringLiteral("error"), QStringLiteral("not_found")},
            {QStringLiteral("message"), QStringLiteral("Route not found.")}
        });
    }

    QTRY_VERIFY(!manager.authBusy());
    QCOMPARE(manager.lastError(),
             QStringLiteral("Could not sign out safely. Check your connection and try again."));
    QCOMPARE(manager.groupCount(), 1);
    QVERIFY(QFile::exists(databasePath));
    QVERIFY(QFile::exists(authPath));
    const std::optional<DLAuthSession> preserved = store.load();
    QVERIFY(preserved.has_value());
    QCOMPARE(preserved->sessionToken, QStringLiteral("cached-token"));
}

void TestAppStateAuthBootstrap::safeSignOutClearsLocalAccountAndNextAccountBootstrapsIsolatedState()
{
    QTcpServer server;
    QVERIFY(server.listen(QHostAddress::LocalHost));
    const QUrl origin(QStringLiteral("http://127.0.0.1:%1").arg(server.serverPort()));

    QTemporaryDir dir;
    const QString databasePath = dir.filePath(QStringLiteral("delearner.sqlite"));
    const QString authPath = databasePath + QStringLiteral(".auth.json");
    const QString devicePath = authPath + QStringLiteral(".device.json");
    DLAuthSessionStore store(authPath);
    QVERIFY(store.saveSuccessfulSession(registeredSession()));
    QVERIFY(createExistingLocalDatabase(databasePath));

    DLAppStateManager manager;
    manager.setNetworkAvailable(false);
    manager.init(databasePath, origin);
    QVERIFY(DLDatabaseManager::instance().executeSql(QStringLiteral(R"(
        INSERT INTO groups (sync_id, name, color_hex, icon_key, created_at, updated_at)
        VALUES ('166d4f54-8a91-458b-9ac3-e76b91112de4', 'Account A only', '#3366CC', 'default', 1, 1);
    )")));
    QCOMPARE(manager.groupCount(), 1);
    QCOMPARE(DLDatabaseManager::instance().pendingSyncOutboxCount(), 0);

    QVERIFY(manager.signOut());
    QTRY_VERIFY(server.hasPendingConnections());
    std::unique_ptr<QTcpSocket> signOutSocket(server.nextPendingConnection());
    const QByteArray signOutRequest = readHttpRequest(signOutSocket.get());
    QVERIFY(signOutRequest.startsWith("POST /api/v1/auth/sign-out "));
    QVERIFY(signOutRequest.toLower().contains("authorization: bearer cached-token"));
    writeJsonResponse(signOutSocket.get(), 200, QJsonObject{{QStringLiteral("signedOut"), true}});

    QTRY_VERIFY(!manager.authBusy());
    QCOMPARE(manager.authState(), QStringLiteral("authentication_required"));
    QCOMPARE(manager.currentScreen(), DLAppStateManager::AuthPage);
    QVERIFY(!QFile::exists(databasePath));
    QVERIFY(!QFile::exists(authPath));
    QVERIFY(!QFile::exists(devicePath));

    manager.setNetworkAvailable(true);
    manager.signIn(QStringLiteral("account-b@example.com"), QStringLiteral("password"));
    QTRY_VERIFY(server.hasPendingConnections());
    std::unique_ptr<QTcpSocket> authSocket(server.nextPendingConnection());
    QVERIFY(readHttpRequest(authSocket.get()).startsWith("POST /api/v1/auth/sign-in "));
    const QString accountB = QStringLiteral("906d6537-cef5-4698-8342-6ac87efb53c8");
    writeJsonResponse(authSocket.get(), 200, QJsonObject{
        {QStringLiteral("userId"), accountB},
        {QStringLiteral("sessionToken"), QStringLiteral("account-b-token")},
        {QStringLiteral("tokenType"), QStringLiteral("Bearer")}
    });

    QTRY_VERIFY(server.hasPendingConnections());
    std::unique_ptr<QTcpSocket> deviceSocket(server.nextPendingConnection());
    const QJsonObject deviceRequest = httpJsonBody(readHttpRequest(deviceSocket.get()));
    const QString newDeviceId = deviceRequest.value(QStringLiteral("deviceId")).toString();
    QVERIFY(!newDeviceId.isEmpty());
    writeJsonResponse(deviceSocket.get(), 201, QJsonObject{
        {QStringLiteral("deviceId"), newDeviceId},
        {QStringLiteral("displayName"), QStringLiteral("Account B device")}
    });

    QTRY_VERIFY(server.hasPendingConnections());
    std::unique_ptr<QTcpSocket> bootstrapSocket(server.nextPendingConnection());
    QVERIFY(readHttpRequest(bootstrapSocket.get()).startsWith("GET /bootstrap "));
    writeJsonResponse(bootstrapSocket.get(), 200, emptyBootstrapResponse(0));

    QTRY_VERIFY(server.hasPendingConnections());
    std::unique_ptr<QTcpSocket> pullSocket(server.nextPendingConnection());
    QVERIFY(readHttpRequest(pullSocket.get()).startsWith("GET /events?after=0 "));
    writeEmptyPullResponse(pullSocket.get());

    QTRY_VERIFY(!manager.authBusy());
    QTRY_VERIFY(!manager.syncBusy());
    QCOMPARE(manager.authState(), QStringLiteral("authenticated_session"));
    QCOMPARE(manager.groupCount(), 0);
    QCOMPARE(manager.wordCount(), 0);
    const std::optional<DLAuthSession> accountBSession = store.load();
    QVERIFY(accountBSession.has_value());
    QCOMPARE(accountBSession->userId, accountB);
}

void TestAppStateAuthBootstrap::readableSignInFailure_data()
{
    QTest::addColumn<int>("status");
    QTest::addColumn<QString>("message");
    QTest::newRow("duplicate-email") << 409 << "An account with this email already exists. Please sign in.";
    QTest::newRow("validation") << 400 << "Check your account details and try again.";
    QTest::newRow("database") << 500 << "Could not sign in. Check your connection and try again.";
    QTest::newRow("credentials") << 401 << "Email or password is incorrect. Please try again.";
    QTest::newRow("server") << 503 << "Could not sign in. Check your connection and try again.";
}

void TestAppStateAuthBootstrap::readableSignInFailure()
{
    QFETCH(int, status);
    QFETCH(QString, message);
    QTcpServer server;
    QVERIFY(server.listen(QHostAddress::LocalHost));
    const QUrl origin(QStringLiteral("http://127.0.0.1:%1").arg(server.serverPort()));
    QTemporaryDir dir;
    DLAppStateManager manager;
    manager.init(dir.filePath(QStringLiteral("delearner.sqlite")), origin);
    QVERIFY(manager.finishOnboarding());
    if (status == 409 || status == 400 || status == 500)
        manager.registerAccount(QStringLiteral("Ada Learner"),
                                QStringLiteral("learner@example.com"),
                                QStringLiteral("Password"));
    else
        manager.signIn(QStringLiteral("learner@example.com"), QStringLiteral("password"));
    QVERIFY(manager.authBusy());
    QTRY_VERIFY(server.hasPendingConnections());
    std::unique_ptr<QTcpSocket> socket(server.nextPendingConnection());
    readHttpRequest(socket.get());
    writeJsonResponse(socket.get(), status, QJsonObject{{QStringLiteral("message"), QStringLiteral("raw diagnostic")}});
    QTRY_VERIFY(!manager.authBusy());
    QCOMPARE(manager.lastError(), message);
    QCOMPARE(manager.currentScreen(), DLAppStateManager::AuthPage);
}

namespace {
QMap<QString, QVariantList> internalDatabaseSnapshot()
{
    auto& database = DLDatabaseManager::instance();
    QMap<QString, QVariantList> snapshot;
    const auto tables = database.selectRows(QStringLiteral(
        "SELECT name FROM sqlite_master WHERE type = 'table' ORDER BY name;"));
    for (const auto& table : tables) {
        const QString name = table.toMap().value(QStringLiteral("name")).toString();
        snapshot.insert(name, database.selectRows(
            QStringLiteral("SELECT * FROM \"%1\" ORDER BY rowid;").arg(name)));
    }
    return snapshot;
}
}

void TestAppStateAuthBootstrap::internalExportReplaceRestoresDatabaseState()
{
    QTemporaryDir dir;
    QVERIFY(dir.isValid());
    const QString databasePath = dir.filePath(QStringLiteral("working.sqlite"));
    const QString exportPath = dir.filePath(QStringLiteral("diagnostics/backup.devocab"));
    QVERIFY(createExistingLocalDatabase(databasePath));
    DLAuthSessionStore store(databasePath + QStringLiteral(".auth.json"));
    QVERIFY(store.saveSuccessfulSession(registeredSession()));

    DLAppStateManager manager;
    manager.setNetworkAvailable(false);
    manager.init(databasePath);
    auto& database = DLDatabaseManager::instance();
    DLWordRepository words(database);
    DLReviewStatsRepository reviews(database);
    const QString groupId = manager.createGroup(QStringLiteral("Travel"));
    QVERIFY(!groupId.isEmpty());
    DLWord word;
    word.germanWord = QStringLiteral("Haus");
    word.nativeTranslation = QStringLiteral("house");
    word.partOfSpeech = QStringLiteral("Nomen");
    word.article = QStringLiteral("das");
    word.nounForms.pluralForm = QStringLiteral("Häuser");
    word.groupSyncId = groupId;
    const QString wordId = words.insertWord(word);
    QVERIFY2(!wordId.isEmpty(), qPrintable(database.lastError()));
    QVERIFY(reviews.incrementCorrectAnswer(wordId));
    const auto expected = internalDatabaseSnapshot();
    QVERIFY(!expected.isEmpty());
    QVERIFY(!expected.value(QStringLiteral("sync_outbox_events")).isEmpty());

    // Explicit paths keep diagnostics out of OS share sheets and user folders.
    QVERIFY2(manager.exportDatabase(QUrl::fromLocalFile(exportPath).toString()), qPrintable(manager.lastError()));
    QVERIFY(QFile::exists(exportPath));
    QCOMPARE(internalDatabaseSnapshot(), expected);
    QVERIFY(words.deleteWord(wordId));
    QVERIFY(internalDatabaseSnapshot() != expected);

    QVERIFY2(manager.importDatabaseReplace(QUrl::fromLocalFile(exportPath).toString()), qPrintable(manager.lastError()));
    QCOMPARE(internalDatabaseSnapshot(), expected);
    QCOMPARE(words.fetchWordById(wordId).groupSyncId, groupId);
    QCOMPARE(words.fetchWordById(wordId).nounForms.pluralForm, QStringLiteral("Häuser"));
    QCOMPARE(reviews.fetchStats(wordId).correctAnswers, 1);
    database.closeDatabase();
    QVERIFY(database.openDatabase(databasePath));
    QCOMPARE(internalDatabaseSnapshot(), expected);
}

void TestAppStateAuthBootstrap::internalExportMergeRetainsVocabularyRelationships()
{
    QTemporaryDir dir;
    QVERIFY(dir.isValid());
    const QString databasePath = dir.filePath(QStringLiteral("working.sqlite"));
    const QString exportPath = dir.filePath(QStringLiteral("backup.devocab"));
    QVERIFY(createExistingLocalDatabase(databasePath));
    DLAuthSessionStore store(databasePath + QStringLiteral(".auth.json"));
    QVERIFY(store.saveSuccessfulSession(registeredSession()));

    DLAppStateManager manager;
    manager.setNetworkAvailable(false);
    manager.init(databasePath);
    auto& database = DLDatabaseManager::instance();
    DLWordRepository words(database);
    DLReviewStatsRepository reviews(database);
    const QString sourceGroupId = manager.createGroup(QStringLiteral("Travel"));
    QVERIFY(!sourceGroupId.isEmpty());
    DLWord word;
    word.germanWord = QStringLiteral("Haus");
    word.nativeTranslation = QStringLiteral("house");
    word.partOfSpeech = QStringLiteral("Nomen");
    word.nounForms.pluralForm = QStringLiteral("Häuser");
    word.groupSyncId = sourceGroupId;
    const QString sourceWordId = words.insertWord(word);
    QVERIFY(!sourceWordId.isEmpty());
    QVERIFY(reviews.incrementWrongAnswer(sourceWordId));
    QVERIFY2(manager.exportDatabase(exportPath), qPrintable(manager.lastError()));
    QVERIFY(database.deleteAllData());
    const QString localGroupId = manager.createGroup(QStringLiteral("Local only"));
    QVERIFY(!localGroupId.isEmpty());

    QVERIFY2(manager.importDatabaseMerge(QUrl::fromLocalFile(exportPath).toString()), qPrintable(manager.lastError()));
    const auto importedWords = words.fetchAllWords();
    QCOMPARE(importedWords.size(), 1);
    const auto imported = importedWords.first();
    QCOMPARE(imported.germanWord, word.germanWord);
    QCOMPARE(imported.nativeTranslation, word.nativeTranslation);
    QCOMPARE(imported.nounForms.pluralForm, word.nounForms.pluralForm);
    QVERIFY(!imported.syncId.isEmpty());
    QVERIFY(imported.syncId != sourceWordId);
    QVERIFY(!imported.groupSyncId.isEmpty());
    QVERIFY(imported.groupSyncId != sourceGroupId);
    QCOMPARE(reviews.fetchStats(imported.syncId).wrongAnswers, 1);
    QCOMPARE(database.selectInt(QStringLiteral("SELECT COUNT(*) FROM groups;")), 2);
    QCOMPARE(database.selectOneRow(QStringLiteral("SELECT name FROM groups WHERE sync_id = :id;"),
        {{QStringLiteral(":id"), imported.groupSyncId}}).value(QStringLiteral("name")).toString(), QStringLiteral("Travel"));
    QCOMPARE(database.selectOneRow(QStringLiteral("SELECT name FROM groups WHERE sync_id = :id;"),
        {{QStringLiteral(":id"), localGroupId}}).value(QStringLiteral("name")).toString(), QStringLiteral("Local only"));
    QVERIFY(database.selectRows(QStringLiteral("PRAGMA foreign_key_check;")).isEmpty());
}

void TestAppStateAuthBootstrap::internalImportRejectsMissingAndSameDatabaseWithoutChanges()
{
    QTemporaryDir dir;
    QVERIFY(dir.isValid());
    const QString databasePath = dir.filePath(QStringLiteral("working.sqlite"));
    QVERIFY(createExistingLocalDatabase(databasePath));
    DLAuthSessionStore store(databasePath + QStringLiteral(".auth.json"));
    QVERIFY(store.saveSuccessfulSession(registeredSession()));

    DLAppStateManager manager;
    manager.setNetworkAvailable(false);
    manager.init(databasePath);
    QVERIFY(!manager.createGroup(QStringLiteral("Keep me")).isEmpty());
    const auto expected = internalDatabaseSnapshot();
    const QStringList rejectedPaths = {QString(), dir.filePath(QStringLiteral("missing.devocab")), databasePath};
    for (const auto& path : rejectedPaths) {
        QVERIFY(!manager.importDatabaseReplace(path));
        QVERIFY(!manager.lastError().isEmpty());
        QCOMPARE(internalDatabaseSnapshot(), expected);
        QVERIFY(!manager.importDatabaseMerge(path));
        QVERIFY(!manager.lastError().isEmpty());
        QCOMPARE(internalDatabaseSnapshot(), expected);
    }
    QVERIFY(!manager.exportDatabase(QString()));
    QVERIFY(!manager.lastError().isEmpty());
    QCOMPARE(internalDatabaseSnapshot(), expected);
    const QString foreignPath = dir.filePath(QStringLiteral("other.sqlite"));
    auto other = registeredSession();
    other.userId = QStringLiteral("630b91d2-8b48-47db-8910-7ee998b90221");
    {
        const QString seedPath = dir.filePath(QStringLiteral("seed.sqlite"));
        QVERIFY(createExistingLocalDatabase(seedPath));
        QVERIFY(DLAuthSessionStore(seedPath + QStringLiteral(".auth.json")).saveSuccessfulSession(other));
        DLAppStateManager second;
        second.setNetworkAvailable(false);
        second.init(seedPath);
        QVERIFY(!second.createGroup(QStringLiteral("Second account")).isEmpty());
        QVERIFY(second.exportDatabase(foreignPath));
    }
    manager.init(databasePath);
    QVERIFY(!manager.importDatabaseReplace(foreignPath));
    QVERIFY(!manager.importDatabaseMerge(foreignPath));
    QCOMPARE(manager.groupCount(), 1);
    QCOMPARE(DLDatabaseManager::instance().pendingSyncOutboxCount(), 1);
}

void TestAppStateAuthBootstrap::groupEditorPersistsMetadataAndPreservesWordsOnDelete()
{
    QTemporaryDir dir;
    const QString path = dir.filePath(QStringLiteral("groups.sqlite"));
    QVERIFY(createExistingLocalDatabase(path));
    DLAuthSessionStore store(path + QStringLiteral(".auth.json"));
    QVERIFY(store.saveSuccessfulSession(registeredSession()));
    DLAppStateManager manager;
    manager.setNetworkAvailable(false);
    manager.init(path);
    auto& database = DLDatabaseManager::instance();
    const QString first = manager.createGroup(" Travel ", "#80b208", "travel");
    const QString second = manager.createGroup("Home", "#999999", "home");
    QVERIFY(!first.isEmpty());
    QVERIFY(!second.isEmpty());
    manager.goGroupEditPage(first);
    QCOMPARE(manager.selectedGroupId(), first);
    QCOMPARE(manager.currentScreen(), DLAppStateManager::GroupEditPage);
    QCOMPARE(database.fetchGroupById(first).value("icon_key").toString(), QString("travel"));
    QVERIFY(manager.updateGroup(first, " Daily ", "#123456", "notebook"));
    const auto group = database.fetchGroupById(first);
    QCOMPARE(group.value("name").toString(), QString("Daily"));
    QCOMPARE(group.value("color_hex").toString(), QString("#123456"));
    QCOMPARE(group.value("icon_key").toString(), QString("notebook"));
    const QString word = manager.createWord({{"german_word", "Haus"}, {"native_translation", "house"},
        {"part_of_speech", "noun"}, {"article", "das"}, {"group_ids", QStringList{first, second}}});
    QVERIFY2(!word.isEmpty(), qPrintable(manager.lastError()));
    const auto events = database.selectRows(QStringLiteral("SELECT payload_json FROM sync_outbox_events WHERE entity_type = 'group';"));
    bool foundIconEvent = false;
    for (const auto& value : events) {
        const auto event = value.toMap();
        const auto payload = QJsonDocument::fromJson(event.value("payload_json").toString().toUtf8()).object();
        if (payload.value("icon_key").toString() == "notebook") foundIconEvent = true;
    }
    QVERIFY(foundIconEvent);
    QVERIFY(manager.deleteGroup(first));
    const auto savedWord = manager.wordById(word);
    QVERIFY(!savedWord.isEmpty());
    QCOMPARE(savedWord.value("group_ids").toStringList(), QStringList{second});
    manager.goGroupEditPage();
    QVERIFY(manager.selectedGroupId().isEmpty());
}

void TestAppStateAuthBootstrap::groupDetailsMembershipActionsAreAtomicAndBounded()
{
    QTemporaryDir dir;
    const QString path = dir.filePath(QStringLiteral("group-details.sqlite"));
    QVERIFY(createExistingLocalDatabase(path));
    DLAuthSessionStore store(path + QStringLiteral(".auth.json"));
    QVERIFY(store.saveSuccessfulSession(registeredSession()));

    DLAppStateManager manager;
    manager.setNetworkAvailable(false);
    manager.init(path);

    QStringList groups;
    for (const QString& name : {QStringLiteral("Daily"), QStringLiteral("Travel"),
                                QStringLiteral("Home"), QStringLiteral("Course"),
                                QStringLiteral("Extra")}) {
        const QString id = manager.createGroup(name);
        QVERIFY2(!id.isEmpty(), qPrintable(manager.lastError()));
        groups.append(id);
    }

    const QString wordId = manager.createWord({
        {QStringLiteral("german_word"), QStringLiteral("gehen")},
        {QStringLiteral("native_translation"), QStringLiteral("to go")},
        {QStringLiteral("part_of_speech"), QStringLiteral("verb")},
        {QStringLiteral("group_ids"), groups.mid(0, 4)}
    });
    QVERIFY2(!wordId.isEmpty(), qPrintable(manager.lastError()));

    manager.goGroupDetailsPage(groups.at(0));
    QCOMPARE(manager.currentScreen(), DLAppStateManager::GroupDetailsPage);
    QCOMPARE(manager.selectedGroupId(), groups.at(0));

    manager.goAddWordForGroup(groups.at(0));
    QCOMPARE(manager.currentScreen(), DLAppStateManager::AddEditWordPage);
    QCOMPARE(manager.selectedGroupId(), groups.at(0));
    QVERIFY(manager.selectedWordId().isEmpty());

    manager.goAddEditWordPage();
    QCOMPARE(manager.currentScreen(), DLAppStateManager::AddEditWordPage);
    QVERIFY(manager.selectedGroupId().isEmpty());

    manager.goGroupDetailsPage(groups.at(0));

    QVERIFY(manager.moveWordToGroup(wordId, groups.at(0), groups.at(1)));
    QStringList memberships = manager.wordById(wordId).value(QStringLiteral("group_ids")).toStringList();
    QCOMPARE(memberships.size(), 3);
    for (const QString& id : {groups.at(1), groups.at(2), groups.at(3)})
        QVERIFY(memberships.contains(id));

    QVERIFY(manager.removeWordFromGroup(wordId, groups.at(1)));
    memberships = manager.wordById(wordId).value(QStringLiteral("group_ids")).toStringList();
    QCOMPARE(memberships.size(), 2);
    QVERIFY(memberships.contains(groups.at(2)));
    QVERIFY(memberships.contains(groups.at(3)));
    QVERIFY(manager.addWordToGroup(wordId, groups.at(1)));
    memberships = manager.wordById(wordId).value(QStringLiteral("group_ids")).toStringList();
    QCOMPARE(memberships.size(), 3);
    for (const QString& id : {groups.at(1), groups.at(2), groups.at(3)})
        QVERIFY(memberships.contains(id));

    QVERIFY(manager.addWordToGroup(wordId, groups.at(0)));
    const QStringList fourMemberships = manager.wordById(wordId).value(QStringLiteral("group_ids")).toStringList();
    QCOMPARE(fourMemberships.size(), 4);
    QVERIFY(!manager.addWordToGroup(wordId, groups.at(4)));
    QCOMPARE(manager.lastError(), QStringLiteral("A word can belong to at most four groups."));
    QCOMPARE(manager.wordById(wordId).value(QStringLiteral("group_ids")).toStringList(), fourMemberships);

    QVERIFY(!manager.moveWordToGroup(wordId, groups.at(0), groups.at(0)));
    QCOMPARE(manager.wordById(wordId).value(QStringLiteral("group_ids")).toStringList(), fourMemberships);
}

void TestAppStateAuthBootstrap::groupLoadFailureIsNotReportedAsEmptySuccess()
{
    QTemporaryDir dir;
    const QString path = dir.filePath(QStringLiteral("groups.sqlite"));
    QVERIFY(createExistingLocalDatabase(path));
    DLAuthSessionStore store(path + QStringLiteral(".auth.json"));
    QVERIFY(store.saveSuccessfulSession(registeredSession()));
    DLAppStateManager manager;
    manager.setNetworkAvailable(false);
    manager.init(path);
    auto& database = DLDatabaseManager::instance();
    database.closeDatabase();
    QVERIFY(manager.availableGroups().isEmpty());
    QVERIFY(!manager.lastError().isEmpty());
    QVERIFY(database.openDatabase(path));
    QVERIFY(manager.availableGroups().isEmpty());
    QVERIFY(manager.lastError().isEmpty());
}

QTEST_MAIN(TestAppStateAuthBootstrap)
#include "TestAppStateAuthBootstrap.moc"
