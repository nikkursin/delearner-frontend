import QtQuick
import QtQuick.Window
import "Components"
import "Views"

Window {
    id: app

    title: qsTr("DELerner")
    width: 393
    height: 852

    readonly property bool manageMobileViewport: Qt.platform.os === "ios"
                                                   || Qt.platform.os === "android"
    readonly property bool landscapeOrientation: app.Screen.orientation === Qt.LandscapeOrientation
                                                   || app.Screen.orientation === Qt.InvertedLandscapeOrientation
    readonly property real mobileViewportWidth: landscapeOrientation
                                                ? Math.max(app.Screen.width, app.Screen.height)
                                                : Math.min(app.Screen.width, app.Screen.height)
    readonly property real mobileViewportHeight: landscapeOrientation
                                                 ? Math.min(app.Screen.width, app.Screen.height)
                                                 : Math.max(app.Screen.width, app.Screen.height)

    visibility: manageMobileViewport ? Window.FullScreen : Window.AutomaticVisibility

    Binding {
        target: app
        property: "width"
        value: app.mobileViewportWidth
        when: app.manageMobileViewport
        restoreMode: Binding.RestoreNone
    }

    Binding {
        target: app
        property: "height"
        value: app.mobileViewportHeight
        when: app.manageMobileViewport
        restoreMode: Binding.RestoreNone
    }

       Loader {
           id: screenLoader
           anchors.fill: parent

           sourceComponent: {
               if (!appStateManager)
                   return startupLoadingPage
               switch (appStateManager.currentScreen) {
               case 0:
                   return startupLoadingPage
               case 1:
                   return authPage
               case 2:
                   return wordsPage
               case 3:
                   return wordDetails
               case 4:
                   return addEditWordPage
               case 5:
                   return groupsPage
               case 6:
                   return groupEditPage
               case 7:
                   return quizHomePage
               case 8:
                   return quizSetupPage
               case 9:
                   return translationQuizSessionPage
               case 10:
                   return articleQuizSessionPage
               case 11:
                   return quizResults
               case 12:
                   return settingsPage
               case 13:
                   return onboardingPage
               case 14:
                   return groupDetailsPage
               case 15:
                   return homePage
               default:
                   return startupLoadingPage
               }
           }
       }

       Component {
           id: onboardingPage

           DLOnboardingPage {
               safeAreaTop: Math.max(0, Number(DLSafeArea.top) || 0)
               safeAreaBottom: Math.max(0, Number(DLSafeArea.bottom) || 0)
               errorMessage: appStateManager.lastError
               onFinished: appStateManager.finishOnboarding()
           }
       }

       Component {
           id: startupLoadingPage

           DLStartupLoadingPage {
           }
       }

       Component {
           id: authPage

           DLAuthPage {
               safeAreaTop: Math.max(0, Number(DLSafeArea.top) || 0)
               safeAreaBottom: Math.max(0, Number(DLSafeArea.bottom) || 0)
               safeAreaLeft: Math.max(0, Number(DLSafeArea.left) || 0)
               safeAreaRight: Math.max(0, Number(DLSafeArea.right) || 0)
           }
       }

       Component {
           id: wordsPage

           DLWordsPage {

           }
       }

       Component {
              id: wordDetails

              DLWordDetails {

              }
       }

       Component {
              id: addEditWordPage

              DLAddEditWordPage {
                  editMode: appStateManager.selectedWordId.length > 0
                  wordId: appStateManager.selectedWordId
                  initialGroupId: appStateManager.selectedGroupId
              }
       }

       Component {
              id: groupsPage

              DLGroupsPage {

              }
       }

       Component {
              id: groupEditPage

              DLGroupEditPage {
                  groupId: appStateManager.selectedGroupId
              }
       }

       Component {
              id: groupDetailsPage

              DLGroupDetailsPage {
                  groupId: appStateManager.selectedGroupId
              }
       }

       Component {
              id: homePage

              DLHomePage {}
       }

       Component {
              id: quizHomePage

              DLQuizHomePage {

              }
       }

       Component {
              id: quizSetupPage

              DLQuizSetupPage {

              }
       }

       Component {
              id: translationQuizSessionPage

              DLTranslationQuizSessionPage {

              }
       }

       Component {
              id: articleQuizSessionPage

              DLArticleQuizSessionPage {

              }
       }

       Component {
              id: quizResults

              DLQuizResults {

              }
       }

       Component {
              id: settingsPage

              DLSettingsPage {

              }
       }
}
