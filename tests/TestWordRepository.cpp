#include <QtTest>

#include <QDir>
#include <QFile>
#include <QJsonArray>
#include <QJsonDocument>
#include <QJsonObject>
#include <QUuid>

#include "DLTestSupport.h"
#include "Services/DLWordService.h"
#include "Managers/DLDatabaseManager.h"
#include "Models/DLWord.h"
#include "Models/DLWordGroup.h"
#include "Repositories/DLGroupRepository.h"
#include "Repositories/DLWordRepository.h"

class TestWordRepository : public QObject
{
    Q_OBJECT

private slots:
    void init();
    void cleanup();

    void insertWordReturnsValidId();
    void fetchWordByIdReturnsCorrectData();
    void updateWordChangesCoreFields();
    void deleteWordTombstonesWord();
    void duplicateDetectionUsesNormalizedWords();
    void duplicateDetectionAllowsDifferentTranslations();
    void wordExistsDoesNotReportDuplicateOnQueryFailure();
    void fetchAllWordsReturnsInsertedUngroupedWord();
    void fetchAllWordsExcludesSoftDeletedRows();
    void searchFindsGermanWordAndNativeTranslation_data();
    void searchFindsGermanWordAndNativeTranslation();
    void groupFilteringWorks();
    void sortModesWork_data();
    void sortModesWork();
    void insertingWordWithGroupStoresRelation();
    void deletingGroupSetsRelatedWordGroupIdToNull();
    void multiGroupMembershipCardinalityAndDeduplication();
    void updatingMembershipsWritesFullCurrentState();
    void deletingOneGroupPreservesWordAndOtherMemberships();
    void newFieldsRoundTripWithoutLoss();
    void editorPayloadRoundTripsThroughService();

private:
    QString m_dbPath;

    static DLWord word(const QString& german,
                       const QString& native,
                       const QString& partOfSpeech = QStringLiteral("phrase"),
                       const QString& article = QString(),
                       const QString& groupId = QString());
};

void TestWordRepository::init()
{
    m_dbPath = QDir::temp().filePath(QStringLiteral("de_vocab_test_%1.sqlite")
                                         .arg(QUuid::createUuid().toString(QUuid::WithoutBraces)));
    QFile::remove(m_dbPath);
    DLDatabaseManager::instance().closeDatabase();
    QVERIFY2(DLDatabaseManager::instance().openDatabase(m_dbPath),
             qPrintable(DLDatabaseManager::instance().lastError()));
    DLTestSupport::installSyncContext();
}

void TestWordRepository::cleanup()
{
    DLDatabaseManager::instance().clearSyncContext();
    DLDatabaseManager::instance().closeDatabase();
    QFile::remove(m_dbPath);
}

DLWord TestWordRepository::word(const QString& german,
                                const QString& native,
                                const QString& partOfSpeech,
                                const QString& article,
                                const QString& groupId)
{
    DLWord value;
    value.germanWord = german;
    value.nativeTranslation = native;
    value.partOfSpeech = partOfSpeech;
    value.article = article;
    value.groupSyncId = groupId;
    return value;
}

void TestWordRepository::insertWordReturnsValidId()
{
    DLWordRepository repository(DLDatabaseManager::instance());
    const QString wordId = repository.insertWord(word(QStringLiteral("Haus"), QStringLiteral("house"), QStringLiteral("Nomen"), QStringLiteral("das")));
    QVERIFY2(!wordId.isEmpty(), qPrintable(DLDatabaseManager::instance().lastError()));
    QVERIFY(!QUuid(wordId).isNull());
}

void TestWordRepository::fetchWordByIdReturnsCorrectData()
{
    DLWordRepository repository(DLDatabaseManager::instance());
    DLWord original = word(QStringLiteral("Haus"), QStringLiteral("house"), QStringLiteral("Nomen"), QStringLiteral("das"));
    original.nounForms.pluralForm = QStringLiteral("Haeuser");

    const QString wordId = repository.insertWord(original);
    const DLWord fetched = repository.fetchWordById(wordId);

    QCOMPARE(fetched.syncId, wordId);
    QCOMPARE(fetched.germanWord, original.germanWord);
    QCOMPARE(fetched.nativeTranslation, original.nativeTranslation);
    QCOMPARE(fetched.partOfSpeech, original.partOfSpeech);
    QCOMPARE(fetched.article, original.article);
    QCOMPARE(fetched.nounForms.pluralForm, original.nounForms.pluralForm);
}

