#include "DLQuizRepository.h"

#include "DLDatabaseManager.h"
#include "DLWordRepository.h"
#include "../Models/DLModelMappers.h"

DLQuizRepository::DLQuizRepository(DLDatabaseManager& database)
    : m_database(database)
{
}

QList<DLWord> DLQuizRepository::fetchRandomWords(int limit, const QString& groupSyncId)
{
    QString sql = QStringLiteral("SELECT %1 FROM %2 WHERE w.deleted_at IS NULL")
                      .arg(DLWordRepository::wordSelectColumns(), DLWordRepository::wordFromClause());
    QVariantMap args = {{ QStringLiteral(":limit"), limit }};

    if (!groupSyncId.trimmed().isEmpty()) {
        sql += QStringLiteral(" AND w.group_sync_id = :group_sync_id");
        args.insert(QStringLiteral(":group_sync_id"), groupSyncId.trimmed());
    }

    sql += QStringLiteral(" ORDER BY RANDOM() LIMIT :limit;");
    return fetchWords(sql, args);
}

QList<DLWord> DLQuizRepository::fetchTranslationQuizWords(int limit, const QString& groupSyncId, const QString& partOfSpeech)
{
    QString sql = QStringLiteral(R"(
        SELECT %1
        FROM %2
        WHERE w.deleted_at IS NULL
          AND TRIM(COALESCE(w.native_translation, '')) != ''
    )").arg(DLWordRepository::wordSelectColumns(), DLWordRepository::wordFromClause());

    QVariantMap args = {{ QStringLiteral(":limit"), limit }};

    const QString trimmedPartOfSpeech = partOfSpeech.trimmed();
    if (!trimmedPartOfSpeech.isEmpty() && trimmedPartOfSpeech != QStringLiteral("All")) {
        sql += QStringLiteral(" AND w.part_of_speech = :part_of_speech");
        args.insert(QStringLiteral(":part_of_speech"), trimmedPartOfSpeech);
    }

    if (!groupSyncId.trimmed().isEmpty()) {
        sql += QStringLiteral(" AND w.group_sync_id = :group_sync_id");
        args.insert(QStringLiteral(":group_sync_id"), groupSyncId.trimmed());
    }

    sql += QStringLiteral(" ORDER BY RANDOM() LIMIT :limit;");
    return fetchWords(sql, args);
}

QList<DLWord> DLQuizRepository::fetchTranslationQuizWords(const QStringList& groupSyncIds,
                                                          const QStringList& partsOfSpeech)
{
    QString sql = QStringLiteral(R"(
        SELECT %1
        FROM %2
        WHERE w.deleted_at IS NULL
          AND TRIM(COALESCE(w.native_translation, '')) != ''
    )").arg(DLWordRepository::wordSelectColumns(), DLWordRepository::wordFromClause());
    QVariantMap args;

    QStringList partPlaceholders;
    for (int i = 0; i < partsOfSpeech.size(); ++i) {
        const QString placeholder = QStringLiteral(":part_of_speech_%1").arg(i);
        partPlaceholders.append(placeholder);
        args.insert(placeholder, partsOfSpeech.at(i).trimmed());
    }
    if (!partPlaceholders.isEmpty()) {
        sql += QStringLiteral(" AND w.part_of_speech IN (%1)").arg(partPlaceholders.join(QStringLiteral(", ")));
    }

    QStringList groupPlaceholders;
    for (int i = 0; i < groupSyncIds.size(); ++i) {
        const QString placeholder = QStringLiteral(":group_sync_id_%1").arg(i);
        groupPlaceholders.append(placeholder);
        args.insert(placeholder, groupSyncIds.at(i).trimmed());
    }
    if (!groupPlaceholders.isEmpty()) {
        sql += QStringLiteral(R"(
            AND EXISTS (
                SELECT 1
                FROM word_group_memberships membership
                WHERE membership.word_id = w.id
                  AND membership.group_sync_id IN (%1)
            )
        )").arg(groupPlaceholders.join(QStringLiteral(", ")));
    }

    sql += QStringLiteral(" ORDER BY RANDOM();");
    return fetchWords(sql, args);
}

QList<DLWord> DLQuizRepository::fetchNouns(const QString& groupSyncId)
{
    const QString trimmedGroupId = groupSyncId.trimmed();
    return fetchArticleQuizWords(trimmedGroupId.isEmpty()
                                     ? QStringList()
                                     : QStringList { trimmedGroupId });
}

QList<DLWord> DLQuizRepository::fetchArticleQuizWords(const QStringList& groupSyncIds)
{
    QString sql = QStringLiteral(R"(
        SELECT %1
        FROM %2
        WHERE w.deleted_at IS NULL
          AND LOWER(TRIM(COALESCE(w.part_of_speech, ''))) IN ('nomen', 'substantiv', 'noun')
          AND LOWER(TRIM(COALESCE(w.article, ''))) IN ('der', 'die', 'das', 'plural', 'plural_only')
    )").arg(DLWordRepository::wordSelectColumns(), DLWordRepository::wordFromClause());
    QVariantMap args;

    QStringList groupPlaceholders;
    for (int i = 0; i < groupSyncIds.size(); ++i) {
        const QString placeholder = QStringLiteral(":group_sync_id_%1").arg(i);
        groupPlaceholders.append(placeholder);
        args.insert(placeholder, groupSyncIds.at(i).trimmed());
    }
    if (!groupPlaceholders.isEmpty()) {
        sql += QStringLiteral(R"(
            AND EXISTS (
                SELECT 1
                FROM word_group_memberships membership
                WHERE membership.word_id = w.id
                  AND membership.group_sync_id IN (%1)
            )
        )").arg(groupPlaceholders.join(QStringLiteral(", ")));
    }

    sql += QStringLiteral(" ORDER BY w.created_at DESC;");
    return fetchWords(sql, args);
}

int DLQuizRepository::getNounCount(const QString& groupSyncId)
{
    return fetchNouns(groupSyncId).size();
}

int DLQuizRepository::getTranslationQuizWordCount(const QString& groupSyncId, const QString& partOfSpeech)
{
    QString sql = QStringLiteral(R"(
        SELECT COUNT(*)
        FROM words
        WHERE deleted_at IS NULL
          AND TRIM(COALESCE(native_translation, '')) != ''
    )");
    QVariantMap args;

    const QString trimmedPartOfSpeech = partOfSpeech.trimmed();
    if (!trimmedPartOfSpeech.isEmpty() && trimmedPartOfSpeech != QStringLiteral("All")) {
        sql += QStringLiteral(" AND part_of_speech = :part_of_speech");
        args.insert(QStringLiteral(":part_of_speech"), trimmedPartOfSpeech);
    }

    if (!groupSyncId.trimmed().isEmpty()) {
        sql += QStringLiteral(" AND group_sync_id = :group_sync_id");
        args.insert(QStringLiteral(":group_sync_id"), groupSyncId.trimmed());
    }

    return m_database.selectInt(sql + QStringLiteral(";"), args);
}

QList<DLWord> DLQuizRepository::fetchWords(const QString& sql, const QVariantMap& args)
{
    const QVariantList rows = m_database.selectRows(sql, args);
    QList<DLWord> words;
    for (const QVariant& row : rows) {
        words.append(DLModelMappers::wordFromMap(row.toMap()));
    }
    return words;
}
