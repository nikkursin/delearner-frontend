#include "DLQuizService.h"

#include <algorithm>

#include <QRandomGenerator>
#include <QSet>

#include "DLDatabaseManager.h"
#include "DLLogging.h"
#include "DLQuizRepository.h"
#include "DLReviewStatsRepository.h"
#include "DLWordRepository.h"
#include "../Models/DLModelMappers.h"

DLQuizService::DLQuizService(DLDatabaseManager& database)
    : m_database(database)
    , m_session(database)
{
}

QVariantList DLQuizService::availableQuizModes()
{
    QVariantList modes;

    const int translationCount = availableQuestionCount(TranslationQuiz, QString());
    QVariantMap translationMode;
    translationMode.insert(QStringLiteral("type"), quizTypeToString(TranslationQuiz));
    translationMode.insert(QStringLiteral("title"), quizTypeTitle(TranslationQuiz));
    translationMode.insert(QStringLiteral("description"), QStringLiteral("Pick the native translation for each German word."));
    translationMode.insert(QStringLiteral("availableCount"), translationCount);
    translationMode.insert(QStringLiteral("minimumCount"), 2);
    translationMode.insert(QStringLiteral("available"), translationCount >= 2);
    translationMode.insert(QStringLiteral("unavailableReason"), translationCount >= 2 ? QString() : QStringLiteral("Add at least 2 words with translations to start."));
    modes.append(translationMode);

    const int articleCount = availableQuestionCount(ArticleQuiz, QString());
    QVariantMap articleMode;
    articleMode.insert(QStringLiteral("type"), quizTypeToString(ArticleQuiz));
    articleMode.insert(QStringLiteral("title"), quizTypeTitle(ArticleQuiz));
    articleMode.insert(QStringLiteral("description"), QStringLiteral("Choose der, die, das, or Plural for saved German nouns."));
    articleMode.insert(QStringLiteral("availableCount"), articleCount);
    articleMode.insert(QStringLiteral("minimumCount"), 1);
    articleMode.insert(QStringLiteral("available"), articleCount >= 1);
    articleMode.insert(QStringLiteral("unavailableReason"), articleCount >= 1 ? QString() : QStringLiteral("Add at least 1 noun with an article to start."));
    modes.append(articleMode);

    m_lastError.clear();
    return modes;
}

QVariantMap DLQuizService::quizHomeData()
{
    QList<DLWord> words = DLWordRepository(m_database).fetchAllWords(QStringLiteral("newest"));
    std::stable_sort(words.begin(), words.end(), [](const DLWord& left, const DLWord& right) {
        const qint64 leftDue = left.reviewStats.dueAt.toLongLong();
        const qint64 rightDue = right.reviewStats.dueAt.toLongLong();
        if ((leftDue > 0) != (rightDue > 0)) {
            return leftDue > 0;
        }
        if (leftDue > 0 && leftDue != rightDue) {
            return leftDue < rightDue;
        }

        const qint64 leftReviewed = left.reviewStats.lastReviewedAt.toLongLong();
        const qint64 rightReviewed = right.reviewStats.lastReviewedAt.toLongLong();
        if ((leftReviewed > 0) != (rightReviewed > 0)) {
            return leftReviewed == 0;
        }
        return leftReviewed < rightReviewed;
    });

    int hardCount = 0;
    int learningCount = 0;
    int masteredCount = 0;
    QVariantList wordRows;
    QSet<QString> seenWordIds;

    for (const DLWord& word : words) {
        if (word.syncId.isEmpty() || seenWordIds.contains(word.syncId)) {
            continue;
        }
        seenWordIds.insert(word.syncId);

        const int attempts = word.reviewStats.correctAnswers + word.reviewStats.wrongAnswers;
        const double successRate = attempts > 0
            ? static_cast<double>(word.reviewStats.correctAnswers) / attempts
            : 0.0;
        QString learningState = QStringLiteral("learning");
        if (attempts > 5 && successRate >= 0.9) {
            learningState = QStringLiteral("mastered");
            ++masteredCount;
        } else if (attempts > 0 && successRate < 0.4) {
            learningState = QStringLiteral("hard");
            ++hardCount;
        } else {
            ++learningCount;
        }

        QVariantMap row = DLModelMappers::wordToMap(word);
        row.insert(QStringLiteral("attempt_count"), attempts);
        row.insert(QStringLiteral("success_percent"), attempts > 0
            ? qRound(successRate * 100.0)
            : QVariant());
        row.insert(QStringLiteral("learning_state"), learningState);
        wordRows.append(row);
    }

    QVariantMap counts;
    counts.insert(QStringLiteral("hard"), hardCount);
    counts.insert(QStringLiteral("learning"), learningCount);
    counts.insert(QStringLiteral("mastered"), masteredCount);

    QVariantMap result;
    result.insert(QStringLiteral("counts"), counts);
    result.insert(QStringLiteral("words"), wordRows);
    result.insert(QStringLiteral("modes"), availableQuizModes());
    m_lastError.clear();
    return result;
}

