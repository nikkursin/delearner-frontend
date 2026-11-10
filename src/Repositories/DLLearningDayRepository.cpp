#include "DLLearningDayRepository.h"

#include <QDate>
#include <QSqlDatabase>
#include <QSqlError>
#include <QSqlQuery>
#include <QTimeZone>
#include <QUuid>

#include "Logging/DLLogging.h"
#include "Managers/DLDatabaseManager.h"
#include "Sync/DLSyncEventSerializer.h"

DLLearningDayRepository::DLLearningDayRepository(DLDatabaseManager& database, Clock clock)
    : m_database(database)
    , m_clock(clock ? std::move(clock) : [] { return QDateTime::currentDateTime(); })
{
}

bool DLLearningDayRepository::recordQuizCompletion()
{
    const QDateTime completedAt = now();
    const QString ownerUserId = m_database.syncUserId();
    if (!completedAt.isValid() || QUuid(ownerUserId).isNull()) {
        m_database.setLastError(QStringLiteral("Learning-day completion requires a valid clock and authenticated account."));
        return false;
    }

    const QString activityDate = completedAt.date().toString(Qt::ISODate);
    const QString completedAtUtc = completedAt.toUTC().toString(Qt::ISODate);
    const int timezoneOffsetMinutes = completedAt.offsetFromUtc() / 60;
    const qint64 completedAtSeconds = completedAt.toUTC().toSecsSinceEpoch();
    const QString learningDayId = QUuid::createUuid().toString(QUuid::WithoutBraces);

    const bool success = m_database.transaction([&](QSqlDatabase& db, QString* error) {
        QSqlQuery existing(db);
        existing.prepare(QStringLiteral(R"(
            SELECT sync_id
            FROM learning_days
            WHERE owner_user_id = :owner_user_id AND activity_date = :activity_date;
        )"));
        existing.bindValue(QStringLiteral(":owner_user_id"), ownerUserId);
        existing.bindValue(QStringLiteral(":activity_date"), activityDate);
        if (!existing.exec()) {
            *error = existing.lastError().text();
            return false;
        }
        if (existing.next()) {
            qCInfo(dlQuiz).noquote() << "learning_day_create_deduplicated"
                                     << "effective_mutation_count=0";
            return true;
        }

        QSqlQuery insert(db);
        insert.prepare(QStringLiteral(R"(
            INSERT INTO learning_days
                (sync_id, owner_user_id, activity_date, completed_at,
                 timezone_offset_minutes, created_at, updated_at)
            VALUES
                (:sync_id, :owner_user_id, :activity_date, :completed_at,
                 :timezone_offset_minutes, :created_at, :updated_at);
        )"));
        insert.bindValue(QStringLiteral(":sync_id"), learningDayId);
        insert.bindValue(QStringLiteral(":owner_user_id"), ownerUserId);
        insert.bindValue(QStringLiteral(":activity_date"), activityDate);
        insert.bindValue(QStringLiteral(":completed_at"), completedAtSeconds);
        insert.bindValue(QStringLiteral(":timezone_offset_minutes"), timezoneOffsetMinutes);
        insert.bindValue(QStringLiteral(":created_at"), completedAtSeconds);
        insert.bindValue(QStringLiteral(":updated_at"), completedAtSeconds);
        if (!insert.exec()) {
            *error = insert.lastError().text();
            return false;
        }

        DLSyncEventEnvelope event;
        event.entityType = QStringLiteral("learning_day");
        event.entityId = learningDayId;
        event.operation = QStringLiteral("create");
        event.updatedAt = completedAtUtc;
        event.payload = {
            { QStringLiteral("id"), learningDayId },
            { QStringLiteral("ownerUserId"), ownerUserId },
            { QStringLiteral("activity_date"), activityDate },
            { QStringLiteral("completed_at"), completedAtUtc },
            { QStringLiteral("timezone_offset_minutes"), timezoneOffsetMinutes },
            { QStringLiteral("created_at"), completedAtUtc },
            { QStringLiteral("updated_at"), completedAtUtc }
        };
        if (!m_database.recordSyncOutboxEvent(db, error, event)) {
            return false;
        }

        qCInfo(dlQuiz).noquote() << "learning_day_create_terminal_success"
                                 << "effective_mutation_count=1"
                                 << "outbox_event_count=1";
        return true;
    });
    return success;
}

int DLLearningDayRepository::currentStreak() const
{
    const QList<QDate> dates = completedDates();
    if (dates.isEmpty()) {
        qCInfo(dlQuiz) << "learning_day_streak_derived" << "streak=0" << "completed_day_count=0";
        return 0;
    }

    const QDate today = now().date();
    if (!today.isValid() || dates.first() < today.addDays(-1)) {
        qCInfo(dlQuiz) << "learning_day_streak_derived" << "streak=0"
                       << "completed_day_count=" + QString::number(dates.size());
        return 0;
    }

    int streak = 1;
    QDate expected = dates.first().addDays(-1);
    for (int index = 1; index < dates.size(); ++index) {
        if (dates.at(index) != expected) {
            break;
        }
        ++streak;
        expected = expected.addDays(-1);
    }

    qCInfo(dlQuiz) << "learning_day_streak_derived"
                   << "streak=" + QString::number(streak)
                   << "completed_day_count=" + QString::number(dates.size());
    return streak;
}

QVariantList DLLearningDayRepository::recentCompletedDates(int limit) const
{
    QVariantList result;
    if (limit <= 0) {
        return result;
    }
    const QList<QDate> dates = completedDates();
    for (int index = 0; index < dates.size() && index < limit; ++index) {
        result.append(dates.at(index).toString(Qt::ISODate));
    }
    return result;
}

QVariantMap DLLearningDayRepository::streakState(int recentDateLimit) const
{
    const QDate today = now().date();
    const QVariantList recentDates = recentCompletedDates(recentDateLimit);
    return {
        { QStringLiteral("currentStreak"), currentStreak() },
        { QStringLiteral("completedDates"), recentDates },
        { QStringLiteral("completedToday"), recentDates.contains(today.toString(Qt::ISODate)) },
        { QStringLiteral("today"), today.toString(Qt::ISODate) }
    };
}

QDateTime DLLearningDayRepository::now() const
{
    return m_clock();
}

QList<QDate> DLLearningDayRepository::completedDates() const
{
    QList<QDate> result;
    const QString ownerUserId = m_database.syncUserId();
    if (QUuid(ownerUserId).isNull()) {
        return result;
    }

    const QVariantList rows = m_database.selectRows(QStringLiteral(R"(
        SELECT activity_date
        FROM learning_days
        WHERE owner_user_id = :owner_user_id
        ORDER BY activity_date DESC;
    )"), {{ QStringLiteral(":owner_user_id"), ownerUserId }});
    for (const QVariant& value : rows) {
        const QDate date = QDate::fromString(value.toMap().value(QStringLiteral("activity_date")).toString(), Qt::ISODate);
        if (date.isValid()) {
            result.append(date);
        }
    }
    return result;
}
