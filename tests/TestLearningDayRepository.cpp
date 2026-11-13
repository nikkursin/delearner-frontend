#include <QtTest>

#include <QDir>
#include <QFile>
#include <QJsonDocument>
#include <QJsonObject>
#include <QUuid>

#include "DLTestSupport.h"
#include "Managers/DLDatabaseManager.h"
#include "Models/DLWord.h"
#include "Repositories/DLLearningDayRepository.h"
#include "Repositories/DLReviewStatsRepository.h"
#include "Repositories/DLWordRepository.h"

class TestLearningDayRepository : public QObject
{
    Q_OBJECT

private slots:
    void init();
    void cleanup();

    void completionIsAtomicAndIdempotent();
    void acknowledgementAdoptsCanonicalUuidByAccountAndDate();
    void currentStreakCountsRequiredLengths_data();
    void currentStreakCountsRequiredLengths();
    void streakDerivationHandlesCalendarAndDaylightSavingBoundaries();
    void missedDateResetsOnlyCurrentStreak();
    void accountIsolationAndReviewResetPreserveLearningDays();

private:
    QString m_dbPath;
};

void TestLearningDayRepository::init()
{
    m_dbPath = QDir::temp().filePath(QStringLiteral("de_vocab_learning_day_test_%1.sqlite")
                                         .arg(QUuid::createUuid().toString(QUuid::WithoutBraces)));
    QFile::remove(m_dbPath);
    DLDatabaseManager::instance().closeDatabase();
    QVERIFY2(DLDatabaseManager::instance().openDatabase(m_dbPath),
             qPrintable(DLDatabaseManager::instance().lastError()));
    DLTestSupport::installSyncContext();
}

void TestLearningDayRepository::cleanup()
{
    DLDatabaseManager::instance().clearSyncContext();
    DLDatabaseManager::instance().closeDatabase();
    QFile::remove(m_dbPath);
}

void TestLearningDayRepository::completionIsAtomicAndIdempotent()
{
    QDateTime clock = QDateTime::fromString(QStringLiteral("2026-11-10T21:15:00+01:00"), Qt::ISODate);
    DLLearningDayRepository repository(DLDatabaseManager::instance(), [&clock] { return clock; });

    QVERIFY2(repository.recordQuizCompletion(), qPrintable(DLDatabaseManager::instance().lastError()));
    QVERIFY2(repository.recordQuizCompletion(), qPrintable(DLDatabaseManager::instance().lastError()));
    QCOMPARE(DLDatabaseManager::instance().selectInt(QStringLiteral("SELECT COUNT(*) FROM learning_days;")), 1);
    QCOMPARE(DLDatabaseManager::instance().selectInt(
                 QStringLiteral("SELECT COUNT(*) FROM sync_outbox_events WHERE entity_type = 'learning_day';")),
             1);

    const QVariantMap row = DLDatabaseManager::instance().selectOneRow(QStringLiteral("SELECT * FROM learning_days;"));
    QCOMPARE(row.value(QStringLiteral("owner_user_id")).toString(), DLTestSupport::testUserId());
    QCOMPARE(row.value(QStringLiteral("activity_date")).toString(), QStringLiteral("2026-11-10"));
    QCOMPARE(row.value(QStringLiteral("timezone_offset_minutes")).toInt(), 60);

    const QVariantMap outbox = DLDatabaseManager::instance().selectOneRow(
        QStringLiteral("SELECT contract_version, envelope_json FROM sync_outbox_events WHERE entity_type = 'learning_day';"));
    QCOMPARE(outbox.value(QStringLiteral("contract_version")).toString(), QStringLiteral("2.1"));
    const QJsonObject envelope = QJsonDocument::fromJson(
        outbox.value(QStringLiteral("envelope_json")).toString().toUtf8()).object();
    QCOMPARE(envelope.value(QStringLiteral("operation")).toString(), QStringLiteral("create"));
    QCOMPARE(envelope.value(QStringLiteral("payload")).toObject().value(QStringLiteral("activity_date")).toString(),
             QStringLiteral("2026-11-10"));

    QVERIFY2(DLDatabaseManager::instance().executeSql(QStringLiteral("DELETE FROM sync_outbox_events;")),
             qPrintable(DLDatabaseManager::instance().lastError()));
    QVERIFY2(DLDatabaseManager::instance().executeSql(QStringLiteral("DELETE FROM learning_days;")),
             qPrintable(DLDatabaseManager::instance().lastError()));
    QVERIFY2(DLDatabaseManager::instance().executeSql(QStringLiteral("DROP TABLE sync_outbox_events;")),
             qPrintable(DLDatabaseManager::instance().lastError()));
    QVERIFY(!repository.recordQuizCompletion());
    QCOMPARE(DLDatabaseManager::instance().selectInt(QStringLiteral("SELECT COUNT(*) FROM learning_days;")), 0);
}

