#ifndef DLLEARNINGDAYREPOSITORY_H
#define DLLEARNINGDAYREPOSITORY_H

#include <functional>

#include <QDateTime>
#include <QVariantList>
#include <QVariantMap>

class DLDatabaseManager;

class DLLearningDayRepository
{
public:
    using Clock = std::function<QDateTime()>;

    explicit DLLearningDayRepository(DLDatabaseManager& database, Clock clock = {});

    bool recordQuizCompletion();
    int currentStreak() const;
    QVariantList recentCompletedDates(int limit = 14) const;
    QVariantMap streakState(int recentDateLimit = 14) const;

private:
    QDateTime now() const;
    QList<QDate> completedDates() const;

    DLDatabaseManager& m_database;
    Clock m_clock;
};

#endif // DLLEARNINGDAYREPOSITORY_H