int DLQuizService::availableQuizQuestionCount(const QString& type, const QString& groupSyncId, const QString& partOfSpeech)
{
    const QuizType quizType = quizTypeFromString(type);
    const int count = availableQuestionCount(quizType, groupSyncId, partOfSpeech);
    m_lastError = quizType == UnknownQuiz ? QStringLiteral("Choose a quiz type.") : QString();
    return count;
}

int DLQuizService::availableTranslationQuizQuestionCount(const QStringList& groupSyncIds,
                                                         const QStringList& partsOfSpeech,
                                                         const QStringList& learningStates)
{
    const int count = eligibleTranslationWords(groupSyncIds, partsOfSpeech, learningStates).size();
    m_lastError.clear();
    return count;
}

int DLQuizService::availableArticleQuizQuestionCount(const QStringList& groupSyncIds,
                                                     const QStringList& learningStates)
{
    const int count = eligibleArticleWords(groupSyncIds, learningStates).size();
    m_lastError.clear();
    return count;
}

bool DLQuizService::canStartQuiz(const QString& type, const QString& groupSyncId, int questionCount, const QString& partOfSpeech)
{
    const QuizType quizType = quizTypeFromString(type);
    if (quizType == UnknownQuiz) {
        m_lastError = QStringLiteral("Choose a quiz type.");
        qCWarning(dlService) << "Rejected quiz start: unknown quiz type";
        return false;
    }

    if (questionCount <= 0) {
        m_lastError = QStringLiteral("Choose at least 1 question.");
        qCWarning(dlService) << "Rejected quiz start: invalid question count";
        return false;
    }

    const int availableCount = availableQuestionCount(quizType, groupSyncId, partOfSpeech);
    const int minimumCount = quizType == TranslationQuiz ? 2 : 1;
    if (availableCount < minimumCount) {
        m_lastError = quizType == TranslationQuiz
            ? QStringLiteral("Not enough words with translations for this quiz.")
            : QStringLiteral("Not enough nouns with articles for this quiz.");
        qCWarning(dlService) << "Rejected quiz start: insufficient available questions";
        return false;
    }

    if (questionCount > availableCount) {
        m_lastError = QStringLiteral("This scope only has %1 available %2.")
            .arg(availableCount)
            .arg(availableCount == 1 ? QStringLiteral("question") : QStringLiteral("questions"));
        qCWarning(dlService) << "Rejected quiz start: requested more questions than available";
        return false;
    }

    m_lastError.clear();
    return true;
}

bool DLQuizService::canStartTranslationQuiz(const QStringList& groupSyncIds,
                                            const QStringList& partsOfSpeech,
                                            const QStringList& learningStates,
                                            int questionCount,
                                            const QString& direction)
{
    if (direction != QStringLiteral("german_to_native")
        && direction != QStringLiteral("native_to_german")) {
        m_lastError = QStringLiteral("Choose a translation direction.");
        return false;
    }
    if (partsOfSpeech.isEmpty()) {
        m_lastError = QStringLiteral("Select at least one part of speech.");
        return false;
    }
    if (learningStates.isEmpty()) {
        m_lastError = QStringLiteral("Select at least one learning state.");
        return false;
    }
    if (questionCount <= 0) {
        m_lastError = QStringLiteral("Choose at least 1 question.");
        return false;
    }

    const int availableCount = eligibleTranslationWords(groupSyncIds, partsOfSpeech, learningStates).size();
    if (availableCount == 0) {
        m_lastError = QStringLiteral("No words match the selected filters.");
        return false;
    }
    if (questionCount > availableCount) {
        m_lastError = QStringLiteral("This setup only has %1 available %2.")
            .arg(availableCount)
            .arg(availableCount == 1 ? QStringLiteral("word") : QStringLiteral("words"));
        return false;
    }

    m_lastError.clear();
    return true;
}