void TestLearningDayRepository::streakDerivationHandlesCalendarAndDaylightSavingBoundaries()
{
    QDateTime clock;
    DLLearningDayRepository repository(DLDatabaseManager::instance(), [&clock] { return clock; });

    for (const QString& timestamp : {
             QStringLiteral("2026-12-30T20:00:00+01:00"),
             QStringLiteral("2026-12-31T20:00:00+01:00"),
             QStringLiteral("2027-01-01T20:00:00+01:00")}) {
        clock = QDateTime::fromString(timestamp, Qt::ISODate);
        QVERIFY2(repository.recordQuizCompletion(), qPrintable(DLDatabaseManager::instance().lastError()));
    }
    QCOMPARE(repository.currentStreak(), 3);
    QCOMPARE(repository.recentCompletedDates(3),
             QVariantList({QStringLiteral("2027-01-01"), QStringLiteral("2026-12-31"), QStringLiteral("2026-12-30")}));

    QVERIFY(DLDatabaseManager::instance().executeSql(QStringLiteral("DELETE FROM sync_outbox_events;")));
    QVERIFY(DLDatabaseManager::instance().executeSql(QStringLiteral("DELETE FROM learning_days;")));
    for (const QString& timestamp : {
             QStringLiteral("2027-05-31T20:00:00+02:00"),
             QStringLiteral("2027-06-01T20:00:00+02:00")}) {
        clock = QDateTime::fromString(timestamp, Qt::ISODate);
        QVERIFY2(repository.recordQuizCompletion(), qPrintable(DLDatabaseManager::instance().lastError()));
    }
    QCOMPARE(repository.currentStreak(), 2);
    QCOMPARE(repository.recentCompletedDates(2),
             QVariantList({QStringLiteral("2027-06-01"), QStringLiteral("2027-05-31")}));

    QVERIFY(DLDatabaseManager::instance().executeSql(QStringLiteral("DELETE FROM sync_outbox_events;")));
    QVERIFY(DLDatabaseManager::instance().executeSql(QStringLiteral("DELETE FROM learning_days;")));
    for (const QString& timestamp : {
             QStringLiteral("2027-03-27T20:00:00+01:00"),
             QStringLiteral("2027-03-28T20:00:00+02:00"),
             QStringLiteral("2027-03-29T20:00:00+02:00")}) {
        clock = QDateTime::fromString(timestamp, Qt::ISODate);
        QVERIFY2(repository.recordQuizCompletion(), qPrintable(DLDatabaseManager::instance().lastError()));
    }
    QCOMPARE(repository.currentStreak(), 3);
    const QVariantMap streakState = repository.streakState();
    QCOMPARE(streakState.value(QStringLiteral("completedToday")).toBool(), true);
    QCOMPARE(streakState.value(QStringLiteral("today")).toString(), QStringLiteral("2027-03-29"));
}

void TestLearningDayRepository::currentStreakCountsRequiredLengths_data()
{
    QTest::addColumn<int>("completedDayCount");

    for (const int count : {0, 1, 2, 7, 8, 10, 11, 14, 15, 30}) {
        QTest::addRow("%d-days", count) << count;
    }
}

void TestLearningDayRepository::currentStreakCountsRequiredLengths()
{
    QFETCH(int, completedDayCount);

    const QDate anchorDate(2026, 11, 10);
    QDateTime clock(anchorDate.startOfDay(QTimeZone("Europe/Berlin")));
    DLLearningDayRepository repository(DLDatabaseManager::instance(), [&clock] { return clock; });

    for (int offset = completedDayCount - 1; offset >= 0; --offset) {
        clock = QDateTime(anchorDate.addDays(-offset), QTime(20, 0), QTimeZone("Europe/Berlin"));
        QVERIFY2(repository.recordQuizCompletion(), qPrintable(DLDatabaseManager::instance().lastError()));
    }

    clock = QDateTime(anchorDate, QTime(21, 0), QTimeZone("Europe/Berlin"));
    QCOMPARE(repository.currentStreak(), completedDayCount);
}

void TestLearningDayRepository::acknowledgementAdoptsCanonicalUuidByAccountAndDate()
{
    const QDateTime clock = QDateTime::fromString(QStringLiteral("2026-11-10T21:15:00+01:00"), Qt::ISODate);
    DLLearningDayRepository repository(DLDatabaseManager::instance(), [clock] { return clock; });
    QVERIFY(repository.recordQuizCompletion());

    const QVariantMap pending = DLDatabaseManager::instance().selectOneRow(
        QStringLiteral("SELECT event_id, entity_id, envelope_json FROM sync_outbox_events WHERE entity_type = 'learning_day';"));
    const QString canonicalId = QStringLiteral("8411a1aa-d70f-4428-b92e-e4dc7149e727");
    QVERIFY(pending.value(QStringLiteral("entity_id")).toString() != canonicalId);
    QJsonObject state = QJsonDocument::fromJson(
        pending.value(QStringLiteral("envelope_json")).toString().toUtf8()).object()
                            .value(QStringLiteral("payload")).toObject();
    state.insert(QStringLiteral("id"), canonicalId);
    const QJsonObject canonical{
        { QStringLiteral("entityType"), QStringLiteral("learning_day") },
        { QStringLiteral("entityId"), canonicalId },
        { QStringLiteral("operation"), QStringLiteral("create") },
        { QStringLiteral("state"), state }
    };

    QVERIFY2(DLDatabaseManager::instance().acknowledgeSyncOutboxEvent(
                 pending.value(QStringLiteral("event_id")).toString(),
                 42,
                 QString::fromUtf8(QJsonDocument(canonical).toJson(QJsonDocument::Compact))),
             qPrintable(DLDatabaseManager::instance().lastError()));
    QCOMPARE(DLDatabaseManager::instance().selectInt(QStringLiteral("SELECT COUNT(*) FROM sync_outbox_events;")), 0);
    QCOMPARE(DLDatabaseManager::instance().selectOneRow(
                 QStringLiteral("SELECT sync_id FROM learning_days;"))
                 .value(QStringLiteral("sync_id")).toString(),
             canonicalId);
}

