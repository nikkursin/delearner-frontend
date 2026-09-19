#include <QtTest>

#include <QDir>
#include <QFile>
#include <QUuid>

#include "DLTestSupport.h"
#include "Managers/DLDatabaseManager.h"
#include "Models/DLWord.h"
#include "Models/DLWordGroup.h"
#include "Models/DLWordReviewStats.h"
#include "Repositories/DLGroupRepository.h"
#include "Repositories/DLReviewStatsRepository.h"
#include "Repositories/DLWordRepository.h"

class TestReviewStatsRepository : public QObject
{
    Q_OBJECT

private slots:
    void init();
    void cleanup();

    void statsRowIsCreatedOrUpsertedForWord();
    void incrementCorrectAnswerIncrementsCorrectCount();
    void incrementWrongAnswerIncrementsWrongCount();
    void lastReviewedAtIsUpdatedAfterAnswerIncrement();
    void upsertRejectsMissingWordUuid();
    void deletingWordKeepsReviewStatsForSync();
    void resettingStatsPreservesWordAndGroupMembership();

private:
    QString m_dbPath;

    QString insertWord();
};

void TestReviewStatsRepository::init()
{
    m_dbPath = QDir::temp().filePath(QStringLiteral("de_vocab_test_%1.sqlite")
                                         .arg(QUuid::createUuid().toString(QUuid::WithoutBraces)));
    QFile::remove(m_dbPath);
    DLDatabaseManager::instance().closeDatabase();
    QVERIFY2(DLDatabaseManager::instance().openDatabase(m_dbPath),
             qPrintable(DLDatabaseManager::instance().lastError()));
    DLTestSupport::installSyncContext();
}

void TestReviewStatsRepository::cleanup()
{
    DLDatabaseManager::instance().clearSyncContext();
    DLDatabaseManager::instance().closeDatabase();
    QFile::remove(m_dbPath);
}

QString TestReviewStatsRepository::insertWord()
{
    DLWord word;
    word.germanWord = QStringLiteral("Haus");
    word.nativeTranslation = QStringLiteral("house");
    word.partOfSpeech = QStringLiteral("Nomen");
    word.article = QStringLiteral("das");
    return DLWordRepository(DLDatabaseManager::instance()).insertWord(word);
}

void TestReviewStatsRepository::statsRowIsCreatedOrUpsertedForWord()
{
    const QString wordId = insertWord();
    QVERIFY(!QUuid(wordId).isNull());

    DLReviewStatsRepository repository(DLDatabaseManager::instance());
    QCOMPARE(repository.fetchStats(wordId).wordSyncId, wordId);

    DLWordReviewStats stats;
    stats.wordSyncId = wordId;
    stats.correctAnswers = 4;
    stats.wrongAnswers = 2;
    stats.easeFactor = 2.7;
    stats.intervalDays = 3;

    QVERIFY2(repository.upsertStats(stats), qPrintable(DLDatabaseManager::instance().lastError()));
    const DLWordReviewStats fetched = repository.fetchStats(wordId);
    QCOMPARE(fetched.wordSyncId, wordId);
    QCOMPARE(fetched.correctAnswers, 4);
    QCOMPARE(fetched.wrongAnswers, 2);
    QCOMPARE(fetched.intervalDays, 3);
    QCOMPARE(fetched.easeFactor, 2.7);
}

void TestReviewStatsRepository::incrementCorrectAnswerIncrementsCorrectCount()
{
    const QString wordId = insertWord();
    DLReviewStatsRepository repository(DLDatabaseManager::instance());

    QVERIFY2(repository.incrementCorrectAnswer(wordId), qPrintable(DLDatabaseManager::instance().lastError()));
    QCOMPARE(repository.fetchStats(wordId).correctAnswers, 1);
}

void TestReviewStatsRepository::incrementWrongAnswerIncrementsWrongCount()
{
    const QString wordId = insertWord();
    DLReviewStatsRepository repository(DLDatabaseManager::instance());

    QVERIFY2(repository.incrementWrongAnswer(wordId), qPrintable(DLDatabaseManager::instance().lastError()));
    QCOMPARE(repository.fetchStats(wordId).wrongAnswers, 1);
}

