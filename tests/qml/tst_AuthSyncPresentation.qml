import QtQuick
import QtTest
import "../../qml/Views"

TestCase {
    id: testCase
    name: "AuthSyncPresentation"
    visible: true
    when: windowShown
    width: 1024
    height: 900

    property int signInCalls: 0
    property int registrationCalls: 0
    property string submittedName: ""
    property string submittedEmail: ""
    property string submittedPassword: ""

    QtObject {
        id: appStateManager
        property string authState: "authentication_required"
        property bool authBusy: false
        property string lastError: ""
        property string authErrorCode: ""
        property string accountEmail: "learner@example.com"
        property string accountDisplayName: ""

        function registrationValidationErrors(displayName, email, password, repeatPassword) {
            var errors = ({})
            var normalizedName = String(displayName || "").trim()
            if (normalizedName.length < 2 || normalizedName.length > 80)
                errors.displayName = "Enter a name between 2 and 80 characters."
            var normalizedEmail = String(email || "").trim().toLowerCase()
            var parts = normalizedEmail.split("@")
            if (normalizedEmail.length < 3 || normalizedEmail.length > 254
                    || /\s/.test(normalizedEmail) || parts.length !== 2
                    || parts[0].length === 0 || parts[1].split(".").length < 2
                    || parts[1].split(".").some(function(label) {
                        return label.length === 0 || label.charAt(0) === "-"
                                || label.charAt(label.length - 1) === "-"
                    }))
                errors.email = "Enter a valid email address."
            var suppliedPassword = String(password || "")
            if (suppliedPassword.length < 8 || suppliedPassword.length > 128
                    || /^\s+$/.test(suppliedPassword))
                errors.password = "Use 8 to 128 characters; shorter passwords need two character types."
            if (String(repeatPassword || "").length === 0)
                errors.repeatPassword = "Repeat your password."
            else if (suppliedPassword !== String(repeatPassword))
                errors.repeatPassword = "Passwords do not match."
            return errors
        }

        function signIn(email, password) {
            testCase.signInCalls += 1
            testCase.submittedEmail = email
            testCase.submittedPassword = password
        }
        function registerAccount(displayName, email, password) {
            testCase.registrationCalls += 1
            testCase.submittedName = displayName
            testCase.submittedEmail = email
            testCase.submittedPassword = password
        }
    }

    Component { id: startup; DLStartupLoadingPage { width: 393; height: 852 } }
    Component { id: auth; DLAuthPage { width: 393; height: 852 } }

    function init() {
        signInCalls = 0
        registrationCalls = 0
        submittedName = ""
        submittedEmail = ""
        submittedPassword = ""
        appStateManager.authState = "authentication_required"
        appStateManager.authBusy = false
        appStateManager.lastError = ""
        appStateManager.authErrorCode = ""
        appStateManager.accountEmail = "learner@example.com"
    }

    function createAuth(properties) {
        var page = createTemporaryObject(auth, testCase, properties || ({}))
        verify(page !== null)
        wait(20)
        return page
    }

    function openCreateAccount(page) {
        mouseClick(findChild(page, "authCreateAccount"))
        tryCompare(page, "authRoute", "createAccount")
        verify(findChild(page, "authCreateName") !== null)
    }

    function test_bootstrapDoesNotInventCompletedSteps() {
        appStateManager.authState = "bootstrapping"
        var page = createTemporaryObject(startup, testCase)
        compare(page.bootstrapping, true)
        compare(findChild(page, "startupSteps").count, 0)
        appStateManager.authState = "authenticated_session"
        compare(findChild(page, "startupSteps").count, 3)
    }

    function test_authBusyAndReadableError() {
        var page = createAuth()
        var email = findChild(page, "authEmail")
        var password = findChild(page, "authPassword")
        var error = findChild(page, "authError")
        compare(error.visible, false)
        appStateManager.authBusy = true
        compare(email.enabled, false)
        compare(password.enabled, false)
        compare(findChild(page, "authCreateAccount").enabled, false)
        appStateManager.authBusy = false
        appStateManager.lastError = "Email or password is incorrect. Please try again."
        compare(email.enabled, true)
        compare(password.enabled, true)
        compare(error.visible, true)
        compare(error.text, appStateManager.lastError)
    }

    function test_separateRoutesAndBackNavigation() {
        var page = createAuth()
        compare(page.authRoute, "signIn")
        compare(findChild(page, "authHeading").text, "Sign in")
        openCreateAccount(page)
        compare(findChild(page, "authHeading").text, "Create account")
        mouseClick(findChild(page, "authBackToSignIn"))
        tryCompare(page, "authRoute", "signIn")
        verify(findChild(page, "authEmail") !== null)
    }

    function test_createAccountValidationAndSubmission() {
        var page = createAuth()
        openCreateAccount(page)
        var name = findChild(page, "authCreateName")
        var email = findChild(page, "authCreateEmail")
        var password = findChild(page, "authCreatePassword")
        var repeat = findChild(page, "authCreateRepeatPassword")
        var submit = findChild(page, "authCreateSubmit")

        name.text = "A"
        email.text = "not-an-email"
        password.text = "password"
        repeat.text = "different"
        mouseClick(submit)
        compare(registrationCalls, 0)
        verify(findChild(page, "authCreateNameError").visible)
        verify(findChild(page, "authCreateEmailError").visible)
        verify(findChild(page, "authCreateRepeatPasswordError").visible)

        name.text = "Ada Learner"
        email.text = "ada@example.com"
        password.text = "Password1"
        repeat.text = "Password1"
        mouseClick(submit)
        compare(registrationCalls, 1)
        compare(submittedName, "Ada Learner")
        compare(submittedEmail, "ada@example.com")
        compare(submittedPassword, "Password1")
    }

    function test_backendFieldErrorAndProviderPlaceholders() {
        var page = createAuth()
        openCreateAccount(page)
        appStateManager.authErrorCode = "weak_password"
        appStateManager.lastError = "Password does not meet the registration requirements."
        compare(findChild(page, "authCreatePasswordError").text, appStateManager.lastError)

        var apple = findChild(page, "authAppleProvider")
        var google = findChild(page, "authGoogleProvider")
        verify(apple.visible)
        verify(google.visible)
        compare(apple.enabled, false)
        compare(google.enabled, false)
        mouseClick(apple)
        mouseClick(google)
        compare(signInCalls, 0)
        compare(registrationCalls, 0)
    }

    function test_recoveryModeUsesSameAccountLanguageAndLocksRoute() {
        var page = createAuth()
        openCreateAccount(page)
        appStateManager.authState = "reauthentication_required"
        tryCompare(page, "authRoute", "signIn")
        compare(findChild(page, "authGuidance").text,
                "Your sign-in expired. Your changes are saved on this device. Sign in again to sync.")
        compare(findChild(page, "authEmail").text, appStateManager.accountEmail)
        compare(findChild(page, "authEmail").enabled, false)
        compare(findChild(page, "authSignIn").text, "Sign in again")
        compare(findChild(page, "authCreateAccount").visible, false)
    }

    function test_focusReturnOrderAndAccessibleNames() {
        var page = createAuth()
        openCreateAccount(page)
        var name = findChild(page, "authCreateName")
        var email = findChild(page, "authCreateEmail")
        var password = findChild(page, "authCreatePassword")
        var repeat = findChild(page, "authCreateRepeatPassword")

        compare(name.Accessible.name, "Name")
        compare(email.Accessible.name, "Email")
        compare(password.Accessible.name, "Password")
        compare(repeat.Accessible.name, "Repeat password")
        name.forceActiveFocus()
        verify(name.activeFocus)
        keyClick(Qt.Key_Return)
        tryVerify(function() { return email.activeFocus })
        keyClick(Qt.Key_Return)
        tryVerify(function() { return password.activeFocus })
        keyClick(Qt.Key_Return)
        tryVerify(function() { return repeat.activeFocus })
    }

    function test_responsiveGeometry_data() {
        return [
            { tag: "phone-portrait", width: 393, height: 852, left: 0, right: 0 },
            { tag: "phone-landscape", width: 852, height: 393, left: 24, right: 24 },
            { tag: "tablet-portrait", width: 768, height: 1024, left: 0, right: 0 },
            { tag: "tablet-landscape", width: 1366, height: 1024, left: 0, right: 0 }
        ]
    }

    function test_responsiveGeometry(data) {
        var page = createAuth({
            width: data.width,
            height: data.height,
            safeAreaLeft: data.left,
            safeAreaRight: data.right,
            safeAreaTop: 12,
            safeAreaBottom: 18
        })
        var form = findChild(page, "authForm")
        var expected = Math.min(480, data.width - data.left - data.right - 48)
        compare(form.width, expected)
        verify(form.x >= data.left + 23 || form.width === 480)
        openCreateAccount(page)
        verify(findChild(page, "authScroll").contentHeight >= data.height)
        compare(findChild(page, "authCreateSubmit").height >= 48, true)
    }
}
