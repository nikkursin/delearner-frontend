#ifndef DLAPPSTATEMANAGER_H
#define DLAPPSTATEMANAGER_H

#include <QObject>
#include <QUrl>
#include <QString>
#include <QStringList>
#include <QVariantList>
#include <QVariantMap>
#include <memory>

class DLGroupService;
class DLQuizService;
class DLWordService;
class DLClientAuthService;
class DLSyncCoordinator;

class DLAppStateManager : public QObject
{
    Q_OBJECT

    Q_PROPERTY(DLScreen currentScreen READ currentScreen NOTIFY currentScreenChanged)
    Q_PROPERTY(QString lastError READ lastError NOTIFY lastErrorChanged)
    Q_PROPERTY(QString selectedGroupId READ selectedGroupId NOTIFY selectedGroupIdChanged)
    Q_PROPERTY(QString selectedWordId READ selectedWordId NOTIFY selectedWordIdChanged)
    Q_PROPERTY(QString authState READ authState NOTIFY authStateChanged)
    Q_PROPERTY(bool authBusy READ authBusy NOTIFY authBusyChanged)
    Q_PROPERTY(QString syncStatus READ syncStatus NOTIFY syncStatusChanged)
    Q_PROPERTY(QString syncError READ syncError NOTIFY syncStatusChanged)
    Q_PROPERTY(bool syncBusy READ syncBusy NOTIFY syncStatusChanged)
    Q_PROPERTY(QString accountEmail READ accountEmail NOTIFY authStateChanged)
    Q_PROPERTY(QString accountDisplayName READ accountDisplayName NOTIFY authStateChanged)
    Q_PROPERTY(QString authErrorCode READ authErrorCode NOTIFY lastErrorChanged)
public:
    enum DLScreen
    {
        StartupLoadingPage,
        AuthPage,
        WordsPage,
        WordDetails,
        AddEditWordPage,
        GroupsPage,
        GroupEditPage,
        QuizHomePage,
        QuizSetupPage,
        TranslationQuizSessionPage,
        ArticleQuizSessionPage,
        QuizResults,
        SettingsPage,
        OnboardingPage,
        GroupDetailsPage,
        HomePage
    };

    Q_ENUM(DLScreen)

    explicit DLAppStateManager(QObject *parent = nullptr);
    ~DLAppStateManager();

    void init(const QString& databasePath);
    void init(const QString& databasePath, const QUrl& apiOrigin);

    DLScreen currentScreen() const;
    QString lastError() const;
    QString selectedWordId() const;
    QString selectedGroupId() const;
    QString authState() const;
    bool authBusy() const;
    QString syncStatus() const;
    QString syncError() const;
    bool syncBusy() const;
    QString accountEmail() const;
    QString accountDisplayName() const;
    QString authErrorCode() const;

    Q_INVOKABLE bool finishOnboarding();
    Q_INVOKABLE void goStartupLoadingPage();
    Q_INVOKABLE void goHomePage();
    Q_INVOKABLE void goWordsPage();
    Q_INVOKABLE void goWordDetails();
    Q_INVOKABLE void goAddEditWordPage();
    Q_INVOKABLE void goAddWordForGroup(const QString& groupSyncId);
    Q_INVOKABLE void goGroupsPage();
    Q_INVOKABLE void goGroupDetailsPage(const QString& syncId);
    Q_INVOKABLE void goGroupEditPage(const QString& syncId = QString());
    Q_INVOKABLE void goQuizHomePage();
    Q_INVOKABLE void goQuizSetupPage(const QString& quizType = QString());
    Q_INVOKABLE void goTranslationQuizSessionPage();
    Q_INVOKABLE void goArticleQuizSessionPage();
    Q_INVOKABLE void goQuizResults();
    Q_INVOKABLE void goSettingsPage();
    Q_INVOKABLE void signIn(const QString& email, const QString& password);
    Q_INVOKABLE QVariantMap registrationValidationErrors(const QString& displayName,
                                                         const QString& email,
                                                         const QString& password,
                                                         const QString& repeatPassword) const;
    Q_INVOKABLE void registerAccount(const QString& displayName,
                                     const QString& email,
                                     const QString& password);
    Q_INVOKABLE void beginReauthentication();
    Q_INVOKABLE bool signOut();
    Q_INVOKABLE bool requestManualSync();
    Q_INVOKABLE void setApplicationActive(bool active);
    Q_INVOKABLE void setNetworkAvailable(bool available);

    Q_INVOKABLE QVariantList availableGroups();
    Q_INVOKABLE QString createGroup(const QString& name, const QString& colorHex = QStringLiteral("#337fe6"),
                                    const QString& iconKey = QStringLiteral("default"));
    Q_INVOKABLE bool updateGroup(const QString& syncId, const QString& name, const QString& colorHex = QStringLiteral("#337fe6"),
                                    const QString& iconKey = QStringLiteral("default"));
    Q_INVOKABLE bool deleteGroup(const QString& syncId);
    Q_INVOKABLE QVariantList loadWords(const QString& sortMode = QStringLiteral("newest"), const QString& groupSyncId = QString());
    Q_INVOKABLE QVariantList searchWords(const QString& query, const QString& sortMode = QStringLiteral("newest"), const QString& groupSyncId = QString());
    Q_INVOKABLE int wordCount(const QString& groupSyncId = QString());
    Q_INVOKABLE int groupCount();
    Q_INVOKABLE qint64 databaseSize();
    Q_INVOKABLE QVariantMap databaseStats();
    Q_INVOKABLE QVariantMap wordById(const QString& syncId);
    Q_INVOKABLE QString createWord(const QVariantMap& wordData);
    Q_INVOKABLE bool updateWord(const QString& syncId, const QVariantMap& wordData);
    Q_INVOKABLE bool deleteWord(const QString& syncId);
    Q_INVOKABLE bool removeWordFromGroup(const QString& wordSyncId, const QString& groupSyncId);
    Q_INVOKABLE bool addWordToGroup(const QString& wordSyncId, const QString& groupSyncId);
    Q_INVOKABLE bool moveWordToGroup(const QString& wordSyncId, const QString& fromGroupSyncId,
                                     const QString& toGroupSyncId);
    Q_INVOKABLE bool exportVocabularyDatabase();
    Q_INVOKABLE bool exportDatabase(const QString& targetPath);
    Q_INVOKABLE bool importDatabaseReplace(const QString& sourcePath);
    Q_INVOKABLE bool importDatabaseMerge(const QString& sourcePath);
    Q_INVOKABLE bool deleteAllData();
    Q_INVOKABLE void openWordDetails(const QString& syncId, bool changesSaved = false);
    Q_INVOKABLE bool takeWordSavedNotification();
    Q_INVOKABLE void openEditWord(const QString& syncId);

