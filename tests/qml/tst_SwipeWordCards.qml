pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Controls
import QtTest
import "../../qml/Views"

TestCase {
    id: tests
    name: "SwipeWordCards"
    when: windowShown
    width: 900
    height: 852
    visible: true

    QtObject {
        id: appStateManager
        property string lastError: ""
        property string clearedWord: ""
        property string openedWord: ""
        property bool includeSecondWord: false
        property bool includeFirstWord: true
        property int extraWordCount: 0
        signal groupsChanged()
        signal wordsChanged()

        function availableGroups() {
            return [{ id: "daily", name: "Daily", color_hex: "#80b208", icon_key: "travel" },
                    { id: "travel", name: "Travel", color_hex: "#80b208", icon_key: "travel" }]
        }

        function loadWords(sortMode, groupId) {
            var words = []
            if (includeFirstWord) {
                words.push({
                    id: "w1", german_word: "Donaudampfschifffahrtsgesellschaft",
                    native_translation: "Danube Steamship Company", part_of_speech: "noun",
                    article: "die", group_ids: ["daily"], success_percent: 67, learning_state: "learning"
                })
            }
            if (includeSecondWord) {
                words.push({
                    id: "w2", german_word: "Bahnhof", native_translation: "Train station",
                    part_of_speech: "noun", article: "der", group_ids: ["daily"],
                    success_percent: 67, learning_state: "learning"
                })
            }
            for (var index = 0; index < extraWordCount; ++index) {
                words.push({
                    id: "extra" + index, german_word: "Lernen", native_translation: "To learn",
                    part_of_speech: "verb", article: "", group_ids: ["daily"], learning_state: "learning"
                })
            }
            return words
        }

        function quizHomeData() {
            return { counts: { learning: 1 }, words: loadWords("", ""), modes: [] }
        }

        function clearQuizScore(wordId) {
            clearedWord = wordId
            return true
        }

        function openWordDetails(wordId) { openedWord = wordId }
    }

    Component { id: wordsPage; DLWordsPage {} }
    Component { id: quizPage; DLQuizHomePage {} }
    Component { id: groupPage; DLGroupDetailsPage { groupId: "daily" } }

    function init() {
        appStateManager.includeFirstWord = true
        appStateManager.includeSecondWord = false
        appStateManager.extraWordCount = 0
        appStateManager.clearedWord = ""
        appStateManager.openedWord = ""
    }

    function viewportData() {
        return [
            { tag: "narrow", width: 320, left: 0, right: 0 },
            { tag: "phone", width: 393, left: 0, right: 0 },
            { tag: "wide", width: 900, left: 44, right: 32 }
        ]
    }

    function test_geometry_data() {
        var data = []
        for (const surface of ["words", "quiz", "group"]) {
            for (const viewport of viewportData()) {
                viewport.surface = surface
                viewport.tag = surface + "-" + viewport.tag
                data.push(viewport)
            }
        }
        return data
    }

    function showRow(surface, viewport) {
        var page = createTemporaryObject(
            { words: wordsPage, quiz: quizPage, group: groupPage }[surface], tests, {
                width: viewport.width,
                height: tests.height,
                safeAreaInsetsOverride: { top: 59, bottom: 34, left: viewport.left, right: viewport.right }
            })
        verify(page !== null)

        var prefix = { words: "wordRow_", quiz: "quizWord_", group: "groupWord_" }[surface]
        var rowName = prefix + "w1"
        tryVerify(() => findChild(page, rowName) !== null)
        var row = findChild(page, rowName)
        tryVerify(() => row.width > 0 && row.height > 0)
        var lastRow = row
        if (appStateManager.includeSecondWord) {
            tryVerify(() => findChild(page, prefix + "w2") !== null)
            lastRow = findChild(page, prefix + "w2")
        }
        scrollToRow(page, lastRow)
        return { page: page, row: row, secondRow: lastRow, prefix: prefix }
    }

    function scrollToRow(page, row) {
        var flickable = findChild(page, "pageFlickable")
        tryVerify(() => flickable.height > 0 && row.height > 0)
        // Scroll the Quiz words above the bottom navigation before dragging.
        var top = row.mapToItem(flickable.contentItem, 0, 0).y
        flickable.contentY = Math.max(0, Math.min(top, flickable.contentHeight - flickable.height))
        tryVerify(() => row.mapToItem(flickable, 0, 0).y >= 0
                    && row.mapToItem(flickable, 0, row.height).y <= flickable.height)
    }

    function test_geometry(data) {
        var fixture = showRow(data.surface, data)
        var row = fixture.row
        var expectedPadding = data.surface === "quiz" ? 20 : Math.max(20, (data.width - 640) / 2)
        compare(row.mapToItem(fixture.page, 0, 0).x, expectedPadding + data.left)
        compare(row.width, data.width - 2 * expectedPadding - data.left - data.right)
        compare(row.contentItem.mapToItem(row, 0, 0).x, 0)
        compare(row.contentItem.width, row.width)
    }

    function test_actions_data() {
        return [
            { tag: "delete", surface: "words", strip: 64, action: "deleteWord_w1",
              labelPrefix: "Delete ", labelSuffix: "", dialog: "deleteWordDialog" },
            { tag: "clear-score", surface: "quiz", strip: 88, action: "clearScore_w1",
              labelPrefix: "Clear score for ", labelSuffix: "", dialog: "" },
            { tag: "move", surface: "group", strip: 116, action: "moveWord_w1",
              labelPrefix: "Move ", labelSuffix: " to another group", dialog: "moveToGroupSheet" },
            { tag: "remove", surface: "group", strip: 116, action: "removeWord_w1",
              labelPrefix: "Remove ", labelSuffix: " from group", dialog: "removeFromGroupSheet" }
        ]
    }

    function test_actions(data) {
        var fixture = showRow(data.surface, viewportData()[1])
        var row = fixture.row
        mouseDrag(row, row.width / 2, row.height / 2, -data.strip - 10, 0, Qt.LeftButton)
        tryCompare(row, "swipeOffset", -data.strip)
        compare(row.contentItem.mapToItem(row, row.contentItem.width, 0).x, row.width - data.strip)

        var action = findChild(row, data.action)
        verify(action !== null)
        var actionStart = action.mapToItem(row, 0, 0).x
        verify(actionStart >= row.width - data.strip)
        verify(actionStart + action.width <= row.width)
        compare(action.Accessible.name, data.labelPrefix + row.modelData.german_word + data.labelSuffix)
        mouseClick(action)
        if (data.dialog)
            tryCompare(findChild(fixture.page, data.dialog), "opened", true)
        else
            compare(appStateManager.clearedWord, row.modelData.id)
        tryCompare(row, "swipeOffset", 0)
        compare(row.contentItem.mapToItem(row, 0, 0).x, 0)
    }

    function swipeSurfaces() {
        return [
            { tag: "words", surface: "words", strip: 64, actionPrefix: "deleteWord_" },
            { tag: "quiz", surface: "quiz", strip: 88, actionPrefix: "clearScore_" },
            { tag: "group", surface: "group", strip: 116, actionPrefix: "moveWord_" }
        ]
    }

    function test_handoff_data() { return swipeSurfaces() }

    function test_handoff(data) {
        appStateManager.includeSecondWord = true
        var fixture = showRow(data.surface, viewportData()[1])
        var first = fixture.row
        var second = fixture.secondRow
        var gesture = touchEvent(fixture.page)
        dragRow(gesture, first, -data.strip - 10, 0)
        tryCompare(first, "swipeOffset", -data.strip)
        var firstAction = findChild(first, data.actionPrefix + "w1")
        verify(firstAction.enabled && firstAction.visible)

        var x = Math.round(second.width / 2)
        var y = Math.round(second.height / 2)
        var dx = Math.round(data.strip * 0.7)
        gesture.press(0, second, x, y).commit()
        gesture.move(0, second, x - Math.round(dx / 2), y).commit()
        gesture.move(0, second, x - dx, y).commit()
        tryCompare(second, "swipeOffset", -dx)
        compare(first.swipeOffset, 0)
        verifyActionUnavailable(first, firstAction)
        gesture.release(0, second, x - dx, y).commit()

        // Take over the second row while its settle animation is still running.
        dragRow(gesture, first, -data.strip - 10, 0)
        tryCompare(first, "swipeOffset", -data.strip)
        compare(second.swipeOffset, 0)
        verifyActionUnavailable(second, findChild(second, data.actionPrefix + "w2"))
        compare(appStateManager.clearedWord, "")
        compare(appStateManager.openedWord, "")
    }

    function verifyActionUnavailable(row, action) {
        var ancestor = action
        while (ancestor && ancestor !== row)
            ancestor = ancestor.parent
        verify(!ancestor || (!action.visible && !action.enabled))
    }

    function dragRow(gesture, row, dx, dy) {
        var x = Math.round(row.width / 2)
        var y = Math.round(row.height / 2)
        gesture.press(0, row, x, y).commit()
        gesture.move(0, row, x + Math.round(dx / 2), y + Math.round(dy / 2)).commit()
        gesture.move(0, row, x + dx, y + dy).commit()
        gesture.release(0, row, x + dx, y + dy).commit()
    }

    function test_disappearingRow_data() { return swipeSurfaces() }

    function test_disappearingRow(data) {
        appStateManager.includeSecondWord = true
        var fixture = showRow(data.surface, viewportData()[1])
        var gesture = touchEvent(fixture.page)
        dragRow(gesture, fixture.row, -data.strip - 10, 0)
        tryCompare(fixture.row, "swipeOffset", -data.strip)
        if (data.surface === "words") {
            findChild(fixture.page, "wordSearch").forceActiveFocus()
            for (const key of "Bahnhof")
                keyClick(key)
        } else {
            appStateManager.includeFirstWord = false
            appStateManager.wordsChanged()
        }
        tryVerify(() => findChild(fixture.page, fixture.prefix + "w1") === null)
        var remaining = findChild(fixture.page, fixture.prefix + "w2")
        verify(remaining !== null)
        compare(remaining.parent.activeSwipeRow, null)
        compare(remaining.swipeOffset, 0)
        scrollToRow(fixture.page, remaining)
        dragRow(gesture, remaining, -data.strip - 10, 0)
        tryCompare(remaining, "swipeOffset", -data.strip)
        fixture.page.visible = false
        fixture.page.visible = true
        compare(remaining.parent.activeSwipeRow, null)
        compare(remaining.swipeOffset, 0)
    }

    function test_settle_data() { return swipeSurfaces() }

    function test_settle(data) {
        var fixture = showRow(data.surface, viewportData()[1])
        var row = fixture.row
        var gesture = touchEvent(fixture.page)
        var offsets = []
        row.swipeOffsetChanged.connect(() => offsets.push(row.swipeOffset))

        function verifySettle(distance, target) {
            offsets = []
            dragRow(gesture, row, distance, 0)
            var firstSettleFrame = offsets.length - 1
            tryCompare(row, "swipeOffset", target)
            var settlingOffsets = offsets.slice(firstSettleFrame)
            verify(settlingOffsets.length > 2)
            var direction = target === 0 ? 1 : -1
            verify(settlingOffsets.some((offset, index) =>
                index > 0 && direction * (offset - settlingOffsets[index - 1]) < 0))
            verify(settlingOffsets.every(offset => offset >= -data.strip && offset <= 0))
        }

        verifySettle(-Math.round(data.strip * 0.4), 0)
        verifySettle(-Math.round(data.strip * 0.7), -data.strip)
        verifySettle(Math.round(data.strip * 0.7), 0)
        compare(appStateManager.clearedWord, "")
        compare(appStateManager.openedWord, "")
        if (data.surface !== "quiz") {
            var x = Math.round(row.width / 2)
            var y = Math.round(row.height / 2)
            gesture.press(0, row, x, y).commit()
            gesture.release(0, row, x, y).commit()
            compare(appStateManager.openedWord, "w1")
        }
    }

    function test_verticalScroll_data() { return swipeSurfaces() }

    function test_verticalScroll(data) {
        appStateManager.extraWordCount = 12
        var fixture = showRow(data.surface, viewportData()[1])
        var row = fixture.row
        var flickable = findChild(fixture.page, "pageFlickable")
        flickable.contentY = row.mapToItem(flickable.contentItem, 0, 0).y - 100
        var start = flickable.contentY
        verify(start > 15)
        var x = Math.round(row.width / 2)
        var y = Math.round(row.height / 2)
        var point = row.mapToItem(flickable, x, y)
        var gesture = touchEvent(fixture.page)
        gesture.press(0, row, x, y).commit()
        for (const distance of [25, 50, 75, 100]) {
            gesture.move(0, flickable, point.x, point.y + distance).commit()
            wait(20) // Let Qt Quick deliver each move before it coalesces the next one.
        }
        tryVerify(() => flickable.contentY < start - 15)
        gesture.release(0, flickable, point.x, point.y + 100).commit()
        compare(row.swipeOffset, 0)
        compare(appStateManager.openedWord, "")
    }
}
