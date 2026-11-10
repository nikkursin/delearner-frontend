import QtQuick
import QtQuick.Controls
import QtTest
import "../../qml/Components"

TestCase {
    id: tests
    name: "Groups"
    when: windowShown
    width: 393; height: 852; visible: true
    QtObject {
        id: appStateManager
        property string lastError: ""
        property string loadError: ""
        property var stored: []
        property var storedWords: []
        property var saved: []
        property string destination: ""
        property bool succeed: true
        signal groupsChanged()
        signal wordsChanged()
        function availableGroups() { lastError = loadError; return stored }
        function loadWords(sort, groupId) { return storedWords.filter(w => w.group_ids.indexOf(groupId) >= 0) }
        function createGroup(name, color, icon) { saved = [name, color, icon]; return succeed ? "new" : "" }
        function updateGroup(id, name, color, icon) { saved = [id, name, color, icon]; return succeed }
        function deleteGroup(id) { saved = [id]; return succeed }
        function goGroupEditPage(id) { destination = id || "create" }
        function goGroupDetailsPage(id) { destination = "details:" + id }
        function goAddWordForGroup(id) { destination = "add:" + id }
        function goGroupsPage() { destination = "groups" }
        function openWordDetails(id) { destination = "word:" + id }
        function removeWordFromGroup(wordId, groupId) {
            saved = ["remove", wordId, groupId]
            if (!succeed) return false
            for (var i = 0; i < storedWords.length; ++i)
                if (storedWords[i].id === wordId) storedWords[i].group_ids = storedWords[i].group_ids.filter(id => id !== groupId)
            wordsChanged()
            return true
        }
        function addWordToGroup(wordId, groupId) {
            saved = ["add", wordId, groupId]
            if (!succeed) return false
            for (var i = 0; i < storedWords.length; ++i)
                if (storedWords[i].id === wordId && storedWords[i].group_ids.indexOf(groupId) < 0) storedWords[i].group_ids.push(groupId)
            wordsChanged()
            return true
        }
        function moveWordToGroup(wordId, fromId, toId) {
            saved = ["move", wordId, fromId, toId]
            if (!succeed) return false
            for (var i = 0; i < storedWords.length; ++i) {
                if (storedWords[i].id !== wordId) continue
                storedWords[i].group_ids = storedWords[i].group_ids.filter(id => id !== fromId)
                if (storedWords[i].group_ids.indexOf(toId) < 0) storedWords[i].group_ids.push(toId)
            }
            wordsChanged()
            return true
        }
    }
    Component { id: listComponent; DLGroupsList { width: tests.width - 40 } }
    Component { id: editorComponent; DLGroupEditor { width: tests.width - 40 } }
    Component { id: detailsComponent; DLGroupDetails { width: tests.width - 40 } }
    Component {
        id: viewportComponent
        Flickable {
            clip: true
            contentHeight: form.implicitHeight
            DLGroupEditor { id: form; objectName: "form"; width: parent.width }
        }
    }
    function init() {
        appStateManager.stored = []
        appStateManager.storedWords = []
        appStateManager.saved = []
        appStateManager.destination = ""
        appStateManager.lastError = ""
        appStateManager.loadError = ""
        appStateManager.succeed = true
    }
    function group(id, name) { return {id: id, name: name, color_hex: "#80b208", icon_key: "travel", word_count: 3} }
    function word(id, groups) { return {id: id, german_word: "gehen", native_translation: "to go", part_of_speech: "verb", article: "", group_ids: groups} }
    function test_loadingEmptyAndErrorRetry() {
        var list = createTemporaryObject(listComponent, tests)
        verify(list.loading)
        verify(!findChild(list, "emptyGroups").visible)
        tryCompare(list, "loading", false)
        verify(findChild(list, "emptyGroups").visible)
        appStateManager.loadError = "Database unavailable"
        list.reloadGroups()
        verify(!findChild(list, "emptyGroups").visible)
        tryCompare(list, "loading", false)
        verify(!list.loaded)
        verify(!findChild(list, "emptyGroups").visible)
        compare(list.errorMessage, "Database unavailable")
        appStateManager.loadError = ""
        appStateManager.stored = [group("1", "Travel")]
        list.reloadGroups()
        tryCompare(list, "loading", false)
        verify(list.loaded)
        compare(list.groups.length, 1)
    }
    function test_searchRefreshAndActions() {
        appStateManager.stored = [group("1", "Travel"), group("2", "Daily")]
        var list = createTemporaryObject(listComponent, tests)
        tryCompare(list, "loading", false)
        findChild(list, "groupSearch").text = "  TRAV "
        compare(list.filteredGroups.length, 1)
        findChild(list, "groupSearch").text = "missing"
        verify(findChild(list, "noMatchingGroups").visible)
        verify(!findChild(list, "emptyGroups").visible)
        findChild(list, "groupSearch").text = ""
        waitForRendering(list)
        mouseClick(findChild(list, "groupActions_1"))
        var sheet = findChild(list, "groupActionsSheet")
        tryCompare(sheet, "opened", true)
        var addWord = findChild(list, "pendingAddWord")
        verify(addWord.enabled)
        mouseClick(addWord)
        compare(appStateManager.destination, "add:1")
        mouseClick(findChild(list, "groupActions_1"))
        tryCompare(sheet, "opened", true)
        mouseClick(findChild(list, "editGroupAction"))
        compare(appStateManager.destination, "1")
        mouseClick(findChild(list, "groupCard_2"), 12, 12)
        compare(appStateManager.destination, "details:2")
        appStateManager.stored = []
        appStateManager.groupsChanged()
        tryCompare(list, "loading", false)
        verify(findChild(list, "emptyGroups").visible)
    }
    function test_groupDetailsEmptyRemoveUndoAndMove() {
        appStateManager.stored = [group("1", "Daily"), group("2", "Travel")]
        var details = createTemporaryObject(detailsComponent, tests, {groupId: "1"})
        verify(details.loaded)
        verify(findChild(details, "emptyGroupDetails").visible)
        var headerAddWord = findChild(details, "groupDetailsAddWord")
        verify(headerAddWord.enabled)
        compare(headerAddWord.text, "+")
        mouseClick(headerAddWord)
        compare(appStateManager.destination, "add:1")
        appStateManager.destination = ""
        var emptyAddWord = findChild(details, "emptyGroupAddWord")
        verify(emptyAddWord.enabled)
        mouseClick(emptyAddWord)
        compare(appStateManager.destination, "add:1")

        appStateManager.storedWords = [word("w1", ["1"])]
        appStateManager.wordsChanged()
        verify(findChild(details, "groupWords").visible)
        verify(!findChild(details, "emptyGroupDetails").visible)
        compare(findChild(details, "groupDetailsCount").text, "1 saved word")

        details.requestRemove(appStateManager.storedWords[0])
        tryCompare(findChild(details, "removeFromGroupSheet"), "opened", true)
        mouseClick(findChild(details, "confirmGroupRemoval"))
        compare(appStateManager.saved, ["remove", "w1", "1"])
        verify(findChild(details, "groupUndoToast").visible)
        verify(findChild(details, "emptyGroupDetails").visible)
        mouseClick(findChild(details, "undoGroupRemoval"))
        compare(appStateManager.saved, ["add", "w1", "1"])
        verify(!findChild(details, "groupUndoToast").visible)

        details.requestMove(appStateManager.storedWords[0])
        var moveSheet = findChild(details, "moveToGroupSheet")
        tryCompare(moveSheet, "opened", true)
        compare(details.destinations().length, 1)
        details.moveDestinationId = "2"
        verify(findChild(details, "confirmMoveToGroup").enabled)
        mouseClick(findChild(details, "confirmMoveToGroup"))
        compare(appStateManager.saved, ["move", "w1", "1", "2"])
        verify(findChild(details, "emptyGroupDetails").visible)
    }

    function test_groupDetailsSwipeRevealsSafeActions() {
        appStateManager.stored = [group("1", "Daily"), group("2", "Travel")]
        appStateManager.storedWords = [word("w1", ["1"])]
        var details = createTemporaryObject(detailsComponent, tests, {groupId: "1"})
        var row = findChild(details, "groupWord_w1")
        verify(row !== null)
        mouseDrag(row, row.width - 20, row.height / 2, -100, 0, Qt.LeftButton)
        tryVerify(function() { return row.swipe.position < 0 })
        var moveAction = findChild(details, "moveWord_w1")
        var removeAction = findChild(details, "removeWord_w1")
        verify(moveAction.mapToItem(row, 0, 0).x >= row.width - moveAction.width - removeAction.width - 1)
        verify(removeAction.mapToItem(row, removeAction.width, 0).x <= row.width + 1)
    }
    function test_groupDetailsVerticalDragDoesNotRevealActions() {
        appStateManager.stored = [group("1", "Daily"), group("2", "Travel")]
        appStateManager.storedWords = [word("w1", ["1"])]
        var details = createTemporaryObject(detailsComponent, tests, {groupId: "1"})
        var row = findChild(details, "groupWord_w1")

        mouseDrag(row, row.width / 2, row.height - 8, 2, -56, Qt.LeftButton)

        compare(row.swipe.position, 0)
        compare(appStateManager.saved, [])
    }
    function test_groupDetailsMembershipActionsPreserveOtherGroups() {
        appStateManager.stored = [group("1", "Daily"), group("2", "Travel"), group("3", "Home")]
        appStateManager.storedWords = [word("w1", ["1", "2", "3"])]
        var details = createTemporaryObject(detailsComponent, tests, {groupId: "1"})

        details.requestRemove(appStateManager.storedWords[0])
        details.confirmRemove()
        compare(appStateManager.storedWords[0].group_ids, ["2", "3"])

        details.undoRemove()
        compare(appStateManager.storedWords[0].group_ids.sort(), ["1", "2", "3"])

        details.requestMove(appStateManager.storedWords[0])
        details.moveDestinationId = "2"
        details.confirmMove()
        compare(appStateManager.storedWords[0].group_ids.sort(), ["2", "3"])
        compare(appStateManager.storedWords.length, 1)
    }
    function test_groupDetailsResponsiveHeaderAndRows_data() {
        return [{tag: "small", size: 280}, {tag: "phone", size: 353}, {tag: "tablet", size: 640}]
    }
    function test_groupDetailsResponsiveHeaderAndRows(data) {
        appStateManager.stored = [group("1", "A very long group name ".repeat(8)), group("2", "Travel")]
        appStateManager.storedWords = [word("w1", ["1"])]
        var details = createTemporaryObject(detailsComponent, tests, {
            groupId: "1",
            width: data.size,
            horizontalOverflowPadding: 20
        })
        var shape = findChild(details, "groupDetailsHeaderShape")
        var addButton = findChild(details, "groupDetailsAddWord")
        var row = findChild(details, "groupWord_w1")

        compare(shape.width, data.size + 40)
        verify(addButton.mapToItem(details, addButton.width, 0).x <= details.width + 1)
        compare(row.width, data.size)
    }
    function test_createValidationAndFailure() {
        var editor = createTemporaryObject(editorComponent, tests)
        verify(!findChild(editor, "saveGroup").enabled)
        editor.saveGroup()
        compare(editor.errorMessage, "Group name is required.")
        findChild(editor, "groupName").text = " Travel "
        mouseClick(findChild(editor, "icon_travel"))
        editor.selectedColor = "#dd1800"
        appStateManager.succeed = false
        appStateManager.lastError = "Cannot write"
        editor.saveGroup()
        compare(editor.errorMessage, "Cannot write")
        compare(appStateManager.destination, "")
        appStateManager.succeed = true
        editor.saveGroup()
        compare(appStateManager.saved, ["Travel", "#dd1800", "travel"])
        compare(appStateManager.destination, "groups")
    }
    function test_editRetainsUnknownIconAndColor() {
        var stored = group("1", "Name")
        stored.icon_key = "future-icon"
        stored.color_hex = "#123456"
        appStateManager.stored = [stored]
        var editor = createTemporaryObject(editorComponent, tests, {groupId: "1"})
        verify(editor.loaded)
        editor.saveGroup()
        compare(appStateManager.saved, ["1", "Name", "#123456", "future-icon"])
    }
    function test_missingGroupDoesNotCreate() {
        var editor = createTemporaryObject(editorComponent, tests, {groupId: "missing"})
        verify(!editor.loaded)
        verify(!findChild(editor, "saveGroup").enabled)
        editor.saveGroup()
        compare(appStateManager.saved, [])
    }
    function test_deleteFailureKeepsEditorAndConfirmation() {
        appStateManager.stored = [group("1", "Travel")]
        var editor = createTemporaryObject(editorComponent, tests, {groupId: "1"})
        mouseClick(findChild(editor, "deleteGroup"))
        var dialog = findChild(editor, "deleteGroupDialog")
        tryCompare(dialog, "opened", true)
        appStateManager.succeed = false
        editor.deleteGroup()
        compare(appStateManager.destination, "")
        verify(dialog.opened)
        appStateManager.succeed = true
        editor.deleteGroup()
        compare(appStateManager.saved, ["1"])
        compare(appStateManager.destination, "groups")
    }
    function test_responsive_data() { return [{tag: "small", size: 280}, {tag: "phone", size: 353}, {tag: "tablet", size: 640}] }
    function test_responsive(data) {
        appStateManager.stored = [group("1", "A very long group name ".repeat(12))]
        var list = createTemporaryObject(listComponent, tests, {width: data.size})
        tryCompare(list, "loading", false)
        var card = findChild(list, "groupCard_1")
        tryCompare(card, "width", data.size)
        var action = findChild(list, "groupActions_1")
        verify(action.mapToItem(card, action.width, 0).x <= card.width)
        var view = createTemporaryObject(viewportComponent, tests, {width: data.size, height: 300})
        var form = findChild(view, "form")
        tryVerify(() => view.contentHeight > view.height)
        view.contentY = view.contentHeight - view.height
        var save = findChild(form, "saveGroup")
        verify(save.mapToItem(view, 0, save.height).y <= view.height + 1)
        verify(save.width <= view.width)
    }
}
