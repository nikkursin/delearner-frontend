pragma ComponentBehavior: Bound

import QtQuick
import QtTest
import "../../qml/Views"

TestCase {
    id: tests

    name: "Home"
    when: windowShown
    width: 1024
    height: 900
    visible: true

    property int profileCalls: 0
    property int manualSyncCalls: 0
    property bool manualSyncAccepted: true
    property int learningDayMutationCalls: 0
    property int quizCompletionCalls: 0
    property int outboxMutationCalls: 0

    QtObject {
        id: appStateManager

        property string accountEmail: "nikyta.learner@example.com"
        property string accountDisplayName: "Nikyta Learner"
        property string authState: "authenticated_session"
        property string syncStatus: "Your changes are synchronized."
        property string syncError: ""
        property bool syncBusy: false
        property var injectedStreakState: ({
            currentStreak: 0,
            completedDates: [],
            completedToday: false,
            today: "2026-11-10"
        })

        signal quizStateChanged()

        function learningStreakState(recentDateLimit) {
            return injectedStreakState
        }

        function goSettingsPage() { tests.profileCalls += 1 }
        function requestManualSync() {
            tests.manualSyncCalls += 1
            if (tests.manualSyncAccepted) {
                syncBusy = true
                syncStatus = "Syncing…"
            }
            return tests.manualSyncAccepted
        }
        function saveLearningDay() { tests.learningDayMutationCalls += 1 }
        function recordQuizCompletion() { tests.quizCompletionCalls += 1 }
        function appendOutboxEvent() { tests.outboxMutationCalls += 1 }
        function goWordsPage() {}
        function goGroupsPage() {}
        function goAddEditWordPage() {}
        function goQuizHomePage() {}
    }

    Component {
        id: homeComponent
        DLHomePage {}
    }

    function init() {
        profileCalls = 0
        manualSyncCalls = 0
        manualSyncAccepted = true
        learningDayMutationCalls = 0
        quizCompletionCalls = 0
        outboxMutationCalls = 0
        appStateManager.accountEmail = "nikyta.learner@example.com"
        appStateManager.accountDisplayName = "Nikyta Learner"
        appStateManager.authState = "authenticated_session"
        appStateManager.syncStatus = "Your changes are synchronized."
        appStateManager.syncError = ""
        appStateManager.syncBusy = false
        appStateManager.injectedStreakState = {
            currentStreak: 0,
            completedDates: [],
            completedToday: false,
            today: "2026-11-10"
        }
    }

    function createHome(width, height, state) {
        appStateManager.injectedStreakState = state
        var page = createTemporaryObject(homeComponent, tests, {
            width: width,
            height: height
        })
        verify(page !== null)
        wait(30)
        return page
    }

    function stateFor(streak, completedToday) {
        var completedDates = []
        for (var offset = completedToday ? 0 : 1;
             completedDates.length < Math.min(streak, 32);
             ++offset) {
            var date = new Date(Date.UTC(2026, 10, 10 - offset))
            completedDates.push(date.toISOString().slice(0, 10))
        }
        return {
            currentStreak: streak,
            completedDates: completedDates,
            completedToday: completedToday,
            today: "2026-11-10"
        }
    }

    function test_truthfulStateVariants() {
        var zeroPage = createHome(393, 852, stateFor(0, false))
        compare(findChild(zeroPage, "homeStreakCount").text, "0 day streak")
        compare(findChild(zeroPage, "homeStreakEyebrow").text, "READY WHEN YOU ARE")
        verify(findChild(zeroPage, "homeStreakSupport").text.indexOf("begin") >= 0)
        zeroPage.destroy()

        var activePage = createHome(393, 852, stateFor(2, true))
        compare(findChild(activePage, "homeStreakEyebrow").text, "NICE WORK TODAY")
        compare(findChild(activePage, "homeStreakSupport").text,
                "Today's learning day is complete.")
        activePage.destroy()

        var atRiskPage = createHome(393, 852, stateFor(7, false))
        compare(findChild(atRiskPage, "homeStreakEyebrow").text, "KEEP SHOWING UP")
        verify(findChild(atRiskPage, "homeStreakSupport").text.indexOf("keep your streak") >= 0)
    }

    function test_recentDatesComeFromInjectedState() {
        var page = createHome(393, 852, {
            currentStreak: 2,
            completedDates: ["2026-11-11", "2026-11-09"],
            completedToday: true,
            today: "2026-11-11"
        })

        compare(findChild(page, "homeDateLabel_2026-11-05").text, "5")
        compare(findChild(page, "homeDateLabel_2026-11-11").text, "11")
        compare(findChild(page, "homeDateState_2026-11-11").color, "#1d1d1d")
        compare(findChild(page, "homeDateState_2026-11-09").color, "#1d1d1d")
        compare(findChild(page, "homeDateState_2026-11-10").color, "#f2f2f2")

        var previousX = -1
        for (var day = 5; day <= 11; ++day) {
            var label = findChild(page, "homeDateLabel_2026-11-"
                                  + String(day).padStart(2, "0"))
            var pagePosition = label.mapToItem(page, 0, 0)
            verify(pagePosition.x > previousX)
            previousX = pagePosition.x
        }
    }

    function test_streakRefreshesAfterQuizAndSyncChanges() {
        var page = createHome(393, 852, stateFor(11, true))
        compare(page.canonicalCurrentStreak, 11)
        compare(findChild(page, "homeStreakCount").text, "11 day streak")

        appStateManager.injectedStreakState = stateFor(8, false)
        appStateManager.quizStateChanged()
        tryCompare(page, "canonicalCurrentStreak", 8)
        compare(findChild(page, "homeStreakCount").text, "8 day streak")

        appStateManager.injectedStreakState = stateFor(10, true)
        appStateManager.syncStatus = "Pull reconciliation complete."
        tryCompare(page, "canonicalCurrentStreak", 10)
        compare(findChild(page, "homeStreakCount").text, "10 day streak")
    }

    function test_dogCompositionAcrossRequiredStreaks_data() {
        return [
            { tag: "one", streak: 1 },
            { tag: "two", streak: 2 },
            { tag: "seven", streak: 7 },
            { tag: "eight", streak: 8 },
            { tag: "ten", streak: 10 },
            { tag: "eleven", streak: 11 },
            { tag: "fourteen", streak: 14 },
            { tag: "fifteen", streak: 15 },
            { tag: "thirty", streak: 30 }
        ]
    }

    function test_dogCompositionAcrossRequiredStreaks(data) {
        var page = createHome(393, 852, stateFor(data.streak, true))
        var dog = findChild(page, "streakDog")
        var firstRow = findChild(page, "streakDogRow0")
        var tail = findChild(page, "streakDogTail0")
        var face = findChild(page, "streakDogFace0")
        var middle = findChild(page, "streakDogMiddle0")

        compare(findChild(page, "homeStreakCount").text, data.streak + " day streak")
        verify(dog !== null)
        verify(firstRow.width <= dog.width + 0.5)
        compare(tail.width, dog.tailWidth)
        compare(face.width, dog.faceWidth)
        compare(middle.fillMode, Image.TileHorizontally)
        compare(dog.rowCount, Math.ceil(data.streak / 7))

        var representedDays = 0
        for (var rowIndex = 0; rowIndex < dog.rowCount; ++rowIndex) {
            var row = findChild(page, "streakDogRow" + rowIndex)
            var expectedSpan = Math.min(7, data.streak - (rowIndex * 7))
            compare(row.daySpan, expectedSpan)
            verify(row.width <= dog.width + 0.5)
            compare(findChild(page, "streakDogTail" + rowIndex).width,
                    dog.tailWidth)
            compare(findChild(page, "streakDogFace" + rowIndex).width,
                    dog.faceWidth)
            representedDays += row.daySpan
        }
        compare(representedDays, data.streak)
    }

    function test_phoneTabletLayoutAndAccessibility_data() {
        return [
            { tag: "small-phone", width: 360, height: 720 },
            { tag: "phone", width: 393, height: 852 },
            { tag: "tablet-portrait", width: 768, height: 1024 },
            { tag: "tablet-landscape", width: 1024, height: 768 }
        ]
    }

    function test_phoneTabletLayoutAndAccessibility(data) {
        var page = createHome(data.width, data.height, stateFor(8, false))
        var card = findChild(page, "homeStreakCard")
        var profile = findChild(page, "homeProfileAffordance")
        var sync = findChild(page, "homeSyncAction")
        var flickable = findChild(page, "pageFlickable")

        tryVerify(function() { return card.width > 0 })
        verify(card.width <= 760)
        verify(card.width <= data.width - (2 * page.pagePadding) + 1)
        verify(card.height > 0)
        verify(flickable.contentWidth <= flickable.width + 0.5)
        compare(profile.Accessible.name,
                "Open Profile for Nikyta Learner")
        compare(sync.Accessible.name, "Synchronize now")
        verify(sync.width >= 44)
        verify(sync.height >= 44)
        compare(findChild(page, "homeSyncIcon").width, 24)
        compare(findChild(page, "homeSyncIcon").height, 24)
        compare(findChild(page, "homeSyncBackground").color, "#00000000")
        verify(sync.x > profile.x)
        verify(sync.x + sync.width <= card.x + card.width + 1)
        compare(findChild(page, "homeGreeting").Accessible.name,
                "Hi, Nikyta Learner")

        mouseClick(profile, profile.width / 2, profile.height / 2)
        compare(profileCalls, 1)
    }

    function test_manualSyncUsesExistingActionOnceAndDisablesWhileBusy() {
        var page = createHome(393, 852, stateFor(1, false))
        var sync = findChild(page, "homeSyncAction")
        var icon = findChild(page, "homeSyncIcon")
        var rotation = findChild(page, "homeSyncRotation")

        verify(sync.enabled)
        verify(String(icon.source).indexOf("assets/icons/sync-refresh-idle.svg") >= 0)
        compare(icon.width, 24)
        compare(icon.height, 24)
        verify(!rotation.running)
        compare(icon.rotation, 0)
        mouseClick(sync, sync.width / 2, sync.height / 2)
        compare(manualSyncCalls, 1)
        tryCompare(sync, "enabled", false)
        verify(rotation.running)

        mouseClick(sync, sync.width / 2, sync.height / 2)
        compare(manualSyncCalls, 1)
    }

    function test_automaticSyncDoesNotAnimateHomeControl() {
        appStateManager.syncBusy = true
        appStateManager.syncStatus = "Automatic synchronization is running."
        var page = createHome(393, 852, stateFor(1, false))
        var sync = findChild(page, "homeSyncAction")
        var rotation = findChild(page, "homeSyncRotation")

        verify(!sync.enabled)
        verify(!rotation.running)
    }

    function test_refusedManualSyncDoesNotAnimateHomeControl() {
        manualSyncAccepted = false
        var page = createHome(393, 852, stateFor(1, false))
        var sync = findChild(page, "homeSyncAction")
        var rotation = findChild(page, "homeSyncRotation")

        mouseClick(sync, sync.width / 2, sync.height / 2)
        compare(manualSyncCalls, 1)
        verify(!rotation.running)
    }

    function test_manualSyncStopsAfterSuccess() {
        var page = createHome(393, 852, stateFor(1, false))
        var sync = findChild(page, "homeSyncAction")
        var rotation = findChild(page, "homeSyncRotation")

        mouseClick(sync, sync.width / 2, sync.height / 2)
        tryVerify(function() { return rotation.running })

        appStateManager.syncStatus = "Your changes are synchronized."
        appStateManager.syncBusy = false
        tryVerify(function() { return !rotation.running })
    }

    function test_manualSyncStopsAfterFailure() {
        var page = createHome(393, 852, stateFor(1, false))
        var sync = findChild(page, "homeSyncAction")
        var icon = findChild(page, "homeSyncIcon")
        var rotation = findChild(page, "homeSyncRotation")

        mouseClick(sync, sync.width / 2, sync.height / 2)
        tryVerify(function() { return rotation.running })

        appStateManager.syncError = "Network unavailable"
        appStateManager.syncBusy = false
        tryVerify(function() { return !rotation.running })
        verify(String(icon.source).indexOf("assets/icons/sync-refresh-error.svg") >= 0)
        compare(sync.Accessible.name, "Retry synchronization")
    }

    function test_syncFailureRemainsActionableAndProtectsLocalDataCopy() {
        appStateManager.syncError = "Network unavailable"
        var page = createHome(1024, 768, stateFor(1, false))
        var sync = findChild(page, "homeSyncAction")
        var icon = findChild(page, "homeSyncIcon")
        var rotation = findChild(page, "homeSyncRotation")

        verify(sync.enabled)
        compare(sync.Accessible.name, "Retry synchronization")
        verify(String(icon.source).indexOf("assets/icons/sync-refresh-error.svg") >= 0)
        verify(!rotation.running)
        verify(sync.Accessible.description.indexOf("Network unavailable") >= 0)
        verify(sync.Accessible.description.indexOf("remains on this device") >= 0)
        verify(findChild(page, "homeStorageStatus").text.indexOf("safe on this device") >= 0)

        appStateManager.syncError = ""
        appStateManager.syncStatus = "Your changes are synchronized."
        tryVerify(function() {
            return String(icon.source).indexOf("assets/icons/sync-refresh-idle.svg") >= 0
        })
        compare(sync.Accessible.name, "Synchronize now")
        verify(!rotation.running)
    }

    function test_offlineCopyDoesNotImplyLocalFailure() {
        appStateManager.syncError = "Network unavailable"
        var page = createHome(393, 852, stateFor(1, false))
        var status = findChild(page, "homeStorageStatus").text

        verify(status.indexOf("safe on this device") >= 0)
        verify(status.indexOf("retry") >= 0)
        verify(status.indexOf("lost") < 0)
    }

    // TODO: Remove after testing
    function test_developerPreviewChangesPresentationWithoutMutation_data() {
        return [
            { tag: "zero", streak: 0 },
            { tag: "one", streak: 1 },
            { tag: "seven", streak: 7 },
            { tag: "eight", streak: 8 },
            { tag: "ten", streak: 10 },
            { tag: "eleven", streak: 11 },
            { tag: "fourteen", streak: 14 },
            { tag: "fifteen", streak: 15 },
            { tag: "thirty", streak: 30 }
        ]
    }

    function test_developerPreviewChangesPresentationWithoutMutation(data) {
        var page = createHome(393, 852, stateFor(4, true))
        page.streakPreviewEnabled = true

        var loader = findChild(page, "homeStreakPreviewLoader")
        tryCompare(loader, "status", Loader.Ready)
        var slider = findChild(page, "streakPreviewSlider")
        verify(slider !== null)

        slider.value = data.streak
        tryCompare(page, "previewStreak", data.streak)
        compare(findChild(page, "homeStreakCount").text,
                data.streak + " day streak")
        compare(page.canonicalCurrentStreak, 4)
        compare(appStateManager.injectedStreakState.currentStreak, 4)
        compare(learningDayMutationCalls, 0)
        compare(quizCompletionCalls, 0)
        compare(outboxMutationCalls, 0)
        compare(manualSyncCalls, 0)
    }

    // TODO: Remove after testing
    function test_developerPreviewCanReturnToCanonicalPresentation() {
        var page = createHome(393, 852, stateFor(8, true))
        page.streakPreviewEnabled = true
        var loader = findChild(page, "homeStreakPreviewLoader")
        tryCompare(loader, "status", Loader.Ready)
        var slider = findChild(page, "streakPreviewSlider")

        slider.value = 15
        tryCompare(page, "previewStreak", 15)
        slider.value = 8
        tryCompare(page, "previewStreak", 8)

        compare(page.currentStreak, page.canonicalCurrentStreak)
        verify(findChild(page, "streakPreviewLabel").text.indexOf("matches real streak") >= 0)
        compare(appStateManager.injectedStreakState.currentStreak, 8)
    }

    // TODO: Remove after testing
    function test_releaseModeHasNoPreviewControlOrAccessibleSlider() {
        var page = createHome(393, 852, stateFor(7, true))
        var loader = findChild(page, "homeStreakPreviewLoader")

        compare(page.streakPreviewEnabled, false)
        compare(loader.active, false)
        compare(loader.item, null)
        compare(findChild(page, "streakPreviewControl"), null)
        compare(findChild(page, "streakPreviewSlider"), null)
    }
}