    Q_INVOKABLE QVariantList availableQuizModes();
    Q_INVOKABLE QVariantMap quizHomeData();
    Q_INVOKABLE int availableQuizQuestionCount(const QString& type,
                                               const QString& groupSyncId = QString(),
                                               const QString& partOfSpeech = QString());
    Q_INVOKABLE int availableTranslationQuizQuestionCount(const QStringList& groupSyncIds,
                                                          const QStringList& partsOfSpeech,
                                                          const QStringList& learningStates);
    Q_INVOKABLE int availableArticleQuizQuestionCount(const QStringList& groupSyncIds,
                                                      const QStringList& learningStates);
    Q_INVOKABLE QString selectedQuizType() const;
    Q_INVOKABLE bool canStartQuiz(const QString& type,
                                  const QString& groupSyncId = QString(),
                                  int questionCount = 10,
                                  const QString& partOfSpeech = QString());
    Q_INVOKABLE bool startQuiz(const QString& type,
                               const QString& groupSyncId = QString(),
                               int questionCount = 10,
                               const QString& partOfSpeech = QString());
    Q_INVOKABLE bool canStartTranslationQuiz(const QStringList& groupSyncIds,
                                             const QStringList& partsOfSpeech,
                                             const QStringList& learningStates,
                                             int questionCount,
                                             const QString& direction);
    Q_INVOKABLE bool canStartArticleQuiz(const QStringList& groupSyncIds,
                                         const QStringList& learningStates,
                                         int questionCount);
    Q_INVOKABLE bool startTranslationQuiz(const QStringList& groupSyncIds,
                                          const QStringList& partsOfSpeech,
                                          const QStringList& learningStates,
                                          int questionCount,
                                          const QString& direction);
    Q_INVOKABLE bool startArticleQuiz(const QStringList& groupSyncIds,
                                      const QStringList& learningStates,
                                      int questionCount);
    Q_INVOKABLE bool startDefaultQuiz(const QString& type);
    Q_INVOKABLE bool clearQuizScore(const QString& wordSyncId);
    Q_INVOKABLE QVariantMap currentQuizQuestion() const;
    Q_INVOKABLE QVariantMap submitQuizAnswer(const QString& answer);
    Q_INVOKABLE bool nextQuizQuestion();
    Q_INVOKABLE QVariantMap quizProgress() const;
    Q_INVOKABLE QVariantMap quizResult() const;
    Q_INVOKABLE QVariantMap learningStreakState(int recentDateLimit = 14) const;
    Q_INVOKABLE bool retryQuiz();
    Q_INVOKABLE void resetQuiz();

signals:
    void syncStatusChanged();
    void applicationActivityChanged(bool active);

    void currentScreenChanged();
    void lastErrorChanged();
    void selectedWordIdChanged();
    void selectedGroupIdChanged();
    void authStateChanged();
    void authBusyChanged();
    void wordsChanged();
    void groupsChanged();
    void quizStateChanged();

private:
    void navigateTo(const DLScreen& screen);
    void setLastError(const QString& error);
    void setSelectedWordId(const QString& syncId);
    void setAuthState(const QString& authState);
    void setAuthBusy(bool authBusy);
    bool commitWordGroupMemberships(const QString& wordSyncId, const QStringList& groupSyncIds);
    bool openFreeCore();
    void enterFreeCoreAfterAuthenticatedStartup(bool requestInitialSync);
    bool startFreshInstallBootstrap();
    void discardFailedFreshInstallBootstrap();
    bool requestActiveSync(const QString& reason = QStringLiteral("local_change"));
    void handleSyncFinished(bool success);
    bool completeLocalSignOut();
    QString localPathFromUrlOrPath(const QString& value) const;

    DLScreen m_currentScreen = StartupLoadingPage;
    QString m_lastError;
    QString m_databasePath;
    QString m_selectedWordId;
    bool m_wordSavedNotification = false;
    QString m_selectedGroupId;
    QString m_authState;
    bool m_authBusy = false;
    bool m_applicationActive = true;
    bool m_networkAvailable = true;
    bool m_syncRequestedDuringCycle = false;
    bool m_freshInstallBootstrapInProgress = false;
    bool m_freshInstallBootstrapCreatedDatabase = false;
    bool m_adoptExistingLocalStateAfterAuthentication = false;
    bool m_recoveryInProgress = false;
    QUrl m_apiOrigin;
    std::unique_ptr<DLClientAuthService> m_authService;
    std::unique_ptr<DLSyncCoordinator> m_syncCoordinator;
    std::unique_ptr<DLWordService> m_wordService;
    std::unique_ptr<DLGroupService> m_groupService;
    std::unique_ptr<DLQuizService> m_quizService;

};

#endif // DLAPPSTATEMANAGER_H
