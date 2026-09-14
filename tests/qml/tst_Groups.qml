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
        property var saved: []
        property string destination: ""
        property bool succeed: true
        signal groupsChanged()
        function availableGroups() { lastError = loadError; return stored }
        function createGroup(name, color, icon) { saved = [name, color, icon]; return succeed ? "new" : "" }
        function updateGroup(id, name, color, icon) { saved = [id, name, color, icon]; return succeed }
        function deleteGroup(id) { saved = [id]; return succeed }
        function goGroupEditPage(id) { destination = id || "create" }
        function goGroupsPage() { destination = "groups" }
    }
    Component { id: listComponent; DLGroupsList { width: tests.width - 40 } }
    Component { id: editorComponent; DLGroupEditor { width: tests.width - 40 } }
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
        appStateManager.saved = []
        appStateManager.destination = ""
        appStateManager.lastError = ""
        appStateManager.loadError = ""
        appStateManager.succeed = true
    }
    function group(id, name) { return {id: id, name: name, color_hex: "#80b208", icon_key: "travel", word_count: 3} }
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
        verify(!findChild(list, "pendingAddWord").enabled)
        mouseClick(findChild(list, "editGroupAction"))
        compare(appStateManager.destination, "1")
        appStateManager.stored = []
        appStateManager.groupsChanged()
        tryCompare(list, "loading", false)
        verify(findChild(list, "emptyGroups").visible)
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