void TestWordRepository::updateWordChangesCoreFields()
{
    DLWordRepository repository(DLDatabaseManager::instance());
    const QString wordId = repository.insertWord(word(QStringLiteral("Haus"), QStringLiteral("house")));

    DLWord update = word(QStringLiteral("Baum"), QStringLiteral("tree"), QStringLiteral("Nomen"), QStringLiteral("der"));
    update.syncId = wordId;
    update.nounForms.pluralForm = QStringLiteral("Baeume");

    QVERIFY2(repository.updateWord(update), qPrintable(DLDatabaseManager::instance().lastError()));
    const DLWord fetched = repository.fetchWordById(wordId);
    QCOMPARE(fetched.germanWord, update.germanWord);
    QCOMPARE(fetched.nativeTranslation, update.nativeTranslation);
    QCOMPARE(fetched.partOfSpeech, update.partOfSpeech);
    QCOMPARE(fetched.article, update.article);
    QCOMPARE(fetched.nounForms.pluralForm, update.nounForms.pluralForm);
}

void TestWordRepository::deleteWordTombstonesWord()
{
    DLWordRepository repository(DLDatabaseManager::instance());
    const QString wordId = repository.insertWord(word(QStringLiteral("Haus"), QStringLiteral("house")));

    QVERIFY2(repository.deleteWord(wordId), qPrintable(DLDatabaseManager::instance().lastError()));
    QCOMPARE(repository.fetchWordById(wordId).id, -1);
    QCOMPARE(repository.getWordCount(), 0);
    QCOMPARE(DLDatabaseManager::instance().selectInt(
                 QStringLiteral("SELECT COUNT(*) FROM words WHERE sync_id = :sync_id AND deleted_at IS NOT NULL;"),
                 {{ QStringLiteral(":sync_id"), wordId }}),
             1);
}

void TestWordRepository::duplicateDetectionUsesNormalizedWords()
{
    DLWordRepository repository(DLDatabaseManager::instance());
    QVERIFY(!repository.insertWord(word(QStringLiteral(" Haus "), QStringLiteral(" House "))).isEmpty());

    QVERIFY(repository.wordExists(QStringLiteral("haus"), QStringLiteral("house")));
    QVERIFY(repository.insertWord(word(QStringLiteral("haus"), QStringLiteral("house"))).isEmpty());
    QVERIFY(DLDatabaseManager::instance().lastError().contains(QStringLiteral("Duplicate")));
}

void TestWordRepository::duplicateDetectionAllowsDifferentTranslations()
{
    DLWordRepository repository(DLDatabaseManager::instance());
    QVERIFY(!repository.insertWord(word(QStringLiteral("Bank"), QStringLiteral("bench"))).isEmpty());

    QVERIFY(!repository.wordExists(QStringLiteral("Bank"), QStringLiteral("bank")));
    QVERIFY2(!repository.insertWord(word(QStringLiteral("Bank"), QStringLiteral("bank"))).isEmpty(),
             qPrintable(DLDatabaseManager::instance().lastError()));
}

void TestWordRepository::wordExistsDoesNotReportDuplicateOnQueryFailure()
{
    DLDatabaseManager::instance().closeDatabase();
    DLWordRepository repository(DLDatabaseManager::instance());

    QTest::ignoreMessage(QtWarningMsg, QRegularExpression(QStringLiteral(".*Failed SQL operation:.*")));
    QVERIFY(!repository.wordExists(QStringLiteral("Haus"), QStringLiteral("house")));
}

void TestWordRepository::fetchAllWordsReturnsInsertedUngroupedWord()
{
    DLWordRepository repository(DLDatabaseManager::instance());
    QVERIFY(!repository.insertWord(word(QStringLiteral("Haus"), QStringLiteral("house"), QStringLiteral("Nomen"), QStringLiteral("das"))).isEmpty());

    const QList<DLWord> words = repository.fetchAllWords(QStringLiteral("newest"));
    QCOMPARE(words.size(), 1);
    QCOMPARE(words.first().germanWord, QStringLiteral("Haus"));
    QCOMPARE(words.first().groupId, -1);
}