void TestReviewStatsRepository::lastReviewedAtIsUpdatedAfterAnswerIncrement()
{
    const QString wordId = insertWord();
    DLReviewStatsRepository repository(DLDatabaseManager::instance());

    QVERIFY2(repository.incrementCorrectAnswer(wordId), qPrintable(DLDatabaseManager::instance().lastError()));
    const DLWordReviewStats stats = repository.fetchStats(wordId);
    QVERIFY(stats.lastReviewedAt.isValid());
    QVERIFY(!stats.lastReviewedAt.isNull());
    QVERIFY(stats.lastReviewedAt.toLongLong() > 0);
}

void TestReviewStatsRepository::upsertRejectsMissingWordUuid()
{
    DLWordReviewStats stats;
    stats.wordSyncId = QUuid::createUuid().toString(QUuid::WithoutBraces);
    stats.correctAnswers = 1;

    DLReviewStatsRepository repository(DLDatabaseManager::instance());
    QVERIFY(!repository.upsertStats(stats));
}

void TestReviewStatsRepository::deletingWordKeepsReviewStatsForSync()
{
    const QString wordId = insertWord();
    DLReviewStatsRepository stats(DLDatabaseManager::instance());
    DLWordRepository words(DLDatabaseManager::instance());

    QVERIFY(stats.incrementWrongAnswer(wordId));
    QVERIFY2(words.deleteWord(wordId), qPrintable(DLDatabaseManager::instance().lastError()));
    QCOMPARE(DLDatabaseManager::instance().selectInt(
                 QStringLiteral("SELECT COUNT(*) FROM word_review_stats WHERE word_sync_id = :word_id;"),
                 {{ QStringLiteral(":word_id"), wordId }}),
             1);
}

void TestReviewStatsRepository::resettingStatsPreservesWordAndGroupMembership()
{
    DLWordGroup group;
    group.name = QStringLiteral("Basics");
    const QString groupId = DLGroupRepository(DLDatabaseManager::instance()).insertGroup(group);
    QVERIFY(!groupId.isEmpty());

    DLWord word;
    word.germanWord = QStringLiteral("Baum");
    word.nativeTranslation = QStringLiteral("tree");
    word.partOfSpeech = QStringLiteral("Nomen");
    word.article = QStringLiteral("der");
    word.groupSyncIds = { groupId };
    DLWordRepository words(DLDatabaseManager::instance());
    const QString wordId = words.insertWord(word);
    QVERIFY(!wordId.isEmpty());

    DLReviewStatsRepository stats(DLDatabaseManager::instance());
    DLWordReviewStats reviewed;
    reviewed.wordSyncId = wordId;
    reviewed.correctAnswers = 7;
    reviewed.wrongAnswers = 2;
    reviewed.lastReviewedAt = 100;
    reviewed.easeFactor = 3.0;
    reviewed.intervalDays = 5;
    reviewed.dueAt = 200;
    QVERIFY(stats.upsertStats(reviewed));

    const int outboxBeforeReset = DLDatabaseManager::instance().selectInt(
        QStringLiteral("SELECT COUNT(*) FROM sync_outbox_events;"));
    QVERIFY2(stats.resetStats(wordId), qPrintable(DLDatabaseManager::instance().lastError()));

    const DLWordReviewStats reset = stats.fetchStats(wordId);
    QCOMPARE(reset.correctAnswers, 0);
    QCOMPARE(reset.wrongAnswers, 0);
    QVERIFY(reset.lastReviewedAt.isNull());
    QCOMPARE(reset.easeFactor, 2.5);
    QCOMPARE(reset.intervalDays, 0);
    QVERIFY(reset.dueAt.isNull());

    const DLWord storedWord = words.fetchWordById(wordId);
    QCOMPARE(storedWord.syncId, wordId);
    QVERIFY(storedWord.groupSyncIds.contains(groupId));
    QCOMPARE(DLDatabaseManager::instance().selectInt(
                 QStringLiteral("SELECT COUNT(*) FROM sync_outbox_events;")),
             outboxBeforeReset + 1);
}

QTEST_MAIN(TestReviewStatsRepository)

#include "TestReviewStatsRepository.moc"