bool DLQuizService::canStartArticleQuiz(const QStringList& groupSyncIds,
                                        const QStringList& learningStates,
                                        int questionCount)
{
    if (learningStates.isEmpty()) {
        m_lastError = QStringLiteral("Select at least one learning state.");
        return false;
    }
    if (questionCount <= 0) {
        m_lastError = QStringLiteral("Choose at least 1 question.");
        return false;
    }

    const int availableCount = eligibleArticleWords(groupSyncIds, learningStates).size();
    if (availableCount == 0) {
        m_lastError = QStringLiteral("No nouns match the selected filters.");
        return false;
    }
    if (questionCount > availableCount) {
        m_lastError = QStringLiteral("This setup only has %1 available %2.")
            .arg(availableCount)
            .arg(availableCount == 1 ? QStringLiteral("noun") : QStringLiteral("nouns"));
        return false;
    }

    m_lastError.clear();
    return true;
}

bool DLQuizService::startQuiz(const QString& type, const QString& groupSyncId, int questionCount, const QString& partOfSpeech)
{
    const QuizType quizType = quizTypeFromString(type);
    if (!canStartQuiz(type, groupSyncId, questionCount, partOfSpeech)) {
        return false;
    }

    DLQuizRepository quizRepository(m_database);
    const int availableCount = availableQuestionCount(quizType, groupSyncId, partOfSpeech);
    const QList<DLWord> pool = quizType == ArticleQuiz
        ? quizRepository.fetchNouns(groupSyncId)
        : quizRepository.fetchTranslationQuizWords(availableCount, groupSyncId, partOfSpeech);

    QList<DLWord> questionWords = pool;
    if (quizType == ArticleQuiz) {
        std::shuffle(questionWords.begin(), questionWords.end(), *QRandomGenerator::global());
    }

    const QList<DLQuizQuestion> questions = buildQuestions(
        quizType,
        questionWords,
        pool,
        std::min(questionCount, static_cast<int>(questionWords.size())));

    if (questions.isEmpty()) {
        m_lastError = QStringLiteral("Unable to build quiz questions.");
        qCWarning(dlQuiz) << "Failed to build quiz questions";
        return false;
    }

    m_selectedQuizType = quizType;
    m_session.start(quizTypeToString(quizType), quizTypeTitle(quizType), groupSyncId, questions);
    qCInfo(dlQuiz) << "Started quiz with question count" << questions.size();
    m_lastError.clear();
    return true;
}

bool DLQuizService::startTranslationQuiz(const QStringList& groupSyncIds,
                                         const QStringList& partsOfSpeech,
                                         const QStringList& learningStates,
                                         int questionCount,
                                         const QString& direction)
{
    if (!canStartTranslationQuiz(groupSyncIds, partsOfSpeech, learningStates, questionCount, direction)) {
        return false;
    }

    const QList<DLWord> pool = eligibleTranslationWords(groupSyncIds, partsOfSpeech, learningStates);
    QList<DLWord> questionWords = pool;
    std::shuffle(questionWords.begin(), questionWords.end(), *QRandomGenerator::global());
    const QList<DLQuizQuestion> questions = buildQuestions(
        TranslationQuiz,
        questionWords,
        pool,
        std::min(questionCount, static_cast<int>(questionWords.size())),
        direction);
    if (questions.isEmpty()) {
        m_lastError = QStringLiteral("Unable to build quiz questions.");
        return false;
    }

    m_selectedQuizType = TranslationQuiz;
    m_session.start(quizTypeToString(TranslationQuiz), quizTypeTitle(TranslationQuiz), QString(), questions);
    m_lastError.clear();
    return true;
}

bool DLQuizService::startArticleQuiz(const QStringList& groupSyncIds,
                                     const QStringList& learningStates,
                                     int questionCount)
{
    if (!canStartArticleQuiz(groupSyncIds, learningStates, questionCount)) {
        return false;
    }

    const QList<DLWord> pool = eligibleArticleWords(groupSyncIds, learningStates);
    QList<DLWord> questionWords = pool;
    std::shuffle(questionWords.begin(), questionWords.end(), *QRandomGenerator::global());
    const QList<DLQuizQuestion> questions = buildQuestions(
        ArticleQuiz,
        questionWords,
        pool,
        std::min(questionCount, static_cast<int>(questionWords.size())));
    if (questions.isEmpty()) {
        m_lastError = QStringLiteral("Unable to build quiz questions.");
        return false;
    }

    m_selectedQuizType = ArticleQuiz;
    m_session.start(quizTypeToString(ArticleQuiz), quizTypeTitle(ArticleQuiz), QString(), questions);
    m_lastError.clear();
    return true;
}