void TestWordRepository::fetchAllWordsExcludesSoftDeletedRows()
{
    DLWordRepository repository(DLDatabaseManager::instance());
    const QString activeId = repository.insertWord(word(QStringLiteral("Haus"), QStringLiteral("house")));
    const QString deletedId = repository.insertWord(word(QStringLiteral("Baum"), QStringLiteral("tree")));
    QVERIFY(!activeId.isEmpty());
    QVERIFY(!deletedId.isEmpty());

    QVERIFY2(DLDatabaseManager::instance().executeSql(
                 QStringLiteral("UPDATE words SET deleted_at = :deleted_at WHERE sync_id = :id;"),
                 {{ QStringLiteral(":deleted_at"), 10 }, { QStringLiteral(":id"), deletedId }}),
             qPrintable(DLDatabaseManager::instance().lastError()));

    const QList<DLWord> words = repository.fetchAllWords(QStringLiteral("newest"));
    QCOMPARE(words.size(), 1);
    QCOMPARE(words.first().syncId, activeId);
}

void TestWordRepository::searchFindsGermanWordAndNativeTranslation_data()
{
    QTest::addColumn<QString>("query");
    QTest::addColumn<QString>("expectedGermanWord");

    QTest::newRow("german") << QStringLiteral("Hau") << QStringLiteral("Haus");
    QTest::newRow("translation") << QStringLiteral("tree") << QStringLiteral("Baum");
}

void TestWordRepository::searchFindsGermanWordAndNativeTranslation()
{
    QFETCH(QString, query);
    QFETCH(QString, expectedGermanWord);

    DLWordRepository repository(DLDatabaseManager::instance());
    QVERIFY(!repository.insertWord(word(QStringLiteral("Haus"), QStringLiteral("house"))).isEmpty());
    QVERIFY(!repository.insertWord(word(QStringLiteral("Baum"), QStringLiteral("tree"))).isEmpty());

    const QList<DLWord> words = repository.searchWords(query);
    QCOMPARE(words.size(), 1);
    QCOMPARE(words.first().germanWord, expectedGermanWord);
}

void TestWordRepository::groupFilteringWorks()
{
    DLGroupRepository groups(DLDatabaseManager::instance());
    DLWordGroup basics;
    basics.name = QStringLiteral("Basics");
    DLWordGroup travel;
    travel.name = QStringLiteral("Travel");
    const QString basicsId = groups.insertGroup(basics);
    const QString travelId = groups.insertGroup(travel);

    DLWordRepository repository(DLDatabaseManager::instance());
    QVERIFY(!repository.insertWord(word(QStringLiteral("Haus"), QStringLiteral("house"), QStringLiteral("Nomen"), QStringLiteral("das"), basicsId)).isEmpty());
    QVERIFY(!repository.insertWord(word(QStringLiteral("Zug"), QStringLiteral("train"), QStringLiteral("Nomen"), QStringLiteral("der"), travelId)).isEmpty());

    const QList<DLWord> basicsWords = repository.fetchAllWords(QStringLiteral("newest"), basicsId);
    QCOMPARE(basicsWords.size(), 1);
    QCOMPARE(basicsWords.first().germanWord, QStringLiteral("Haus"));
}

void TestWordRepository::sortModesWork_data()
{
    QTest::addColumn<QString>("sortMode");
    QTest::addColumn<QString>("firstGermanWord");

    QTest::newRow("newest") << QStringLiteral("newest") << QStringLiteral("C Wort");
    QTest::newRow("oldest") << QStringLiteral("oldest") << QStringLiteral("B Wort");
    QTest::newRow("alphabetical") << QStringLiteral("az") << QStringLiteral("A Wort");
    QTest::newRow("reverse alphabetical") << QStringLiteral("za") << QStringLiteral("C Wort");
}

