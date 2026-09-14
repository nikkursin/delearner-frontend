import QtQuick
import QtTest
import "../../qml/Views"

TestCase {
    id: testCase
    name: "AuthSyncPresentation"
    visible: true
    when: windowShown
    width: 393
    height: 852

    QtObject {
        id: appStateManager
        property string authState: "bootstrapping"
        property bool authBusy: false
        property string lastError: ""
    }
    Component { id: startup; DLStartupLoadingPage { width: 393; height: 852 } }
    Component { id: auth; DLAuthPage { width: 393; height: 852 } }

    function test_bootstrapDoesNotInventCompletedSteps() {
        appStateManager.authState = "bootstrapping"
        var page = createTemporaryObject(startup, testCase)
        compare(page.bootstrapping, true)
        compare(findChild(page, "startupSteps").count, 0)
        appStateManager.authState = "authenticated_session"
        compare(findChild(page, "startupSteps").count, 3)
    }
    function test_authBusyAndReadableError() {
        appStateManager.authBusy = false
        appStateManager.lastError = ""
        var page = createTemporaryObject(auth, testCase)
        var email = findChild(page, "authEmail")
        var password = findChild(page, "authPassword")
        var error = findChild(page, "authError")
        compare(error.visible, false)
        appStateManager.authBusy = true
        compare(email.enabled, false)
        compare(password.enabled, false)
        appStateManager.authBusy = false
        appStateManager.lastError = "Email or password is incorrect. Please try again."
        compare(email.enabled, true)
        compare(password.enabled, true)
        compare(error.visible, true)
        compare(error.text, appStateManager.lastError)
    }
}