bool DLQuizService::startDefaultQuiz(const QString& type)
{
    const QuizType quizType = quizTypeFromString(type);
    const int availableCount = availableQuestionCount(quizType, QString());
    return startQuiz(type, QString(), std::min(10, availableCount), QString());
}

bool DLQuizService::retryQuiz()
{
    const bool success = m_session.restart();
    m_lastError = success ? QString() : m_session.lastError();
    return success;
}

bool DLQuizService::clearReviewStats(const QString& wordSyncId)
{
    const bool success = DLReviewStatsRepository(m_database).resetStats(wordSyncId.trimmed());
    m_lastError = success ? QString() : m_database.lastError();
    return success;
}

void DLQuizService::resetQuiz()
{
    m_session.reset();
    qCDebug(dlQuiz) << "Reset quiz";
    m_lastError.clear();
}

bool DLQuizService::selectQuizType(const QString& type)
{
    const QuizType quizType = quizTypeFromString(type);
    if (quizType == UnknownQuiz) {
        return false;
    }

    m_selectedQuizType = quizType;
    m_lastError.clear();
    return true;
}

QString DLQuizService::selectedQuizType() const
{
    return quizTypeToString(m_selectedQuizType);
}

QString DLQuizService::activeQuizType() const
{
    return m_session.activeQuizType();
}

DLQuizSession& DLQuizService::session()
{
    return m_session;
}

const DLQuizSession& DLQuizService::session() const
{
    return m_session;
}

QString DLQuizService::lastError() const
{
    return m_lastError.isEmpty() ? m_session.lastError() : m_lastError;
}

DLQuizService::QuizType DLQuizService::quizTypeFromString(const QString& type) const
{
    const QString normalized = type.trimmed().toLower();
    if (normalized == QStringLiteral("translation") || normalized == QStringLiteral("translation_quiz")) {
        return TranslationQuiz;
    }
    if (normalized == QStringLiteral("article") || normalized == QStringLiteral("article_quiz")) {
        return ArticleQuiz;
    }
    return UnknownQuiz;
}

QString DLQuizService::quizTypeToString(QuizType type) const
{
    switch (type) {
    case TranslationQuiz:
        return QStringLiteral("translation");
    case ArticleQuiz:
        return QStringLiteral("article");
    default:
        return QString();
    }
}

QString DLQuizService::quizTypeTitle(QuizType type) const
{
    switch (type) {
    case TranslationQuiz:
        return QStringLiteral("Translation Quiz");
    case ArticleQuiz:
        return QStringLiteral("Article Quiz");
    default:
        return QStringLiteral("Quiz");
    }
}

int DLQuizService::availableQuestionCount(QuizType type, const QString& groupSyncId, const QString& partOfSpeech) const
{
    DLQuizRepository quizRepository(m_database);
    if (type == TranslationQuiz) {
        return quizRepository.getTranslationQuizWordCount(groupSyncId, partOfSpeech);
    }
    if (type == ArticleQuiz) {
        return quizRepository.getNounCount(groupSyncId);
    }
    return 0;
}

QList<DLWord> DLQuizService::eligibleTranslationWords(const QStringList& groupSyncIds,
                                                      const QStringList& partsOfSpeech,
                                                      const QStringList& learningStates) const
{
    if (partsOfSpeech.isEmpty() || learningStates.isEmpty()) {
        return {};
    }

    QSet<QString> wantedStates;
    for (const QString& state : learningStates) {
        wantedStates.insert(state.trimmed().toLower());
    }

    const QList<DLWord> candidates = DLQuizRepository(m_database).fetchTranslationQuizWords(
        groupSyncIds,
        partsOfSpeech);
    QList<DLWord> eligible;
    QSet<QString> seenWordIds;
    for (const DLWord& word : candidates) {
        if (word.syncId.isEmpty()
            || seenWordIds.contains(word.syncId)
            || !wantedStates.contains(learningStateForWord(word))) {
            continue;
        }
        seenWordIds.insert(word.syncId);
        eligible.append(word);
    }
    return eligible;
}

QList<DLWord> DLQuizService::eligibleArticleWords(const QStringList& groupSyncIds,
                                                  const QStringList& learningStates) const
{
    if (learningStates.isEmpty()) {
        return {};
    }

    QSet<QString> wantedStates;
    for (const QString& state : learningStates) {
        wantedStates.insert(state.trimmed().toLower());
    }

    const QList<DLWord> candidates = DLQuizRepository(m_database).fetchArticleQuizWords(groupSyncIds);
    QList<DLWord> eligible;
    QSet<QString> seenWordIds;
    for (const DLWord& word : candidates) {
        if (word.syncId.isEmpty()
            || seenWordIds.contains(word.syncId)
            || !wantedStates.contains(learningStateForWord(word))) {
            continue;
        }
        seenWordIds.insert(word.syncId);
        eligible.append(word);
    }
    return eligible;
}