void TestWordRepository::sortModesWork()
{
    QFETCH(QString, sortMode);
    QFETCH(QString, firstGermanWord);

    DLWordRepository repository(DLDatabaseManager::instance());
    const QString bId = repository.insertWord(word(QStringLiteral("B Wort"), QStringLiteral("b")));
    const QString aId = repository.insertWord(word(QStringLiteral("A Wort"), QStringLiteral("a")));
    const QString cId = repository.insertWord(word(QStringLiteral("C Wort"), QStringLiteral("c")));
    QVERIFY(!bId.isEmpty());
    QVERIFY(!aId.isEmpty());
    QVERIFY(!cId.isEmpty());

    QVERIFY(DLDatabaseManager::instance().executeSql(QStringLiteral("UPDATE words SET created_at = :created_at WHERE sync_id = :id;"),
                                                     {{ QStringLiteral(":created_at"), 10 }, { QStringLiteral(":id"), bId }}));
    QVERIFY(DLDatabaseManager::instance().executeSql(QStringLiteral("UPDATE words SET created_at = :created_at WHERE sync_id = :id;"),
                                                     {{ QStringLiteral(":created_at"), 20 }, { QStringLiteral(":id"), aId }}));
    QVERIFY(DLDatabaseManager::instance().executeSql(QStringLiteral("UPDATE words SET created_at = :created_at WHERE sync_id = :id;"),
                                                     {{ QStringLiteral(":created_at"), 30 }, { QStringLiteral(":id"), cId }}));

    const QList<DLWord> words = repository.fetchAllWords(sortMode);
    QCOMPARE(words.size(), 3);
    QCOMPARE(words.first().germanWord, firstGermanWord);
}

void TestWordRepository::insertingWordWithGroupStoresRelation()
{
    DLGroupRepository groups(DLDatabaseManager::instance());
    DLWordGroup group;
    group.name = QStringLiteral("Basics");
    const QString groupId = groups.insertGroup(group);

    DLWordRepository repository(DLDatabaseManager::instance());
    const QString wordId = repository.insertWord(word(QStringLiteral("Haus"), QStringLiteral("house"), QStringLiteral("Nomen"), QStringLiteral("das"), groupId));

    QCOMPARE(repository.fetchWordById(wordId).groupSyncId, groupId);
}

void TestWordRepository::deletingGroupSetsRelatedWordGroupIdToNull()
{
    DLGroupRepository groups(DLDatabaseManager::instance());
    DLWordGroup group;
    group.name = QStringLiteral("Basics");
    const QString groupId = groups.insertGroup(group);

    DLWordRepository repository(DLDatabaseManager::instance());
    const QString wordId = repository.insertWord(word(QStringLiteral("Haus"), QStringLiteral("house"), QStringLiteral("Nomen"), QStringLiteral("das"), groupId));

    QVERIFY2(groups.deleteGroup(groupId), qPrintable(DLDatabaseManager::instance().lastError()));
    QVERIFY(repository.fetchWordById(wordId).groupSyncId.isEmpty());
}

void TestWordRepository::multiGroupMembershipCardinalityAndDeduplication()
{
    DLGroupRepository groups(DLDatabaseManager::instance());
    QStringList groupIds;
    for (int i = 0; i < 5; ++i) {
        DLWordGroup group;
        group.name = QStringLiteral("Group %1").arg(i);
        groupIds.append(groups.insertGroup(group));
    }

    DLWordRepository words(DLDatabaseManager::instance());
    DLWord fourGroups = word(QStringLiteral("fahren"), QStringLiteral("travel"), QStringLiteral("Verb"));
    fourGroups.groupSyncIds = groupIds.mid(0, 4);
    fourGroups.groupSyncIds.append(groupIds.first());
    const QString wordId = words.insertWord(fourGroups);
    QVERIFY2(!wordId.isEmpty(), qPrintable(DLDatabaseManager::instance().lastError()));
    QCOMPARE(words.fetchWordById(wordId).groupSyncIds.size(), 4);
    QCOMPARE(DLDatabaseManager::instance().selectInt(
                 QStringLiteral("SELECT COUNT(*) FROM word_group_memberships WHERE word_id = (SELECT id FROM words WHERE sync_id = :word_id);"),
                 {{QStringLiteral(":word_id"), wordId}}),
             4);

    DLWord tooMany = word(QStringLiteral("laufen"), QStringLiteral("run"), QStringLiteral("Verb"));
    tooMany.groupSyncIds = groupIds;
    QVERIFY(words.insertWord(tooMany).isEmpty());
    QVERIFY(DLDatabaseManager::instance().lastError().contains(QStringLiteral("at most four")));
    QCOMPARE(words.getWordCount(), 1);
    QCOMPARE(DLDatabaseManager::instance().selectInt(
                 QStringLiteral("SELECT COUNT(*) FROM sync_outbox_events WHERE entity_type = 'word';")),
             1);
}

