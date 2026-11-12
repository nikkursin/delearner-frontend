import Felgo
import QtQuick
import QtQuick.Window
import "Pages"
import "Helper"
import "Components"
import "Views"

/*/////////////////////////////////////
  NOTE:
  Additional integration steps are needed to use Felgo Plugins, for example to add and link required libraries for Android and iOS.
  Please follow the integration steps described in the plugin documentation of your chosen plugins:
  - AdMob: https://felgo.com/doc/plugin-admob/

  To open the documentation of a plugin item in Qt Creator, place your cursor on the item in your QML code and press F1.
  This allows to view the properties, methods and signals of Felgo Plugins directly in Qt Creator.

/////////////////////////////////////*/

App {
    // You get free licenseKeys from https://felgo.com/licenseKey
    // With a licenseKey you can:
    //  * Publish your games & apps for the app stores
    //  * Remove the Felgo Splash Screen or set a custom one (available with the Pro Licenses)
    //  * Add plugins to monetize, analyze & improve your apps (available with the Pro Licenses)
    //licenseKey: "<generate one from https://felgo.com/licenseKey>"

    // This item contains example code for the chosen Felgo Plugins
    // It is hidden by default and will overlay the QML items below if shown


    // PluginMainItem {
    //     id: pluginMainItem
    //     z: 1           // display the plugin example above other items in the QML code below
    //     visible: false // set this to true to show the plugin example
    // }

    // NavigationStack {

    //     DLAppPage {
    //         title: qsTr("Main Page")

    //         navigationBarHidden: true

    //         Image {
    //             source: "../assets/felgo-logo.png"
    //             anchors.centerIn: parent
    //         }
    //     }

    // }

    id: app

    readonly property bool manageMobileViewport: Qt.platform.os === "ios"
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
               safeAreaTop: Math.max(0, Number(NativeUtils.safeAreaInsets.top) || 0)
               safeAreaBottom: Math.max(0, Number(NativeUtils.safeAreaInsets.bottom) || 0)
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
               safeAreaTop: Math.max(0, Number(NativeUtils.safeAreaInsets.top) || 0)
               safeAreaBottom: Math.max(0, Number(NativeUtils.safeAreaInsets.bottom) || 0)
               safeAreaLeft: Math.max(0, Number(NativeUtils.safeAreaInsets.left) || 0)
               safeAreaRight: Math.max(0, Number(NativeUtils.safeAreaInsets.right) || 0)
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

              DLHomePage {
                  // TODO: Remove after testing
                  streakPreviewEnabled: developerStreakPreviewEnabled
              }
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
