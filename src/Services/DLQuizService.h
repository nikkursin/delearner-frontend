#ifndef DLQUIZSERVICE_H
#define DLQUIZSERVICE_H

#include <QList>
#include <QString>
#include <QStringList>
#include <QVariantList>
#include <QVariantMap>

#include "DLQuizSession.h"
#include "../Models/DLWord.h"

class DLDatabaseManager;

class DLQuizService
{
public:
    explicit DLQuizService(DLDatabaseManager& database);

    QVariantList availableQuizModes();
    QVariantMap quizHomeData();
    int availableQuizQuestionCount(const QString& type, const QString& groupSyncId = QString(), const QString& partOfSpeech = QString());
    int availableTranslationQuizQuestionCount(const QStringList& groupSyncIds,
                                              const QStringList& partsOfSpeech,
                                              const QStringList& learningStates);
    int availableArticleQuizQuestionCount(const QStringList& groupSyncIds,
                                          const QStringList& learningStates);
    bool canStartQuiz(const QString& type, const QString& groupSyncId = QString(), int questionCount = 10, const QString& partOfSpeech = QString());
    bool canStartTranslationQuiz(const QStringList& groupSyncIds,
                                 const QStringList& partsOfSpeech,
                                 const QStringList& learningStates,
                                 int questionCount,
                                 const QString& direction);
    bool canStartArticleQuiz(const QStringList& groupSyncIds,
                             const QStringList& learningStates,
                             int questionCount);
    bool startQuiz(const QString& type, const QString& groupSyncId = QString(), int questionCount = 10, const QString& partOfSpeech = QString());
    bool startTranslationQuiz(const QStringList& groupSyncIds,
                              const QStringList& partsOfSpeech,
                              const QStringList& learningStates,
                              int questionCount,
                              const QString& direction);
    bool startArticleQuiz(const QStringList& groupSyncIds,
                          const QStringList& learningStates,
                          int questionCount);
    bool startDefaultQuiz(const QString& type);
    bool retryQuiz();
    bool clearReviewStats(const QString& wordSyncId);
    void resetQuiz();

    bool selectQuizType(const QString& type);
    QString selectedQuizType() const;
    QString activeQuizType() const;
    DLQuizSession& session();
    const DLQuizSession& session() const;
    QString lastError() const;

private:
    enum QuizType
    {
        UnknownQuiz,
        TranslationQuiz,
        ArticleQuiz
    };

    QuizType quizTypeFromString(const QString& type) const;
    QString quizTypeToString(QuizType type) const;
    QString quizTypeTitle(QuizType type) const;
    int availableQuestionCount(QuizType type, const QString& groupSyncId, const QString& partOfSpeech = QString()) const;
    QList<DLWord> eligibleTranslationWords(const QStringList& groupSyncIds,
                                           const QStringList& partsOfSpeech,
                                           const QStringList& learningStates) const;
    QList<DLWord> eligibleArticleWords(const QStringList& groupSyncIds,
                                      const QStringList& learningStates) const;
    QString learningStateForWord(const DLWord& word) const;
    QList<DLQuizQuestion> buildQuestions(QuizType type,
                                         const QList<DLWord>& questionWords,
                                         const QList<DLWord>& pool,
                                         int limit,
                                         const QString& translationDirection = QStringLiteral("german_to_native")) const;
    DLQuizQuestion buildQuestion(QuizType type,
                                 const DLWord& word,
                                 const QList<DLWord>& pool,
                                 const QString& translationDirection) const;
    QStringList answerOptionsForTranslation(const DLWord& word,
                                            QList<DLWord> pool,
                                            const QString& translationDirection) const;

    DLDatabaseManager& m_database;
    DLQuizSession m_session;
    QuizType m_selectedQuizType = UnknownQuiz;
    QString m_lastError;
};

#endif // DLQUIZSERVICE_H
