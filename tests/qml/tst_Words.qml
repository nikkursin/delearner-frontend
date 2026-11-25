pragma ComponentBehavior: Bound

import QtQuick
import QtTest
import "../../qml/Components"

TestCase {
    id: tests
    name: "Words"
    when: windowShown
    width: 393
    height: 852
    visible: true

    QtObject {
        id: appStateManager
        property string lastError: ""
        property string loadError: ""
        property var storedWords: []
        property var storedGroups: []
        property var deleted: []
        property string destination: ""
        property bool deleteSucceeds: true
        signal wordsChanged()
        signal groupsChanged()

        function availableGroups() { return storedGroups }
        function loadWords(sortMode, groupId) {
            lastError = loadError
            var result = storedWords.slice()
            if (sortMode === "az") result.sort((a, b) => a.german_word.localeCompare(b.german_word))
            if (sortMode === "za") result.sort((a, b) => b.german_word.localeCompare(a.german_word))
            return result
        }
        function deleteWord(id) {
            deleted.push(id)
            if (!deleteSucceeds) return false
            storedWords = storedWords.filter(word => word.id !== id)
            wordsChanged()
            return true
        }
        function goAddEditWordPage() { destination = "add" }
        function openWordDetails(id) { destination = "details:" + id }
    }

    Component { id: listComponent; DLWordsList { width: tests.width - 40; manager: appStateManager } }

    function word(id, german, translation, type, groupIds, article) {
        return {
            id: id,
            german_word: german,
            native_translation: translation,
            part_of_speech: type,
            group_ids: groupIds,
            article: article || ""
        }
    }

    function init() {
        appStateManager.lastError = ""
        appStateManager.loadError = ""
        appStateManager.storedWords = []
        appStateManager.storedGroups = []
        appStateManager.deleted = []
        appStateManager.destination = ""
        appStateManager.deleteSucceeds = true
    }

    function test_loadingEmptyAndErrorStates() {
        var list = createTemporaryObject(listComponent, tests)
        verify(list.loading)
        verify(findChild(list, "wordsSkeleton").visible)
        verify(!findChild(list, "emptyWords").visible)
        tryCompare(list, "loading", false)
        verify(list.loaded)
        verify(findChild(list, "emptyWords").visible)

        appStateManager.loadError = "Database unavailable"
        list.reloadWords()
        verify(list.loading)
        verify(!findChild(list, "emptyWords").visible)
        tryCompare(list, "loading", false)
        verify(!list.loaded)
        compare(list.errorMessage, "Database unavailable")
    }

    function test_searchAndMultiSelectFiltersComposeAndClear() {
        appStateManager.storedWords = [
            word("1", "Tisch", "table", "noun", ["g1"], "der"),
            word("2", "gehen", "to go", "verb", ["g2"]),
            word("3", "gut", "good", "adjective", []),
            word("4", "Guten Tag", "good day", "phrase", [])
        ]
        var list = createTemporaryObject(listComponent, tests)
        tryCompare(list, "loading", false)
        compare(list.filteredWords.length, 4)

        list.query = "g"
        compare(list.filteredWords.length, 3)
        list.togglePartOfSpeech("verb")
        list.togglePartOfSpeech("adjective")
        compare(list.filteredWords.length, 2)
        verify(findChild(list, "wordFilter_verb").checked)
        verify(findChild(list, "wordFilter_adjective").checked)

        list.clearCriteria()
        compare(list.query, "")
        compare(list.selectedPartOfSpeech.length, 0)
        compare(list.filteredWords.length, 4)
    }

    function test_filterChipsStayCenteredAndReachBothScrollEdges_data() {
        return [
            { tag: "small", size: 280 },
            { tag: "phone", size: 353 },
            { tag: "tablet", size: 640 }
        ]
    }

    function test_filterChipsStayCenteredAndReachBothScrollEdges(data) {
        appStateManager.storedWords = [word("1", "gehen", "to go", "verb", [])]
        var list = createTemporaryObject(listComponent, tests, { width: data.size })
        tryCompare(list, "loading", false)

        var filters = findChild(list, "wordFilters")
        var firstChip = findChild(list, "wordFilter_noun")
        var firstContent = findChild(list, "wordFilterContent_noun")
        var lastChip = findChild(list, "wordFilter_phrase")
        verify(filters !== null)
        verify(firstChip !== null)
        verify(firstContent !== null)
        verify(lastChip !== null)

        compare(Math.round(firstContent.mapToItem(firstChip, firstContent.width / 2, 0).x),
                Math.round(firstChip.width / 2))
        compare(filters.contentX, 0)
        verify(firstChip.mapToItem(filters, 0, 0).x >= -1)

        if (filters.contentWidth > filters.width) {
            filters.contentX = filters.contentWidth - filters.width
            tryCompare(filters, "moving", false)
            verify(lastChip.mapToItem(filters, lastChip.width, 0).x <= filters.width + 1)
            verify(lastChip.mapToItem(filters, lastChip.width, 0).x >= filters.width - 1)
        } else {
            verify(lastChip.mapToItem(filters, lastChip.width, 0).x <= filters.width + 1)
        }
    }

    function test_sortMultiGroupMetadataAndNavigation() {
        appStateManager.storedGroups = [
            { id: "g1", name: "Home" },
            { id: "g2", name: "Daily" },
            { id: "g3", name: "Travel" },
            { id: "g4", name: "Course" }
        ]
        appStateManager.storedWords = [
            word("2", "Zug", "train", "noun", ["g1", "g2", "g3", "g4"], "der"),
            word("1", "Apfel", "apple", "noun", [])
        ]
        var list = createTemporaryObject(listComponent, tests)
        tryCompare(list, "loading", false)
        compare(list.groupNamesFor(appStateManager.storedWords[0]), ["Home", "Daily", "Travel", "Course"])
        var row = findChild(list, "wordRow_2")
        tryCompare(row, "width", list.width)
        mouseClick(row, 20, 20)
        compare(appStateManager.destination, "details:2")

        list.setSortMode("az")
        tryCompare(list, "loading", false)
        compare(list.filteredWords[0].german_word, "Apfel")

        mouseClick(findChild(list, "newWord"))
        compare(appStateManager.destination, "add")
    }

    function test_swipeDeleteAndFailureState() {
        appStateManager.storedWords = [word("1", "gehen", "to go", "verb", [])]
        var list = createTemporaryObject(listComponent, tests)
        tryCompare(list, "loading", false)
        var row = findChild(list, "wordRow_1")
        tryCompare(row, "width", list.width)
        mouseDrag(row, row.width - 20, row.height / 2, -90, 0, Qt.LeftButton)
        tryVerify(function() { return row.swipe.position < 0 })
        var deleteAction = findChild(list, "deleteWord_1")
        verify(deleteAction.mapToItem(row, 0, 0).x >= row.width - deleteAction.width - 1)
        verify(deleteAction.mapToItem(row, deleteAction.width, 0).x <= row.width + 1)
        mouseClick(deleteAction)
        tryCompare(findChild(list, "deleteWordDialog"), "opened", true)

        appStateManager.deleteSucceeds = false
        appStateManager.lastError = "Delete failed"
        mouseClick(findChild(list, "confirmDeleteWord"))
        compare(list.errorMessage, "Delete failed")
        verify(findChild(list, "deleteWordDialog").opened)

        appStateManager.deleteSucceeds = true
        appStateManager.lastError = ""
        mouseClick(findChild(list, "confirmDeleteWord"))
        tryCompare(findChild(list, "deleteWordDialog"), "opened", false)
        compare(appStateManager.deleted, ["1", "1"])
        tryCompare(list, "loading", false)
        verify(findChild(list, "emptyWords").visible)
    }

    function test_verticalDragDoesNotRevealDelete() {
        appStateManager.storedWords = [word("1", "gehen", "to go", "verb", [])]
        var list = createTemporaryObject(listComponent, tests)
        tryCompare(list, "loading", false)
        var row = findChild(list, "wordRow_1")
        tryCompare(row, "width", list.width)

        mouseDrag(row, row.width / 2, row.height - 8, 2, -56, Qt.LeftButton)

        compare(row.swipe.position, 0)
        compare(appStateManager.deleted.length, 0)
    }

    function test_responsiveRows_data() {
        return [
            { tag: "small", size: 280 },
            { tag: "phone", size: 353 },
            { tag: "tablet", size: 640 }
        ]
    }

    function test_responsiveRows(data) {
        appStateManager.storedGroups = [
            { id: "g1", name: "A very long group name" },
            { id: "g2", name: "Travel" }
        ]
        appStateManager.storedWords = [
            word("1", "A very long German word that must elide", "A very long translation", "noun", ["g1", "g2"], "die")
        ]
        var list = createTemporaryObject(listComponent, tests, { width: data.size })
        tryCompare(list, "loading", false)
        var row = findChild(list, "wordRow_1")
        tryCompare(row, "width", data.size)
        verify(row.mapToItem(list, row.width, 0).x <= list.width + 1)
    }
}