void TestWordRepository::updatingMembershipsWritesFullCurrentState()
{
    DLGroupRepository groups(DLDatabaseManager::instance());
    QStringList groupIds;
    for (int i = 0; i < 4; ++i) {
        DLWordGroup group;
        group.name = QStringLiteral("Group %1").arg(i);
        groupIds.append(groups.insertGroup(group));
    }

    DLWordRepository words(DLDatabaseManager::instance());
    DLWord value = word(QStringLiteral("reisen"), QStringLiteral("travel"), QStringLiteral("Verb"));
    value.groupSyncIds = {groupIds.at(0)};
    const QString wordId = words.insertWord(value);
    QVERIFY(!wordId.isEmpty());

    value = words.fetchWordById(wordId);
    value.groupSyncIds = {groupIds.at(1), groupIds.at(2), groupIds.at(3), groupIds.at(1)};
    value.notes = QStringLiteral("updated memo");
    value.verbForms.praesensThirdPersonForm = QStringLiteral("reist");
    QVERIFY2(words.updateWord(value), qPrintable(DLDatabaseManager::instance().lastError()));

    const DLWord stored = words.fetchWordById(wordId);
    QStringList expectedGroupIds = {groupIds.at(1), groupIds.at(2), groupIds.at(3)};
    QStringList storedGroupIds = stored.groupSyncIds;
    expectedGroupIds.sort();
    storedGroupIds.sort();
    QCOMPARE(storedGroupIds, expectedGroupIds);
    QCOMPARE(stored.notes, value.notes);
    QCOMPARE(stored.verbForms.praesensThirdPersonForm, value.verbForms.praesensThirdPersonForm);

    const QVariantMap outbox = DLDatabaseManager::instance().selectOneRow(QStringLiteral(R"(
        SELECT envelope_json
        FROM sync_outbox_events
        WHERE entity_id = :entity_id AND operation = 'update'
        ORDER BY created_at DESC, rowid DESC
        LIMIT 1;
    )"), {{QStringLiteral(":entity_id"), wordId}});
    const QJsonObject payload = QJsonDocument::fromJson(
        outbox.value(QStringLiteral("envelope_json")).toString().toUtf8()).object()
                                    .value(QStringLiteral("payload")).toObject();
    QCOMPARE(payload.value(QStringLiteral("group_ids")).toArray().size(), 3);
    QCOMPARE(payload.value(QStringLiteral("notes")).toString(), value.notes);
    QCOMPARE(payload.value(QStringLiteral("praesens_third_person_form")).toString(),
             value.verbForms.praesensThirdPersonForm);
    QVERIFY(payload.contains(QStringLiteral("literal_translation")));
    QVERIFY(payload.contains(QStringLiteral("plural_form")));
    QVERIFY(payload.contains(QStringLiteral("praeteritum_form")));
    QVERIFY(payload.contains(QStringLiteral("partizip_ii_form")));
    QVERIFY(payload.contains(QStringLiteral("positive_form")));
    QVERIFY(payload.contains(QStringLiteral("comparative_form")));
    QVERIFY(payload.contains(QStringLiteral("superlative_form")));
}

void TestWordRepository::deletingOneGroupPreservesWordAndOtherMemberships()
{
    DLGroupRepository groups(DLDatabaseManager::instance());
    DLWordGroup first;
    first.name = QStringLiteral("First");
    DLWordGroup second;
    second.name = QStringLiteral("Second");
    const QString firstId = groups.insertGroup(first);
    const QString secondId = groups.insertGroup(second);

    DLWord value = word(QStringLiteral("Zug"), QStringLiteral("train"), QStringLiteral("Nomen"), QStringLiteral("der"));
    value.groupSyncIds = {firstId, secondId};
    DLWordRepository words(DLDatabaseManager::instance());
    const QString wordId = words.insertWord(value);

    QVERIFY2(groups.deleteGroup(firstId), qPrintable(DLDatabaseManager::instance().lastError()));
    const DLWord stored = words.fetchWordById(wordId);
    QCOMPARE(stored.syncId, wordId);
    QCOMPARE(stored.groupSyncIds, QStringList{secondId});
}

void TestWordRepository::newFieldsRoundTripWithoutLoss()
{
    DLWord value = word(QStringLiteral("fahren"), QStringLiteral("travel"), QStringLiteral("Verb"));
    value.notes = QStringLiteral("memo");
    value.literalTranslation = QStringLiteral("literal");
    value.verbForms.praesensThirdPersonForm = QStringLiteral("fährt");
    value.verbForms.praeteritumForm = QStringLiteral("fuhr");
    value.verbForms.partizipIIForm = QStringLiteral("gefahren");

    DLWordRepository words(DLDatabaseManager::instance());
    const DLWord stored = words.fetchWordById(words.insertWord(value));
    QCOMPARE(stored.notes, value.notes);
    QCOMPARE(stored.literalTranslation, value.literalTranslation);
    QCOMPARE(stored.verbForms.praesensThirdPersonForm, value.verbForms.praesensThirdPersonForm);
    QCOMPARE(stored.verbForms.praeteritumForm, value.verbForms.praeteritumForm);
    QCOMPARE(stored.verbForms.partizipIIForm, value.verbForms.partizipIIForm);
}

void TestWordRepository::editorPayloadRoundTripsThroughService()
{
    auto& database = DLDatabaseManager::instance();
    DLWordService service(database);
    DLGroupRepository groups(database);
    QStringList ids;
    for (int i = 0; i < 4; ++i) {
        DLWordGroup group;
        group.name = QStringLiteral("Editor group %1").arg(i);
        ids.append(groups.insertGroup(group));
        QVERIFY(!ids.last().isEmpty());
    }
    const QVariantMap input = {
        {"german_word", "reisen"}, {"native_translation", "travel"},
        {"part_of_speech", "Verb"}, {"group_ids", ids},
        {"notes", "Travel memo"}, {"literal_translation", "retained literal"},
        {"praesens_third_person_form", "reist"}, {"praeteritum_form", "reiste"},
        {"partizip_ii_form", "gereist"}, {"positive_form", "retained positive"},
        {"comparative_form", "retained comparative"}, {"superlative_form", "retained superlative"},
        {"example_phrase_de", "Wir reisen"}, {"example_phrase_native", "We travel"}
    };
    const QString id = service.createWord(input);
    QVERIFY2(!id.isEmpty(), qPrintable(service.lastError()));
    auto loaded = service.wordById(id);
    // Match the editor payload: canonical memberships, without the legacy alias.
    loaded.remove("group_id");
    loaded.insert("native_translation", "journey");
    QVERIFY2(service.updateWord(id, loaded), qPrintable(service.lastError()));
    const auto saved = service.wordById(id);
    for (auto it = input.cbegin(); it != input.cend(); ++it) {
        if (it.key() == "group_ids") {
            auto actual = saved.value(it.key()).toStringList();
            auto expected = ids;
            actual.sort(); expected.sort();
            QCOMPARE(actual, expected);
        } else {
            QCOMPARE(saved.value(it.key()).toString(),
                     it.key() == "native_translation" ? QStringLiteral("journey") : it.value().toString());
        }
    }
    loaded.insert("group_ids", QStringList{});
    // Applying an empty selection removes all memberships.
    QVERIFY2(service.updateWord(id, loaded), qPrintable(service.lastError()));
    QVERIFY(service.wordById(id).value("group_ids").toStringList().isEmpty());
}

QTEST_MAIN(TestWordRepository)

#include "TestWordRepository.moc"
