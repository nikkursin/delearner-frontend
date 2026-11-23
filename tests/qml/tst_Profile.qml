pragma ComponentBehavior: Bound

import QtQuick
import QtTest
import "../../qml/Views"

TestCase {
    id: tests

    name: "Profile"
    when: windowShown
    width: 1024
    height: 900
    visible: true

    property int manualSyncCalls: 0
    property int recoveryCalls: 0
    property int signOutCalls: 0
    property int deleteAllCalls: 0
    property int homeCalls: 0
    property int storedWords: 24
    property int storedGroups: 5
    property bool signOutSucceeds: true
    property bool deleteAllSucceeds: true

    QtObject {
        id: appStateManager

        property string authState: "authenticated_session"
        property bool authBusy: false
        property string lastError: ""
        property string accountEmail: "learner@example.com"
        property string accountDisplayName: "Ada Learner"
        property string syncStatus: "Your changes are synchronized."
        property string syncError: ""
        property bool syncBusy: false

        signal wordsChanged()

        function databaseStats() {
            return {
                word_count: tests.storedWords,
                group_count: tests.storedGroups,
                db_size_bytes: 1536
            }
        }
        function beginReauthentication() { tests.recoveryCalls += 1 }
        function requestManualSync() { tests.manualSyncCalls += 1; return true }
        function signOut() { tests.signOutCalls += 1; return tests.signOutSucceeds }
        function deleteAllData() {
            tests.deleteAllCalls += 1
            if (tests.deleteAllSucceeds) {
                tests.storedWords = 0
                tests.storedGroups = 0
            }
            return tests.deleteAllSucceeds
        }

        function goWordsPage() {}
        function goGroupsPage() {}
        function goAddEditWordPage() {}
        function goQuizHomePage() {}
        function goSettingsPage() {}
        function goHomePage() { tests.homeCalls += 1 }
    }

    Component {
        id: profileComponent

        DLSettingsPage {
            safeAreaInsetsOverride: ({top: 0, right: 0, bottom: 0, left: 0})
        }
    }

    function init() {
        manualSyncCalls = 0
        recoveryCalls = 0
        signOutCalls = 0
        deleteAllCalls = 0
        homeCalls = 0
        storedWords = 24
        storedGroups = 5
        signOutSucceeds = true
        deleteAllSucceeds = true
        appStateManager.authState = "authenticated_session"
        appStateManager.authBusy = false
        appStateManager.lastError = ""
        appStateManager.accountEmail = "learner@example.com"
        appStateManager.accountDisplayName = "Ada Learner"
        appStateManager.syncStatus = "Your changes are synchronized."
        appStateManager.syncError = ""
        appStateManager.syncBusy = false
    }

    function createProfile(width, height) {
        var page = createTemporaryObject(profileComponent, tests, {
            width: width,
            height: height
        })
        verify(page !== null)
        wait(20)
        return page
    }

    function test_profileRenameAccountAndStatistics() {
        var page = createProfile(393, 852)

        compare(findChild(page, "profileHeading").text, "Profile")
        compare(findChild(page, "navigation-home-label").text, "Home")
        verify(findChild(page, "navigation-settings-label") === null)
        compare(findChild(page, "profileAccountLabel").text, "Ada Learner")
        compare(findChild(page, "profileAccountState").text, "Signed in")
        compare(findChild(page, "profileWordsStat").value, "24")
        compare(findChild(page, "profileGroupsStat").value, "5")
        compare(findChild(page, "profileDatabaseSize").value, "1.5 KB")
        verify(!findChild(page, "signInAgainAction").visible)

        var placeholderNames = ["accountInfo", "sounds", "notifications", "aboutUs", "shareWithFriends", "helpSupport"]
        for (var index = 0; index < placeholderNames.length; ++index) {
            var placeholder = findChild(page, "profilePlaceholder_" + placeholderNames[index])
            verify(placeholder !== null)
            compare(placeholder.enabled, false)
            compare(placeholder.actionText, "Coming soon")
        }
    }

    function test_returnToHomeAndRepeatRouteCycle() {
        var page = createProfile(393, 852)
        var back = findChild(page, "profileBackAction")
        var home = findChild(page, "navigation-home")

        compare(back.Accessible.name, "Back to Home")
        back.clicked()
        compare(homeCalls, 1)
        mouseClick(home, home.width / 2, home.height / 2)
        compare(homeCalls, 2)
    }

    function test_reauthenticationStateAndRecoveryAction() {
        appStateManager.authState = "reauthentication_required"
        var page = createProfile(393, 852)
        var recovery = findChild(page, "signInAgainAction")

        compare(findChild(page, "profileAccountState").text, "Sign-in required")
        verify(findChild(page, "reauthenticationMessage").visible)
        verify(recovery.visible)
        verify(recovery.enabled)
        recovery.clicked()
        compare(recoveryCalls, 1)

        appStateManager.authBusy = true
        compare(recovery.enabled, false)
    }

    function test_syncingAndFailurePresentation() {
        appStateManager.syncBusy = true
        appStateManager.syncStatus = "Syncing…"
        appStateManager.syncError = "Could not sync. Your changes remain on this device."
        var page = createProfile(393, 852)
        var manualSync = findChild(page, "manualSyncAction")

        verify(findChild(page, "syncActivity").running)
        compare(findChild(page, "syncStatusText").text, "Syncing…")
        compare(findChild(page, "syncErrorText").text, appStateManager.syncError)
        verify(findChild(page, "syncErrorText").visible)
        verify(!manualSync.enabled)
        verify(!findChild(page, "signOutAction").enabled)

        appStateManager.syncBusy = false
        appStateManager.syncError = ""
        verify(manualSync.enabled)
        manualSync.clicked()
        compare(manualSyncCalls, 1)
    }

    function test_signOutAndDeleteConfirmations() {
        var page = createProfile(393, 852)
        var signOut = findChild(page, "signOutAction")
        var signOutConfirmation = findChild(page, "signOutConfirmation")
        var deleteAll = findChild(page, "deleteAllAction")
        var deleteConfirmation = findChild(page, "deleteAllConfirmation")

        signOut.clicked()
        tryCompare(signOutConfirmation, "opened", true)
        signOutSucceeds = false
        appStateManager.lastError = "Sign out is unavailable while changes are waiting to sync."
        signOutConfirmation.primaryClicked()
        compare(signOutCalls, 1)
        compare(page.statusMessage, appStateManager.lastError)
        compare(page.statusIsError, true)

        deleteAll.clicked()
        tryCompare(deleteConfirmation, "opened", true)
        deleteConfirmation.primaryClicked()
        compare(deleteAllCalls, 1)
        compare(page.totalWords, 0)
        compare(page.totalGroups, 0)
        compare(page.statusMessage, "All vocabulary and groups deleted.")
        compare(page.statusIsError, false)
    }

    function test_responsiveScrollableLayout_data() {
        return [
            { tag: "small-phone", width: 360, height: 720 },
            { tag: "phone", width: 393, height: 852 },
            { tag: "tablet", width: 1024, height: 768 }
        ]
    }

    function test_responsiveScrollableLayout(data) {
        var page = createProfile(data.width, data.height)
        var header = findChild(page, "profileAccountHeader")
        var flickable = findChild(page, "pageFlickable")

        tryVerify(function() { return header.width > 0 })
        verify(header.width <= 760)
        verify(header.width <= data.width - (2 * page.pagePadding) + 1)
        verify(flickable.contentHeight > flickable.height)
        flickable.contentY = flickable.contentHeight - flickable.height
        compare(flickable.contentY, flickable.contentHeight - flickable.height)
    }
}
