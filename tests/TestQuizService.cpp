#include <QtTest>

#include <QDir>
#include <QFile>
#include <QSet>
#include <QUuid>

#include "DLTestSupport.h"
#include "Managers/DLDatabaseManager.h"
#include "Models/DLWord.h"
#include "Models/DLWordGroup.h"
#include "Models/DLWordReviewStats.h"
#include "Repositories/DLGroupRepository.h"
#include "Repositories/DLReviewStatsRepository.h"
#include "Repositories/DLWordRepository.h"
#include "Services/DLQuizService.h"

class TestQuizService : public QObject
{
    Q_OBJECT

private slots:
    void init();
    void cleanup();

    void homeDataClassifiesAndDeduplicatesWords();
    void defaultLaunchUsesAvailableQuestionCount();

private:
    QString insertWord(const QString& german, const QString& native, const QStringList& groupIds = {});
    void setStats(const QString& wordId, int correct, int wrong, const QVariant& dueAt = {});

    QString m_dbPath;
};

void TestQuizService::init()
{
    m_dbPath = QDir::temp().filePath(QStringLiteral("de_vocab_test_%1.sqlite")
                                         .arg(QUuid::createUuid().toString(QUuid::WithoutBraces)));
    QFile::remove(m_dbPath);
    DLDatabaseManager::instance().closeDatabase();
    QVERIFY2(DLDatabaseManager::instance().openDatabase(m_dbPath),
             qPrintable(DLDatabaseManager::instance().lastError()));
    DLTestSupport::installSyncContext();
}

void TestQuizService::cleanup()
{
    DLDatabaseManager::instance().clearSyncContext();
    DLDatabaseManager::instance().closeDatabase();
    QFile::remove(m_dbPath);
}

QString TestQuizService::insertWord(const QString& german, const QString& native, const QStringList& groupIds)
{
    DLWord word;
    word.germanWord = german;
    word.nativeTranslation = native;
    word.partOfSpeech = QStringLiteral("Verb");
    word.groupSyncIds = groupIds;
    return DLWordRepository(DLDatabaseManager::instance()).insertWord(word);
}

void TestQuizService::setStats(const QString& wordId, int correct, int wrong, const QVariant& dueAt)
{
    DLWordReviewStats stats;
    stats.wordSyncId = wordId;
    stats.correctAnswers = correct;
    stats.wrongAnswers = wrong;
    stats.lastReviewedAt = 100;
    stats.dueAt = dueAt;
    QVERIFY(DLReviewStatsRepository(DLDatabaseManager::instance()).upsertStats(stats));
}

void TestQuizService::homeDataClassifiesAndDeduplicatesWords()
{
    DLGroupRepository groups(DLDatabaseManager::instance());
    DLWordGroup basics;
    basics.name = QStringLiteral("Basics");
    DLWordGroup travel;
    travel.name = QStringLiteral("Travel");
    const QString basicsId = groups.insertGroup(basics);
    const QString travelId = groups.insertGroup(travel);

    const QString hardId = insertWord(QStringLiteral("gehen"), QStringLiteral("go"), { basicsId, travelId });
    const QString masteredId = insertWord(QStringLiteral("kommen"), QStringLiteral("come"));
    const QString thresholdId = insertWord(QStringLiteral("sehen"), QStringLiteral("see"));
    const QString unreviewedId = insertWord(QStringLiteral("machen"), QStringLiteral("make"));
    QVERIFY(!hardId.isEmpty());
    QVERIFY(!masteredId.isEmpty());
    QVERIFY(!thresholdId.isEmpty());
    QVERIFY(!unreviewedId.isEmpty());

    setStats(hardId, 1, 2, 50);
    setStats(masteredId, 9, 1, 100);
    setStats(thresholdId, 5, 0);

    DLQuizService service(DLDatabaseManager::instance());
    const QVariantMap home = service.quizHomeData();
    const QVariantMap counts = home.value(QStringLiteral("counts")).toMap();
    QCOMPARE(counts.value(QStringLiteral("hard")).toInt(), 1);
    QCOMPARE(counts.value(QStringLiteral("learning")).toInt(), 2);
    QCOMPARE(counts.value(QStringLiteral("mastered")).toInt(), 1);

    const QVariantList rows = home.value(QStringLiteral("words")).toList();
    QCOMPARE(rows.size(), 4);
    QSet<QString> wordIds;
    QVariantMap hardRow;
    for (const QVariant& value : rows) {
        const QVariantMap row = value.toMap();
        wordIds.insert(row.value(QStringLiteral("id")).toString());
        if (row.value(QStringLiteral("id")).toString() == hardId) {
            hardRow = row;
        }
    }
    QCOMPARE(wordIds.size(), 4);
    QCOMPARE(rows.first().toMap().value(QStringLiteral("id")).toString(), hardId);
    QCOMPARE(hardRow.value(QStringLiteral("learning_state")).toString(), QStringLiteral("hard"));
    QCOMPARE(hardRow.value(QStringLiteral("attempt_count")).toInt(), 3);
    QCOMPARE(hardRow.value(QStringLiteral("success_percent")).toInt(), 33);
}

void TestQuizService::defaultLaunchUsesAvailableQuestionCount()
{
    QVERIFY(!insertWord(QStringLiteral("gehen"), QStringLiteral("go")).isEmpty());
    QVERIFY(!insertWord(QStringLiteral("kommen"), QStringLiteral("come")).isEmpty());
    QVERIFY(!insertWord(QStringLiteral("sehen"), QStringLiteral("see")).isEmpty());

    DLQuizService service(DLDatabaseManager::instance());
    QVERIFY2(service.startDefaultQuiz(QStringLiteral("translation")), qPrintable(service.lastError()));
    QCOMPARE(service.activeQuizType(), QStringLiteral("translation"));
    QCOMPARE(service.session().progress().value(QStringLiteral("total")).toInt(), 3);
}

QTEST_MAIN(TestQuizService)

#include "TestQuizService.moc"