QString DLQuizService::learningStateForWord(const DLWord& word) const
{
    const int attempts = word.reviewStats.correctAnswers + word.reviewStats.wrongAnswers;
    const double successRate = attempts > 0
        ? static_cast<double>(word.reviewStats.correctAnswers) / attempts
        : 0.0;
    if (attempts > 5 && successRate >= 0.9) {
        return QStringLiteral("mastered");
    }
    if (attempts > 0 && successRate < 0.4) {
        return QStringLiteral("hard");
    }
    return QStringLiteral("learning");
}

QList<DLQuizQuestion> DLQuizService::buildQuestions(QuizType type,
                                                    const QList<DLWord>& questionWords,
                                                    const QList<DLWord>& pool,
                                                    int limit,
                                                    const QString& translationDirection) const
{
    QList<DLQuizQuestion> questions;
    for (int i = 0; i < limit; ++i) {
        const DLQuizQuestion question = buildQuestion(type, questionWords.at(i), pool, translationDirection);
        if (!question.wordId.isEmpty()) {
            questions.append(question);
        }
    }
    return questions;
}

DLQuizQuestion DLQuizService::buildQuestion(QuizType type,
                                            const DLWord& word,
                                            const QList<DLWord>& pool,
                                            const QString& translationDirection) const
{
    const QString germanWord = word.germanWord.trimmed();
    if (word.syncId.trimmed().isEmpty() || germanWord.isEmpty()) {
        return {};
    }

    DLQuizQuestion question;
    question.wordId = word.syncId;
    question.quizType = quizTypeToString(type);
    question.prompt = germanWord;
    question.germanWord = germanWord;
    question.nativeTranslation = word.nativeTranslation;
    question.exampleDe = word.examplePhraseDe;
    question.exampleNative = word.examplePhraseNative;

    if (type == ArticleQuiz) {
        const QString storedArticle = word.article.trimmed().toLower();
        QString article = storedArticle;
        if (storedArticle == QStringLiteral("plural") || storedArticle == QStringLiteral("plural_only")) {
            article = QStringLiteral("Plural");
        } else if (storedArticle != QStringLiteral("der")
                   && storedArticle != QStringLiteral("die")
                   && storedArticle != QStringLiteral("das")) {
            return {};
        }

        question.instruction = QStringLiteral("Choose the correct article.");
        question.answer = article;
        question.options = {
            QStringLiteral("der"),
            QStringLiteral("die"),
            QStringLiteral("das"),
            QStringLiteral("Plural")
        };
        return question;
    }

    if (type == TranslationQuiz) {
        const QString translation = word.nativeTranslation.trimmed();
        if (translation.isEmpty()) {
            return {};
        }

        const bool nativeToGerman = translationDirection == QStringLiteral("native_to_german");
        question.prompt = nativeToGerman ? translation : germanWord;
        question.instruction = nativeToGerman
            ? QStringLiteral("Choose the German translation.")
            : QStringLiteral("Choose the native translation.");
        question.answer = nativeToGerman ? germanWord : translation;
        question.options = answerOptionsForTranslation(word, pool, translationDirection);
        return question;
    }

    return {};
}

QStringList DLQuizService::answerOptionsForTranslation(const DLWord& word,
                                                       QList<DLWord> pool,
                                                       const QString& translationDirection) const
{
    QStringList options;
    QSet<QString> seen;

    const bool nativeToGerman = translationDirection == QStringLiteral("native_to_german");
    const QString correctAnswer = nativeToGerman
        ? word.germanWord.trimmed()
        : word.nativeTranslation.trimmed();
    if (!correctAnswer.isEmpty()) {
        options.append(correctAnswer);
        seen.insert(correctAnswer.toLower());
    }

    std::shuffle(pool.begin(), pool.end(), *QRandomGenerator::global());
    for (const DLWord& poolWord : pool) {
        if (options.size() >= 4) {
            break;
        }

        const QString option = nativeToGerman
            ? poolWord.germanWord.trimmed()
            : poolWord.nativeTranslation.trimmed();
        const QString key = option.toLower();
        if (!option.isEmpty() && !seen.contains(key)) {
            options.append(option);
            seen.insert(key);
        }
    }

    std::shuffle(options.begin(), options.end(), *QRandomGenerator::global());
    return options;
}