void TestLearningDayRepository::missedDateResetsOnlyCurrentStreak()
{
    QDateTime clock;
    DLLearningDayRepository repository(DLDatabaseManager::instance(), [&clock] { return clock; });

    clock = QDateTime::fromString(QStringLiteral("2026-05-01T12:00:00+02:00"), Qt::ISODate);
    QVERIFY(repository.recordQuizCompletion());
    clock = QDateTime::fromString(QStringLiteral("2026-05-03T12:00:00+02:00"), Qt::ISODate);
    QVERIFY(repository.recordQuizCompletion());
    QCOMPARE(repository.currentStreak(), 1);

    clock = QDateTime::fromString(QStringLiteral("2026-05-04T12:00:00+02:00"), Qt::ISODate);
    QCOMPARE(repository.currentStreak(), 1);
    QCOMPARE(repository.streakState().value(QStringLiteral("completedToday")).toBool(), false);

    clock = QDateTime::fromString(QStringLiteral("2026-05-05T12:00:00+02:00"), Qt::ISODate);
    QCOMPARE(repository.currentStreak(), 0);
    QCOMPARE(repository.recentCompletedDates(),
             QVariantList({QStringLiteral("2026-05-03"), QStringLiteral("2026-05-01")}));

    QVERIFY(repository.recordQuizCompletion());
    QCOMPARE(repository.currentStreak(), 1);
    QCOMPARE(repository.recentCompletedDates(),
             QVariantList({QStringLiteral("2026-05-05"),
                           QStringLiteral("2026-05-03"),
                           QStringLiteral("2026-05-01")}));

    QVERIFY(DLDatabaseManager::instance().executeSql(QStringLiteral("DELETE FROM sync_outbox_events;")));
    QVERIFY(DLDatabaseManager::instance().executeSql(QStringLiteral("DELETE FROM learning_days;")));
    for (const QString& timestamp : {
             QStringLiteral("2028-02-28T20:00:00+01:00"),
             QStringLiteral("2028-02-29T20:00:00+01:00"),
             QStringLiteral("2028-03-01T20:00:00+01:00")}) {
        clock = QDateTime::fromString(timestamp, Qt::ISODate);
        QVERIFY(repository.recordQuizCompletion());
    }
    QCOMPARE(repository.currentStreak(), 3);
}

void TestLearningDayRepository::accountIsolationAndReviewResetPreserveLearningDays()
{
    const QDateTime clock = QDateTime::fromString(QStringLiteral("2026-11-10T21:15:00+01:00"), Qt::ISODate);
    DLLearningDayRepository firstAccount(DLDatabaseManager::instance(), [clock] { return clock; });
    QVERIFY(firstAccount.recordQuizCompletion());

    DLWord word;
    word.germanWord = QStringLiteral("lernen");
    word.nativeTranslation = QStringLiteral("learn");
    const QString wordId = DLWordRepository(DLDatabaseManager::instance()).insertWord(word);
    QVERIFY(!wordId.isEmpty());
    QVERIFY(DLReviewStatsRepository(DLDatabaseManager::instance()).incrementCorrectAnswer(wordId));
    QVERIFY(DLReviewStatsRepository(DLDatabaseManager::instance()).resetStats(wordId));
    QCOMPARE(DLDatabaseManager::instance().selectInt(QStringLiteral("SELECT COUNT(*) FROM learning_days;")), 1);

    const QString secondUserId = QStringLiteral("04e45f2a-6676-4dc4-a38d-2b56e928a5ed");
    DLDatabaseManager::instance().setSyncContext(secondUserId, DLTestSupport::testDeviceId());
    DLLearningDayRepository secondAccount(DLDatabaseManager::instance(), [clock] { return clock; });
    QCOMPARE(secondAccount.currentStreak(), 0);
    QVERIFY(secondAccount.recordQuizCompletion());
    QCOMPARE(secondAccount.currentStreak(), 1);
    QCOMPARE(DLDatabaseManager::instance().selectInt(QStringLiteral("SELECT COUNT(*) FROM learning_days;")), 2);
}

QTEST_MAIN(TestLearningDayRepository)
#include "TestLearningDayRepository.moc"
