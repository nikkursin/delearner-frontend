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
        signal groupsChanged()
        signal wordsChanged()

        function availableGroups() {
            return [{ id: "daily", name: "Daily", color_hex: "#80b208", icon_key: "travel" },
                    { id: "travel", name: "Travel", color_hex: "#80b208", icon_key: "travel" }]
        }

        function loadWords(sortMode, groupId) {
            return [{
                id: "w1", german_word: "Donaudampfschifffahrtsgesellschaft",
                native_translation: "Danube Steamship Company", part_of_speech: "noun",
                article: "die", group_ids: ["daily"], success_percent: 67, learning_state: "learning"
            }]
        }

        function quizHomeData() {
            return { counts: { learning: 1 }, words: loadWords("", ""), modes: [] }
        }

        function clearQuizScore(wordId) {
            clearedWord = wordId
            return true
        }
    }

    Component { id: wordsPage; DLWordsPage {} }
    Component { id: quizPage; DLQuizHomePage {} }
    Component { id: groupPage; DLGroupDetailsPage { groupId: "daily" } }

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

        var rowName = { words: "wordRow_w1", quiz: "quizWord_w1", group: "groupWord_w1" }[surface]
        tryVerify(() => findChild(page, rowName) !== null)
        var row = findChild(page, rowName)
        var flickable = findChild(page, "pageFlickable")
        tryVerify(() => row.width > 0 && row.height > 0 && flickable.height > 0)
        // Scroll the Quiz words above the bottom navigation before dragging.
        if (row.mapToItem(flickable, 0, row.height).y > flickable.height)
            flickable.contentY = flickable.contentHeight - flickable.height
        tryVerify(() => row.mapToItem(flickable, 0, row.height).y <= flickable.height)
        return { page: page, row: row }
    }

    function test_geometry(data) {
        var fixture = showRow(data.surface, data)
        var row = fixture.row
        var expectedPadding = data.surface === "quiz" ? 20 : Math.max(20, (data.width - 640) / 2)
        compare(row.mapToItem(fixture.page, 0, 0).x, expectedPadding + data.left)
        compare(row.width, data.width - 2 * expectedPadding - data.left - data.right)
        compare(row.contentItem.x, 0)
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
        tryCompare(row.swipe, "position", -1)
        compare(row.contentItem.x + row.contentItem.width, row.width - data.strip)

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
        tryCompare(row.swipe, "position", 0)
        compare(row.contentItem.x, 0)
    }
}
