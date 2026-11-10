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
    void customTranslationSetupFiltersAndDeduplicatesWords();
    void customTranslationSetupSupportsBothDirectionsAndOneQuestion();
    void scoreTierBoundaries_data();
    void scoreTierBoundaries();
    void translationSessionPresentsFourChoicesAndRecordsEachAnswerOnce();
    void retryRestartsSameSessionWithoutDuplicatingStatistics();
    void translationSessionLeavesUnansweredQuestionUntouched();
    void customArticleSetupFiltersDeduplicatesAndSupportsPluralOnlyNouns();
    void articleSessionAcceptsCanonicalArticles_data();
    void articleSessionAcceptsCanonicalArticles();
    void articleSessionRecordsOneResultAndFinishes();
    void articleSessionLeavesUnansweredQuestionUntouched();
    void zeroAnswerSessionDoesNotCompleteLearningDay();

private:
    QString insertWord(const QString& german, const QString& native, const QStringList& groupIds = {});
    QString insertNoun(const QString& german,
                       const QString& native,
                       const QString& article,
                       const QStringList& groupIds = {});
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

QString TestQuizService::insertNoun(const QString& german,
                                    const QString& native,
                                    const QString& article,
                                    const QStringList& groupIds)
{
    DLWord word;
    word.germanWord = german;
    word.nativeTranslation = native;
    word.partOfSpeech = QStringLiteral("noun");
    word.article = article;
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

void TestQuizService::customTranslationSetupFiltersAndDeduplicatesWords()
{
    DLGroupRepository groups(DLDatabaseManager::instance());
    DLWordGroup basics;
    basics.name = QStringLiteral("Basics");
    DLWordGroup travel;
    travel.name = QStringLiteral("Travel");
    const QString basicsId = groups.insertGroup(basics);
    const QString travelId = groups.insertGroup(travel);

    const QString hardId = insertWord(QStringLiteral("gehen"), QStringLiteral("go"), { basicsId, travelId });
    const QString learningId = insertWord(QStringLiteral("kommen"), QStringLiteral("come"), { travelId });
    const QString masteredId = insertWord(QStringLiteral("sehen"), QStringLiteral("see"), { basicsId });
    setStats(hardId, 1, 2);
    setStats(masteredId, 9, 1);

    DLQuizService service(DLDatabaseManager::instance());
    QCOMPARE(service.availableTranslationQuizQuestionCount(
                 { basicsId, travelId },
                 { QStringLiteral("Verb") },
                 { QStringLiteral("hard"), QStringLiteral("learning") }),
             2);
    QVERIFY(service.canStartTranslationQuiz(
        { basicsId, travelId },
        { QStringLiteral("Verb") },
        { QStringLiteral("hard"), QStringLiteral("learning") },
        2,
        QStringLiteral("german_to_native")));
    QVERIFY(!service.canStartTranslationQuiz(
        { basicsId, travelId },
        { QStringLiteral("Verb") },
        { QStringLiteral("hard"), QStringLiteral("learning") },
        3,
        QStringLiteral("german_to_native")));
    QCOMPARE(service.lastError(), QStringLiteral("This setup only has 2 available words."));
    QCOMPARE(service.availableTranslationQuizQuestionCount(
                 {},
                 {},
                 { QStringLiteral("hard"), QStringLiteral("learning"), QStringLiteral("mastered") }),
             0);
    QVERIFY(!learningId.isEmpty());
}

void TestQuizService::customTranslationSetupSupportsBothDirectionsAndOneQuestion()
{
    QVERIFY(!insertWord(QStringLiteral("gehen"), QStringLiteral("go")).isEmpty());

    DLQuizService service(DLDatabaseManager::instance());
    const QStringList parts = { QStringLiteral("Verb") };
    const QStringList states = { QStringLiteral("learning") };
    QVERIFY2(service.startTranslationQuiz({}, parts, states, 1, QStringLiteral("native_to_german")),
             qPrintable(service.lastError()));

    const QVariantMap question = service.session().currentQuestion();
    QCOMPARE(question.value(QStringLiteral("prompt")).toString(), QStringLiteral("go"));
    QCOMPARE(question.value(QStringLiteral("answer")).toString(), QStringLiteral("gehen"));
    QCOMPARE(question.value(QStringLiteral("instruction")).toString(), QStringLiteral("Choose the German translation."));
    QCOMPARE(question.value(QStringLiteral("options")).toList().size(), 1);
}

void TestQuizService::translationSessionPresentsFourChoicesAndRecordsEachAnswerOnce()
{
    QVERIFY(!insertWord(QStringLiteral("gehen"), QStringLiteral("go")).isEmpty());
    QVERIFY(!insertWord(QStringLiteral("kommen"), QStringLiteral("come")).isEmpty());
    QVERIFY(!insertWord(QStringLiteral("sehen"), QStringLiteral("see")).isEmpty());
    QVERIFY(!insertWord(QStringLiteral("machen"), QStringLiteral("make")).isEmpty());

    DLQuizService service(DLDatabaseManager::instance());
    QVERIFY2(service.startTranslationQuiz(
                 {},
                 { QStringLiteral("Verb") },
                 { QStringLiteral("learning") },
                 2,
                 QStringLiteral("german_to_native")),
             qPrintable(service.lastError()));

    const QVariantMap firstQuestion = service.session().currentQuestion();
    QCOMPARE(firstQuestion.value(QStringLiteral("options")).toList().size(), 4);
    const QString firstWordId = firstQuestion.value(QStringLiteral("wordId")).toString();
    const QString firstAnswer = firstQuestion.value(QStringLiteral("answer")).toString();

    const QVariantMap firstSubmission = service.session().submitAnswer(firstAnswer);
    QVERIFY(firstSubmission.value(QStringLiteral("isCorrect")).toBool());
    QCOMPARE(service.session().progress().value(QStringLiteral("number")).toInt(), 1);
    QCOMPARE(service.session().progress().value(QStringLiteral("answered")).toInt(), 1);

    const QVariantMap duplicateSubmission = service.session().submitAnswer(QStringLiteral("not the answer"));
    QCOMPARE(duplicateSubmission.value(QStringLiteral("selectedAnswer")).toString(), firstAnswer);
    QCOMPARE(service.session().progress().value(QStringLiteral("answered")).toInt(), 1);
    const DLWordReviewStats firstStats = DLReviewStatsRepository(DLDatabaseManager::instance()).fetchStats(firstWordId);
    QCOMPARE(firstStats.correctAnswers, 1);
    QCOMPARE(firstStats.wrongAnswers, 0);

    QVERIFY(service.session().nextQuestion());
    QCOMPARE(service.session().progress().value(QStringLiteral("number")).toInt(), 2);
    QCOMPARE(service.session().progress().value(QStringLiteral("answered")).toInt(), 1);

    const QVariantMap secondQuestion = service.session().currentQuestion();
    QCOMPARE(secondQuestion.value(QStringLiteral("options")).toList().size(), 4);
    const QString secondWordId = secondQuestion.value(QStringLiteral("wordId")).toString();
    const QString secondAnswer = secondQuestion.value(QStringLiteral("answer")).toString();
    const QStringList secondOptions = secondQuestion.value(QStringLiteral("options")).toStringList();
    QString wrongAnswer;
    for (const QString& option : secondOptions) {
        if (option != secondAnswer) {
            wrongAnswer = option;
            break;
        }
    }
    QVERIFY(!wrongAnswer.isEmpty());

    const QVariantMap wrongSubmission = service.session().submitAnswer(wrongAnswer);
    QVERIFY(!wrongSubmission.value(QStringLiteral("isCorrect")).toBool());
    QCOMPARE(wrongSubmission.value(QStringLiteral("feedback")).toString(),
             QStringLiteral("Correct answer: %1").arg(secondAnswer));
    service.session().submitAnswer(secondAnswer);

    const DLWordReviewStats secondStats = DLReviewStatsRepository(DLDatabaseManager::instance()).fetchStats(secondWordId);
    QCOMPARE(secondStats.correctAnswers, 0);
    QCOMPARE(secondStats.wrongAnswers, 1);
    QCOMPARE(service.session().progress().value(QStringLiteral("answered")).toInt(), 2);

    QVERIFY(!service.session().nextQuestion());
    QVERIFY(service.session().isFinished());
    const QVariantMap result = service.session().result();
    QCOMPARE(result.value(QStringLiteral("answered")).toInt(), 2);
    QCOMPARE(result.value(QStringLiteral("correct")).toInt(), 1);
    QCOMPARE(result.value(QStringLiteral("wrong")).toInt(), 1);
    QCOMPARE(result.value(QStringLiteral("accuracy")).toInt(), 50);
    QCOMPARE(result.value(QStringLiteral("scoreTier")).toString(), QStringLiteral("good"));
    QCOMPARE(DLDatabaseManager::instance().selectInt(QStringLiteral("SELECT COUNT(*) FROM learning_days;")), 1);
    QCOMPARE(DLDatabaseManager::instance().selectInt(
                 QStringLiteral("SELECT COUNT(*) FROM sync_outbox_events WHERE entity_type = 'learning_day';")),
             1);
}

void TestQuizService::scoreTierBoundaries_data()
{
    QTest::addColumn<int>("accuracy");
    QTest::addColumn<QString>("expectedTier");

    QTest::newRow("zero") << 0 << QStringLiteral("practice");
    QTest::newRow("practice-upper-boundary") << 40 << QStringLiteral("practice");
    QTest::newRow("good-lower-boundary") << 41 << QStringLiteral("good");
    QTest::newRow("good-upper-boundary") << 80 << QStringLiteral("good");
    QTest::newRow("excellent-lower-boundary") << 81 << QStringLiteral("excellent");
    QTest::newRow("perfect") << 100 << QStringLiteral("excellent");
}

void TestQuizService::scoreTierBoundaries()
{
    QFETCH(int, accuracy);
    QFETCH(QString, expectedTier);

    QCOMPARE(DLQuizResult::tierForAccuracy(accuracy), expectedTier);
}

void TestQuizService::retryRestartsSameSessionWithoutDuplicatingStatistics()
{
    const QString wordId = insertWord(QStringLiteral("gehen"), QStringLiteral("go"));
    QVERIFY(!wordId.isEmpty());

    DLQuizService service(DLDatabaseManager::instance());
    QVERIFY2(service.startTranslationQuiz(
                 {},
                 { QStringLiteral("Verb") },
                 { QStringLiteral("learning") },
                 1,
                 QStringLiteral("native_to_german")),
             qPrintable(service.lastError()));

    const QVariantMap originalQuestion = service.session().currentQuestion();
    service.session().submitAnswer(originalQuestion.value(QStringLiteral("answer")).toString());
    QVERIFY(!service.session().nextQuestion());
    QVERIFY(service.session().isFinished());

    const DLWordReviewStats completedStats = DLReviewStatsRepository(DLDatabaseManager::instance()).fetchStats(wordId);
    QCOMPARE(completedStats.correctAnswers, 1);
    QCOMPARE(completedStats.wrongAnswers, 0);

    QVERIFY2(service.retryQuiz(), qPrintable(service.lastError()));
    QVERIFY(service.session().isActive());
    QVERIFY(!service.session().isFinished());
    const QVariantMap restartedProgress = service.session().progress();
    QCOMPARE(restartedProgress.value(QStringLiteral("total")).toInt(), 1);
    QCOMPARE(restartedProgress.value(QStringLiteral("answered")).toInt(), 0);
    QCOMPARE(restartedProgress.value(QStringLiteral("correct")).toInt(), 0);
    QCOMPARE(restartedProgress.value(QStringLiteral("wrong")).toInt(), 0);

    const QVariantMap restartedQuestion = service.session().currentQuestion();
    QCOMPARE(restartedQuestion.value(QStringLiteral("wordId")), originalQuestion.value(QStringLiteral("wordId")));
    QCOMPARE(restartedQuestion.value(QStringLiteral("prompt")), originalQuestion.value(QStringLiteral("prompt")));
    QCOMPARE(restartedQuestion.value(QStringLiteral("answer")), originalQuestion.value(QStringLiteral("answer")));
    QCOMPARE(restartedQuestion.value(QStringLiteral("options")), originalQuestion.value(QStringLiteral("options")));
    QVERIFY(!restartedQuestion.value(QStringLiteral("isAnswered")).toBool());
    QVERIFY(restartedQuestion.value(QStringLiteral("selectedAnswer")).toString().isEmpty());

    const DLWordReviewStats retriedStats = DLReviewStatsRepository(DLDatabaseManager::instance()).fetchStats(wordId);
    QCOMPARE(retriedStats.correctAnswers, completedStats.correctAnswers);
    QCOMPARE(retriedStats.wrongAnswers, completedStats.wrongAnswers);
}

void TestQuizService::translationSessionLeavesUnansweredQuestionUntouched()
{
    const QString wordId = insertWord(QStringLiteral("gehen"), QStringLiteral("go"));
    QVERIFY(!wordId.isEmpty());

    DLQuizService service(DLDatabaseManager::instance());
    QVERIFY2(service.startTranslationQuiz(
                 {},
                 { QStringLiteral("Verb") },
                 { QStringLiteral("learning") },
                 1,
                 QStringLiteral("german_to_native")),
             qPrintable(service.lastError()));

    service.resetQuiz();
    const DLWordReviewStats stats = DLReviewStatsRepository(DLDatabaseManager::instance()).fetchStats(wordId);
    QCOMPARE(stats.correctAnswers, 0);
    QCOMPARE(stats.wrongAnswers, 0);
    QVERIFY(!stats.lastReviewedAt.isValid() || stats.lastReviewedAt.isNull());
}

void TestQuizService::customArticleSetupFiltersDeduplicatesAndSupportsPluralOnlyNouns()
{
    DLGroupRepository groups(DLDatabaseManager::instance());
    DLWordGroup basics;
    basics.name = QStringLiteral("Basics");
    DLWordGroup travel;
    travel.name = QStringLiteral("Travel");
    const QString basicsId = groups.insertGroup(basics);
    const QString travelId = groups.insertGroup(travel);

    const QString hardPluralId = insertNoun(
        QStringLiteral("Eltern"),
        QStringLiteral("parents"),
        QStringLiteral("plural_only"),
        { basicsId, travelId });
    const QString learningId = insertNoun(
        QStringLiteral("Tuer"),
        QStringLiteral("door"),
        QStringLiteral("die"),
        { travelId });
    const QString masteredId = insertNoun(
        QStringLiteral("Haus"),
        QStringLiteral("house"),
        QStringLiteral("das"),
        { basicsId });
    setStats(hardPluralId, 1, 2);
    setStats(masteredId, 9, 1);

    DLQuizService service(DLDatabaseManager::instance());
    const QStringList allStates = {
        QStringLiteral("hard"),
        QStringLiteral("learning"),
        QStringLiteral("mastered")
    };
    QCOMPARE(service.availableArticleQuizQuestionCount({ basicsId, travelId }, allStates), 3);
    QCOMPARE(service.availableArticleQuizQuestionCount(
                 { basicsId, travelId },
                 { QStringLiteral("hard") }),
             1);
    QVERIFY(!service.canStartArticleQuiz({ basicsId }, {}, 1));
    QCOMPARE(service.lastError(), QStringLiteral("Select at least one learning state."));
    QVERIFY(!service.canStartArticleQuiz(
        { basicsId, travelId },
        { QStringLiteral("hard") },
        2));
    QCOMPARE(service.lastError(), QStringLiteral("This setup only has 1 available noun."));

    QVERIFY2(service.startArticleQuiz(
                 { basicsId, travelId },
                 { QStringLiteral("hard") },
                 1),
             qPrintable(service.lastError()));
    const QVariantMap question = service.session().currentQuestion();
    QCOMPARE(question.value(QStringLiteral("wordId")).toString(), hardPluralId);
    QCOMPARE(question.value(QStringLiteral("answer")).toString(), QStringLiteral("Plural"));
    QCOMPARE(question.value(QStringLiteral("options")).toStringList(),
             QStringList({
                 QStringLiteral("der"),
                 QStringLiteral("die"),
                 QStringLiteral("das"),
                 QStringLiteral("Plural")
             }));
    QVERIFY(!learningId.isEmpty());
}

void TestQuizService::articleSessionAcceptsCanonicalArticles_data()
{
    QTest::addColumn<QString>("storedArticle");
    QTest::addColumn<QString>("expectedAnswer");

    QTest::newRow("der") << QStringLiteral("der") << QStringLiteral("der");
    QTest::newRow("die") << QStringLiteral("die") << QStringLiteral("die");
    QTest::newRow("das") << QStringLiteral("das") << QStringLiteral("das");
    QTest::newRow("plural-only") << QStringLiteral("plural_only") << QStringLiteral("Plural");
}

void TestQuizService::articleSessionAcceptsCanonicalArticles()
{
    QFETCH(QString, storedArticle);
    QFETCH(QString, expectedAnswer);

    const QString wordId = insertNoun(
        QStringLiteral("Testwort"),
        QStringLiteral("test word"),
        storedArticle);
    QVERIFY(!wordId.isEmpty());

    DLQuizService service(DLDatabaseManager::instance());
    QVERIFY2(service.startArticleQuiz({}, { QStringLiteral("learning") }, 1),
             qPrintable(service.lastError()));

    const QVariantMap question = service.session().currentQuestion();
    QCOMPARE(question.value(QStringLiteral("answer")).toString(), expectedAnswer);
    QCOMPARE(question.value(QStringLiteral("options")).toStringList(),
             QStringList({
                 QStringLiteral("der"),
                 QStringLiteral("die"),
                 QStringLiteral("das"),
                 QStringLiteral("Plural")
             }));

    const QVariantMap answered = service.session().submitAnswer(expectedAnswer);
    QVERIFY(answered.value(QStringLiteral("isCorrect")).toBool());
    QCOMPARE(answered.value(QStringLiteral("selectedAnswer")).toString(), expectedAnswer);
}

void TestQuizService::articleSessionRecordsOneResultAndFinishes()
{
    const QString wordId = insertNoun(
        QStringLiteral("Tisch"),
        QStringLiteral("table"),
        QStringLiteral("der"));
    QVERIFY(!wordId.isEmpty());

    DLQuizService service(DLDatabaseManager::instance());
    QVERIFY2(service.startArticleQuiz({}, { QStringLiteral("learning") }, 1),
             qPrintable(service.lastError()));

    const QVariantMap firstSubmission = service.session().submitAnswer(QStringLiteral("die"));
    QVERIFY(firstSubmission.value(QStringLiteral("isAnswered")).toBool());
    QVERIFY(!firstSubmission.value(QStringLiteral("isCorrect")).toBool());
    QCOMPARE(firstSubmission.value(QStringLiteral("feedback")).toString(),
             QStringLiteral("Correct answer: der"));

    const QVariantMap duplicateSubmission = service.session().submitAnswer(QStringLiteral("der"));
    QCOMPARE(duplicateSubmission.value(QStringLiteral("selectedAnswer")).toString(),
             QStringLiteral("die"));

    const DLWordReviewStats stats = DLReviewStatsRepository(DLDatabaseManager::instance()).fetchStats(wordId);
    QCOMPARE(stats.correctAnswers, 0);
    QCOMPARE(stats.wrongAnswers, 1);
    QCOMPARE(service.session().progress().value(QStringLiteral("answered")).toInt(), 1);

    QVERIFY(!service.session().nextQuestion());
    QVERIFY(service.session().isFinished());
    const QVariantMap result = service.session().result();
    QCOMPARE(result.value(QStringLiteral("total")).toInt(), 1);
    QCOMPARE(result.value(QStringLiteral("answered")).toInt(), 1);
    QCOMPARE(result.value(QStringLiteral("wrong")).toInt(), 1);
    QCOMPARE(DLDatabaseManager::instance().selectInt(QStringLiteral("SELECT COUNT(*) FROM learning_days;")), 1);
}

void TestQuizService::articleSessionLeavesUnansweredQuestionUntouched()
{
    const QString wordId = insertNoun(
        QStringLiteral("Eltern"),
        QStringLiteral("parents"),
        QStringLiteral("plural_only"));
    QVERIFY(!wordId.isEmpty());

    DLQuizService service(DLDatabaseManager::instance());
    QVERIFY2(service.startArticleQuiz({}, { QStringLiteral("learning") }, 1),
             qPrintable(service.lastError()));
    QCOMPARE(service.session().currentQuestion().value(QStringLiteral("answer")).toString(),
             QStringLiteral("Plural"));

    service.resetQuiz();
    const DLWordReviewStats stats = DLReviewStatsRepository(DLDatabaseManager::instance()).fetchStats(wordId);
    QCOMPARE(stats.correctAnswers, 0);
    QCOMPARE(stats.wrongAnswers, 0);
    QVERIFY(!stats.lastReviewedAt.isValid() || stats.lastReviewedAt.isNull());
}

void TestQuizService::zeroAnswerSessionDoesNotCompleteLearningDay()
{
    QVERIFY(!insertWord(QStringLiteral("gehen"), QStringLiteral("go")).isEmpty());

    DLQuizService service(DLDatabaseManager::instance());
    QVERIFY2(service.startTranslationQuiz(
                 {},
                 { QStringLiteral("Verb") },
                 { QStringLiteral("learning") },
                 1,
                 QStringLiteral("german_to_native")),
             qPrintable(service.lastError()));

    QVERIFY(!service.session().nextQuestion());
    QVERIFY(service.session().isFinished());
    QCOMPARE(service.session().result().value(QStringLiteral("answered")).toInt(), 0);
    QCOMPARE(DLDatabaseManager::instance().selectInt(QStringLiteral("SELECT COUNT(*) FROM learning_days;")), 0);
    QCOMPARE(DLDatabaseManager::instance().selectInt(
                 QStringLiteral("SELECT COUNT(*) FROM sync_outbox_events WHERE entity_type = 'learning_day';")),
             0);
}

QTEST_MAIN(TestQuizService)

#include "TestQuizService.moc"
