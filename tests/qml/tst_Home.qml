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
        signal applicationActivityChanged(bool active)

        onSyncErrorChanged: syncStatusChanged()
        onSyncBusyChanged: syncStatusChanged()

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
        DLHomePage {
            safeAreaInsetsOverride: ({top: 0, right: 0, bottom: 0, left: 0})
        }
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

    function createHome(width, height, state, minimumSyncDuration) {
        appStateManager.injectedStreakState = state
        var properties = {
            width: width,
            height: height
        }
        if (minimumSyncDuration !== undefined)
            properties.manualSyncMinimumDurationMs = minimumSyncDuration
        var page = createTemporaryObject(homeComponent, tests, properties)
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

    function stateAt(today, streak, completedDates) {
        return {
            currentStreak: streak,
            completedDates: completedDates,
            completedToday: completedDates.indexOf(today) >= 0,
            today: today
        }
    }

    function consecutiveState(today, streak, completedToday, extraDates) {
        var todayParts = today.split("-")
        var end = new Date(Date.UTC(Number(todayParts[0]),
                                    Number(todayParts[1]) - 1,
                                    Number(todayParts[2])))
        if (!completedToday)
            end.setUTCDate(end.getUTCDate() - 1)
        var completedDates = extraDates ? extraDates.slice() : []
        for (var offset = 0; offset < streak; ++offset) {
            var date = new Date(end.getTime())
            date.setUTCDate(date.getUTCDate() - offset)
            var iso = date.toISOString().slice(0, 10)
            if (completedDates.indexOf(iso) < 0)
                completedDates.push(iso)
        }
        return stateAt(today, streak, completedDates)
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

    function test_compactCalendarShowsWholeMonthAndTruthfulStates() {
        var page = createHome(393, 852,
                              stateAt("2026-05-05", 0,
                                      ["2026-05-03", "2026-05-01"]))
        page.calendarFirstDayOfWeek = 1
        var calendar = findChild(page, "homeMonthCalendar")

        compare(calendar.calendarYear, 2026)
        compare(calendar.calendarMonth, 5)
        compare(calendar.daysInMonth, 31)
        compare(calendar.leadingBlankCount, 4)
        compare(calendar.calendarCells.length, 35)
        verify(calendar.height <= 210)
        compare(findChild(page, "monthCalendarDay1").dayState, "completed")
        compare(findChild(page, "monthCalendarDay2").dayState, "past-missed")
        compare(findChild(page, "monthCalendarDay3").dayState, "completed")
        compare(findChild(page, "monthCalendarDay5").dayState, "today-incomplete")
        compare(findChild(page, "monthCalendarDay6").dayState, "future")
        verify(findChild(page, "monthCalendarDay3").Accessible.name.indexOf("learning day completed") >= 0)
        verify(findChild(page, "monthCalendarDay5").Accessible.name.indexOf("today, not yet completed") >= 0)
        compare(findChild(page, "homeStreakAction").text,
                "Your first completed learning day will appear here.")
    }

    function test_calendarHandlesLeapMonthAndCompletedToday() {
        var page = createHome(768, 1024,
                              stateAt("2028-02-29", 1, ["2028-02-29"]))
        page.calendarFirstDayOfWeek = 1
        var calendar = findChild(page, "homeMonthCalendar")

        compare(calendar.daysInMonth, 29)
        compare(calendar.calendarCells.length, 35)
        compare(findChild(page, "monthCalendarDay29").dayState, "today-completed")
        verify(findChild(page, "monthCalendarDay29").Accessible.name.indexOf("today, learning day completed") >= 0)
        verify(calendar.width > 0)
        verify(calendar.height <= 210)
    }

    function test_calendarMonthLengthsAndResponsiveGeometry_data() {
        return [
            { tag: "28-day-phone", today: "2027-02-15", days: 28,
              width: 393, height: 852 },
            { tag: "29-day-tablet", today: "2028-02-29", days: 29,
              width: 768, height: 1024 },
            { tag: "30-day-phone", today: "2026-04-15", days: 30,
              width: 360, height: 720 },
            { tag: "31-day-tablet-landscape", today: "2026-05-05", days: 31,
              width: 1024, height: 768 }
        ]
    }

    function test_calendarMonthLengthsAndResponsiveGeometry(data) {
        var page = createHome(data.width, data.height,
                              stateAt(data.today, 0, []))
        page.calendarFirstDayOfWeek = 1
        var calendar = findChild(page, "homeMonthCalendar")

        compare(calendar.daysInMonth, data.days)
        compare(calendar.calendarCells.length % 7, 0)
        verify(calendar.calendarCells.length >= data.days)
        verify(calendar.width > 0)
        verify(calendar.width <= findChild(page, "homeStreakCard").width)
        verify(calendar.height <= 210)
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

    function test_integratedDogTrackAcrossRequiredRows_data() {
        return [
            { tag: "zero", today: "2026-05-05", streak: 0,
              completedToday: false, segments: 0, connectors: 0,
              tailCount: 0, faceCount: 0 },
            { tag: "one", today: "2026-05-05", streak: 1,
              completedToday: true, segments: 1, connectors: 0,
              tailCount: 1, faceCount: 1 },
            { tag: "dates-nine-through-twelve", today: "2026-11-12", streak: 4,
              completedToday: true, segments: 1, connectors: 0,
              tailCount: 1, faceCount: 1 },
            { tag: "two-rows", today: "2026-05-12", streak: 8,
              completedToday: true, segments: 2, connectors: 1,
              tailCount: 1, faceCount: 1 },
            { tag: "three-rows", today: "2026-05-20", streak: 15,
              completedToday: true, segments: 3, connectors: 2,
              tailCount: 1, faceCount: 1 },
            { tag: "all-six-rows", today: "2026-08-31", streak: 31,
              completedToday: true, segments: 6, connectors: 5,
              tailCount: 1, faceCount: 1 }
        ]
    }

    function test_integratedDogTrackAcrossRequiredRows(data) {
        var state = data.streak > 0
                ? consecutiveState(data.today, data.streak,
                                   data.completedToday, [])
                : stateAt(data.today, 0, ["2026-05-01"])
        var page = createHome(393, 852, state)
        page.calendarFirstDayOfWeek = 1
        var calendar = findChild(page, "homeMonthCalendar")

        compare(findChild(page, "homeStreakCount").text, data.streak + " day streak")
        compare(calendar.streakSegments.length, data.segments)
        compare(calendar.connectorCount, data.connectors)
        compare(calendar.tailCount, data.tailCount)
        compare(calendar.faceCount, data.faceCount)
        compare(findChild(page, "monthCalendarDogTail").visible,
                data.tailCount === 1)
        compare(findChild(page, "monthCalendarDogFace").visible,
                data.faceCount === 1)

        var representedDays = 0
        for (var rowIndex = 0; rowIndex < calendar.streakSegments.length;
             ++rowIndex) {
            var segment = calendar.streakSegments[rowIndex]
            representedDays += segment.dayCount
            var segmentItem = findChild(page,
                                        "monthCalendarStreakSegment" + rowIndex)
            verify(segmentItem.width >= calendar.dayCircleDiameter)
            compare(segmentItem.z, 0)
        }
        compare(representedDays, calendar.visibleStreakDateCount)
        compare(calendar.streakSegments.length > 0
                ? calendar.streakSegments.length - 1 : 0,
                calendar.connectorCount)
    }

    function test_fixedCircleAndDogGeometryAtSupportedWidths_data() {
        return [
            { tag: "narrow-phone", width: 320, height: 700 },
            { tag: "phone", width: 393, height: 852 },
            { tag: "tablet-portrait", width: 768, height: 1024 },
            { tag: "tablet-landscape", width: 1024, height: 768 }
        ]
    }

    function test_fixedCircleAndDogGeometryAtSupportedWidths(data) {
        var page = createHome(data.width, data.height,
                              consecutiveState("2026-08-31", 31, true, []))
        page.calendarFirstDayOfWeek = 1
        var calendar = findChild(page, "homeMonthCalendar")
        var grid = findChild(page, "monthCalendarDateGrid")
        var face = findChild(page, "monthCalendarDogFace")
        var tail = findChild(page, "monthCalendarDogTail")

        verify(calendar.dayCircleDiameter >= 30)
        verify(calendar.dayCircleDiameter <= 34)
        verify(calendar.calendarGridWidth <= 420)
        verify(calendar.calendarGridWidth <= calendar.width)
        verify(calendar.height <= 220)
        compare(calendar.dayRowCount, 6)
        compare(calendar.streakSegments.length, 6)
        compare(calendar.connectorCount, 5)
        for (var day = 1; day <= 31; ++day) {
            var dayItem = findChild(page, "monthCalendarDay" + day)
            compare(dayItem.circleDiameter, calendar.dayCircleDiameter)
            compare(dayItem.width, calendar.calendarColumnWidth)
            verify(dayItem.z > findChild(page,
                                         "monthCalendarStreakSegment0").z)
        }
        verify(face.visible)
        verify(tail.visible)
        verify(face.x >= 0)
        verify(face.x + face.width <= grid.width + 0.5)
        verify(tail.x >= 0)
        verify(tail.x + tail.width <= grid.width + 0.5)
        verify(face.Accessible.ignored)
        verify(tail.Accessible.ignored)
    }

    function test_streakBeginningBeforeMonthHidesTailAndKeepsOneFace() {
        var page = createHome(393, 852,
                              consecutiveState("2026-05-05", 10, true,
                                               ["2026-05-01"]))
        page.calendarFirstDayOfWeek = 1
        var calendar = findChild(page, "homeMonthCalendar")

        verify(calendar.streakBeginsBeforeVisibleMonth)
        compare(calendar.visibleStreakDateCount, 5)
        compare(calendar.tailCount, 0)
        compare(calendar.faceCount, 1)
        verify(!findChild(page, "monthCalendarDogTail").visible)
        verify(findChild(page, "monthCalendarDogFace").visible)
    }

    function test_historicalCompletionDoesNotExtendCurrentDog() {
        var page = createHome(393, 852,
                              consecutiveState("2026-05-05", 3, true,
                                               ["2026-05-01"]))
        page.calendarFirstDayOfWeek = 1
        var calendar = findChild(page, "homeMonthCalendar")

        compare(findChild(page, "monthCalendarDay1").dayState, "completed")
        verify(!findChild(page, "monthCalendarDay1").inCurrentStreak)
        verify(findChild(page, "monthCalendarDay3").inCurrentStreak)
        verify(findChild(page, "monthCalendarDay5").inCurrentStreak)
        compare(calendar.visibleStreakDateCount, 3)
        compare(calendar.streakSegments.length, 2)
    }

    function test_atRiskStreakUsesYesterdayAndMonthBoundaryStaysTruthful() {
        var atRiskPage = createHome(393, 852,
                                    consecutiveState("2026-05-05", 1, false, []))
        atRiskPage.calendarFirstDayOfWeek = 1
        var atRiskCalendar = findChild(atRiskPage, "homeMonthCalendar")
        verify(findChild(atRiskPage, "monthCalendarDay4").inCurrentStreak)
        verify(!findChild(atRiskPage, "monthCalendarDay5").inCurrentStreak)
        compare(atRiskCalendar.visibleStreakDateCount, 1)

        var boundaryPage = createHome(393, 852,
                                      consecutiveState("2026-06-01", 4, false, []))
        boundaryPage.calendarFirstDayOfWeek = 1
        var boundaryCalendar = findChild(boundaryPage, "homeMonthCalendar")
        compare(boundaryCalendar.visibleStreakDateCount, 0)
        compare(boundaryCalendar.tailCount, 0)
        compare(boundaryCalendar.faceCount, 0)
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
        compare(page.manualSyncMinimumDurationMs, 2500)
        verify(sync.x > profile.x)
        verify(sync.x + sync.width <= card.x + card.width + 1)
        compare(findChild(page, "homeGreeting").Accessible.name,
                "Hi, Nikyta Learner")

        mouseClick(profile, profile.width / 2, profile.height / 2)
        compare(profileCalls, 1)
    }

    function test_manualSyncUsesExistingActionOnceAndDisablesWhileBusy() {
        var page = createHome(393, 852, stateFor(1, false), 80)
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

    function test_fastManualSyncKeepsMinimumAnimationThenStops() {
        var page = createHome(393, 852, stateFor(1, false), 80)
        var sync = findChild(page, "homeSyncAction")
        var rotation = findChild(page, "homeSyncRotation")

        compare(page.manualSyncMinimumDurationMs, 80)
        mouseClick(sync, sync.width / 2, sync.height / 2)
        tryVerify(function() { return rotation.running })

        appStateManager.syncStatus = "Your changes are synchronized."
        appStateManager.syncBusy = false
        verify(rotation.running)
        verify(!sync.enabled)
        wait(35)
        verify(rotation.running)
        tryVerify(function() { return !rotation.running })
        verify(sync.enabled)
    }

    function test_slowManualSyncContinuesPastMinimumUntilSuccess() {
        var page = createHome(393, 852, stateFor(1, false), 40)
        var sync = findChild(page, "homeSyncAction")
        var rotation = findChild(page, "homeSyncRotation")

        mouseClick(sync, sync.width / 2, sync.height / 2)
        tryVerify(function() { return rotation.running })
        wait(70)
        verify(rotation.running)
        verify(!sync.enabled)

        appStateManager.syncStatus = "Your changes are synchronized."
        appStateManager.syncBusy = false
        tryVerify(function() { return !rotation.running })
        verify(sync.enabled)
    }

    function test_earlyFailureShowsStationaryMarkWhileArrowsFinishMinimum() {
        var page = createHome(393, 852, stateFor(1, false), 80)
        var sync = findChild(page, "homeSyncAction")
        var icon = findChild(page, "homeSyncIcon")
        var errorMark = findChild(page, "homeSyncErrorMark")
        var rotation = findChild(page, "homeSyncRotation")

        mouseClick(sync, sync.width / 2, sync.height / 2)
        tryVerify(function() { return rotation.running })

        appStateManager.syncError = "Network unavailable"
        appStateManager.syncBusy = false
        tryVerify(function() { return errorMark.visible })
        verify(rotation.running)
        compare(errorMark.rotation, 0)
        verify(String(icon.source).indexOf("assets/icons/sync-refresh-idle.svg") >= 0)
        verify(String(errorMark.source).indexOf("assets/icons/red-exclamation-mark.svg") >= 0)
        tryVerify(function() { return !rotation.running })
        compare(icon.rotation, 0)
        compare(errorMark.rotation, 0)
        verify(errorMark.visible)
        compare(sync.Accessible.name, "Retry synchronization")
    }

    function test_lateFailureStopsArrowsAndKeepsStationaryMark() {
        var page = createHome(393, 852, stateFor(1, false), 40)
        var sync = findChild(page, "homeSyncAction")
        var errorMark = findChild(page, "homeSyncErrorMark")
        var rotation = findChild(page, "homeSyncRotation")

        mouseClick(sync, sync.width / 2, sync.height / 2)
        wait(70)
        verify(rotation.running)

        appStateManager.syncError = "Network unavailable"
        appStateManager.syncBusy = false
        tryVerify(function() { return !rotation.running })
        verify(errorMark.visible)
        compare(errorMark.rotation, 0)
        verify(sync.enabled)
    }

    function test_retryStartsNewCycleAndRecoveryClearsErrorWithoutAnimation() {
        appStateManager.syncError = "Network unavailable"
        var page = createHome(393, 852, stateFor(1, false), 50)
        var sync = findChild(page, "homeSyncAction")
        var errorMark = findChild(page, "homeSyncErrorMark")
        var rotation = findChild(page, "homeSyncRotation")

        verify(errorMark.visible)
        verify(!rotation.running)
        mouseClick(sync, sync.width / 2, sync.height / 2)
        compare(manualSyncCalls, 1)
        tryVerify(function() { return rotation.running })

        appStateManager.syncError = ""
        appStateManager.syncStatus = "Your changes are synchronized."
        appStateManager.syncBusy = false
        tryVerify(function() { return !errorMark.visible })
        tryVerify(function() { return !rotation.running })
        wait(20)
        verify(!rotation.running)
        compare(manualSyncCalls, 1)
    }

    function test_syncFailureRemainsActionableAndProtectsLocalDataCopy() {
        appStateManager.syncError = "Network unavailable"
        var page = createHome(1024, 768, stateFor(1, false))
        var sync = findChild(page, "homeSyncAction")
        var icon = findChild(page, "homeSyncIcon")
        var errorMark = findChild(page, "homeSyncErrorMark")
        var rotation = findChild(page, "homeSyncRotation")

        verify(sync.enabled)
        compare(sync.Accessible.name, "Retry synchronization")
        verify(String(icon.source).indexOf("assets/icons/sync-refresh-idle.svg") >= 0)
        verify(String(errorMark.source).indexOf("assets/icons/red-exclamation-mark.svg") >= 0)
        verify(errorMark.visible)
        compare(errorMark.rotation, 0)
        verify(!rotation.running)
        verify(sync.Accessible.description.indexOf("Network unavailable") >= 0)
        verify(sync.Accessible.description.indexOf("remains on this device") >= 0)
        verify(findChild(page, "homeStorageStatus").text.indexOf("safe on this device") >= 0)

        appStateManager.syncError = ""
        appStateManager.syncStatus = "Your changes are synchronized."
        tryVerify(function() {
            return !errorMark.visible
        })
        compare(sync.Accessible.name, "Synchronize now")
        verify(!rotation.running)
    }

    function test_sessionTransitionAndTeardownCancelVisualCycle() {
        var page = createHome(393, 852, stateFor(1, false), 60)
        var sync = findChild(page, "homeSyncAction")
        var rotation = findChild(page, "homeSyncRotation")
        var timer = findChild(page, "homeManualSyncMinimumTimer")

        mouseClick(sync, sync.width / 2, sync.height / 2)
        tryVerify(function() { return rotation.running })
        verify(timer.running)

        appStateManager.authState = "reauthentication_required"
        tryVerify(function() { return !rotation.running })
        verify(!timer.running)
        verify(!page.homeManualSyncActive)

        appStateManager.authState = "authenticated_session"
        appStateManager.syncBusy = false
        mouseClick(sync, sync.width / 2, sync.height / 2)
        tryVerify(function() { return timer.running })
        page.destroy()
        wait(90)
    }

    function test_offlineCopyDoesNotImplyLocalFailure() {
        appStateManager.syncError = "Network unavailable"
        var page = createHome(393, 852, stateFor(1, false))
        var status = findChild(page, "homeStorageStatus").text

        verify(status.indexOf("safe on this device") >= 0)
        verify(status.indexOf("retry") >= 0)
        verify(status.indexOf("lost") < 0)
    }

    function test_rolloverResetsMissedStreakWithoutRestartAndPreservesHistory() {
        var page = createHome(393, 852,
                              stateAt("2026-05-04", 1, ["2026-05-03", "2026-05-01"]))
        compare(page.currentStreak, 1)
        compare(findChild(page, "homeStreakEyebrow").text, "KEEP SHOWING UP")

        appStateManager.injectedStreakState =
                stateAt("2026-05-05", 0, ["2026-05-03", "2026-05-01"])
        page.minimumRolloverDelayMs = 10
        page.rolloverDelayProvider = function(now) { return 35 }
        page.scheduleLocalDateRollover()

        tryCompare(page, "currentStreak", 0, 500)
        compare(findChild(page, "homeStreakCount").text, "0 day streak")
        compare(findChild(page, "homeMonthCalendar").faceCount, 0)
        compare(findChild(page, "homeMonthCalendar").tailCount, 0)
        compare(findChild(page, "monthCalendarDay1").dayState, "completed")
        compare(findChild(page, "monthCalendarDay3").dayState, "completed")
        compare(findChild(page, "monthCalendarDay5").dayState, "today-incomplete")

        appStateManager.injectedStreakState =
                stateAt("2026-05-05", 1,
                        ["2026-05-05", "2026-05-03", "2026-05-01"])
        appStateManager.quizStateChanged()
        tryCompare(page, "currentStreak", 1)
        compare(findChild(page, "monthCalendarDay5").dayState, "today-completed")
        compare(findChild(page, "monthCalendarDay3").dayState, "completed")
    }

    function test_resumeRefreshesStreakFromCanonicalRepositoryState() {
        var page = createHome(393, 852,
                              stateAt("2026-12-31", 2,
                                      ["2026-12-31", "2026-12-30"]))
        compare(page.currentStreak, 2)

        appStateManager.injectedStreakState = stateAt("2027-01-02", 0,
                                                       ["2026-12-31", "2026-12-30"])
        appStateManager.applicationActivityChanged(true)
        tryCompare(page, "currentStreak", 0)
        compare(findChild(page, "homeMonthCalendar").calendarYear, 2027)
        compare(findChild(page, "homeMonthCalendar").calendarMonth, 1)
        compare(findChild(page, "monthCalendarDay2").dayState, "today-incomplete")
    }

}
