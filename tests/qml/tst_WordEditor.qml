import QtQuick
import QtTest
import "../../qml/Components"

TestCase {
    id: tests
    name: "WordEditor"
    when: windowShown
    width: 393
    height: 852
    visible: true
    QtObject {
        id: appStateManager
        property string lastError: ""
        property var stored: ({})
        property var saved: ({})
        property bool fail: false
        property string destination: ""
        property bool notice: false
        property string deleted: ""
        function openWordDetails(id, changesSaved) { destination = id; notice = !!changesSaved }
        function deleteWord(id) { if (fail) return false; deleted = id; return true }
        function availableGroups() { return [1,2,3,4,5].map(n => ({id: String(n), name: "Group " + n})) }
        function wordById(id) { return stored }
        function updateWord(id, payload) { if (fail) return false; saved = payload; return true }
        function createWord(payload) { saved = payload; return "new" }
        function goWordsPage() { destination = "words" }
    }
    Component { id: editor; DLWordEditor { width: tests.width - 40 } }
    Component {
        id: viewport
        Flickable {
            clip: true
            contentHeight: form.implicitHeight
            DLWordEditor { id: form; objectName: "form"; width: parent.width }
        }
    }
    Component { id: selector; DLGroupSelector {} }
    function field(page, name) { return findChild(page, name) }
    function init() {
        appStateManager.fail = false
        appStateManager.destination = ""
        appStateManager.notice = false
        appStateManager.deleted = ""
        appStateManager.saved = ({})
    }
    function test_saveFailureCancelAndDelete() {
        appStateManager.stored = {id: "word", german_word: "Tisch", native_translation: "table", part_of_speech: "noun", article: "der", group_ids: ["1", "2"]}
        var page = createTemporaryObject(editor, tests, {editMode: true, wordId: "word"})
        appStateManager.fail = true
        page.saveWord()
        compare(appStateManager.destination, "")
        verify(!appStateManager.notice)
        verify(page.errorMessage.length > 0)
        appStateManager.fail = false
        page.saveWord()
        compare(appStateManager.destination, "word")
        verify(appStateManager.notice)
        page.cancel()
        verify(!appStateManager.notice)
        var dialog = field(page, "deleteWordDialog")
        field(page, "deleteWordButton").clicked()
        verify(dialog.opened)
        dialog.reject()
        compare(appStateManager.deleted, "")
        page.selectedGroupIds = ["2"]
        compare(appStateManager.deleted, "")
        appStateManager.fail = true
        page.deleteWord()
        compare(appStateManager.deleted, "")
        appStateManager.fail = false
        dialog.open()
        dialog.accept()
        compare(appStateManager.deleted, "word")
        compare(appStateManager.destination, "words")
    }
    function test_groupSelection() {
        var popup = createTemporaryObject(selector, tests, {groups: appStateManager.availableGroups()})
        popup.openSelection(["1"])
        popup.toggle("2"); popup.toggle("3"); popup.toggle("4"); popup.toggle("5")
        compare(popup.draftIds, ["1", "2", "3", "4"])
        popup.toggle("2"); popup.toggle("5")
        compare(popup.draftIds, ["1", "3", "4", "5"])
        popup.close()
        popup.openSelection(["1"])
        compare(popup.draftIds, ["1"])
        popup.toggle("1")
        compare(popup.draftIds, [])
    }
    function test_initialGroupSelectionSaveAndCancel() {
        var page = createTemporaryObject(editor, tests, {initialGroupId: "2"})
        compare(page.selectedGroupIds, ["2"])

        var popup = findChild(page, "groupSelector")
        popup.openSelection(page.selectedGroupIds)
        popup.toggle("1"); popup.toggle("3"); popup.toggle("4"); popup.toggle("5")
        compare(popup.draftIds, ["2", "1", "3", "4"])
        popup.applySelection()

        field(page, "germanWordField").text = "Tisch"
        field(page, "translationField").text = "table"
        page.saveWord()
        compare(appStateManager.saved.group_ids, ["2", "1", "3", "4"])
        compare(appStateManager.destination, "words")

        appStateManager.saved = ({})
        appStateManager.destination = ""
        page = createTemporaryObject(editor, tests, {initialGroupId: "3"})
        compare(page.selectedGroupIds, ["3"])
        page.cancel()
        compare(Object.keys(appStateManager.saved).length, 0)
        compare(appStateManager.destination, "words")
    }
    function test_groupSelectorAlignment() {
        var page = createTemporaryObject(editor, tests)
        var button = field(page, "groupSelectorButton")
        var placeholder = field(page, "groupPlaceholder")
        var chevron = field(page, "groupSelectorChevron")
        wait(50)
        compare(button.height, 52)
        verify(chevron.x > placeholder.x + placeholder.width)
        fuzzyCompare(placeholder.mapToItem(button, 0, placeholder.height / 2).y,
                     button.height / 2, 1)
        fuzzyCompare(chevron.mapToItem(button, 0, chevron.height / 2).y,
                     button.height / 2, 1)
        fuzzyCompare(chevron.mapToItem(button, chevron.width, 0).x,
                     button.width - button.rightPadding, 1)
    }
    function test_conditionalFields() {
        var page = createTemporaryObject(editor, tests)
        verify(page !== null)
        page.selectedPartOfSpeech = "Nomen"
        verify(field(page, "pluralFormField").visible)
        field(page, "pluralFormField").text = "Häuser"
        page.selectedArticle = "Plural"
        verify(!field(page, "pluralFormField").visible)
        compare(field(page, "pluralFormField").text, "")
        compare(page.wordPayload().plural_form, "")
        page.selectedPartOfSpeech = "Verb"
        verify(field(page, "praesensFormField").visible)
        verify(field(page, "praeteritumFormField").visible)
        verify(field(page, "partizipIIFormField").visible)
        page.selectedPartOfSpeech = "Adjektiv"
        verify(field(page, "comparativeFormField").visible)
        verify(field(page, "superlativeFormField").visible)
        verify(!field(page, "praesensFormField").visible)
        page.selectedPartOfSpeech = "Adverb"
        verify(!field(page, "comparativeFormField").visible)
        verify(!field(page, "literalTranslationField").visible)
        page.selectedPartOfSpeech = "Phrase"
        verify(field(page, "literalTranslationField").visible)
    }
    function test_editWithoutDataLoss() {
        appStateManager.stored = {id: "word", german_word: "reisen", native_translation: "travel",
            part_of_speech: "verb", group_ids: ["1", "2", "3", "4"], notes: "memo",
            praesens_third_person_form: "reist", praeteritum_form: "reiste", partizip_ii_form: "gereist",
            literal_translation: "retained", positive_form: "legacy", comparative_form: "legacy comparison",
            superlative_form: "legacy superlative", plural_form: "legacy plural",
            example_phrase_de: "Wir reisen", example_phrase_native: "We travel"}
        var page = createTemporaryObject(editor, tests, {editMode: true, wordId: "word"})
        page.saveWord()
        var keys = Object.keys(appStateManager.stored).filter(key => key !== "id")
        for (var i = 0; i < keys.length; ++i)
            compare(appStateManager.saved[keys[i]], appStateManager.stored[keys[i]], keys[i])
        var popup = findChild(page, "groupSelector")
        popup.openSelection(page.selectedGroupIds)
        popup.toggle("1")
        compare(page.selectedGroupIds.length, 4)
        popup.applySelection()
        compare(page.selectedGroupIds, ["2", "3", "4"])
    }
    function test_canonicalPluralOnlyAndPhraseLoad() {
        appStateManager.stored = {id: "word", german_word: "Leute", native_translation: "people",
            part_of_speech: "noun", article: "plural_only", group_ids: []}
        var page = createTemporaryObject(editor, tests, {editMode: true, wordId: "word"})
        compare(page.selectedPartOfSpeech, "Nomen")
        compare(page.selectedArticle, "Plural")
        verify(!field(page, "pluralFormField").visible)
        page.saveWord()
        compare(appStateManager.saved.article, "plural_only")
        compare(appStateManager.saved.part_of_speech, "noun")
        appStateManager.stored = {id: "phrase", german_word: "Guten Tag", native_translation: "hello",
            part_of_speech: "phrase", literal_translation: "good day", group_ids: []}
        page = createTemporaryObject(editor, tests, {editMode: true, wordId: "phrase"})
        compare(page.selectedPartOfSpeech, "Phrase")
        verify(field(page, "literalTranslationField").visible)
        page.saveWord()
        compare(appStateManager.saved.literal_translation, "good day")
        compare(appStateManager.saved.part_of_speech, "phrase")
    }
    function test_responsive_data() { return [{tag:"phone", w:320,h:568}, {tag:"tablet",w:1024,h:768}] }
    function test_responsive(data) {
        var page = createTemporaryObject(editor, tests, {width:Math.min(640, data.w - 40)})
        wait(50)
        var input = field(page,"germanWordField")
        verify(input.width > 0 && input.width <= data.w - 40)
        verify(!field(page,"saveButton").enabled)
        input.text = "Wort"
        field(page,"translationField").text = "Word"
        verify(field(page,"saveButton").enabled)
        var scroll = createTemporaryObject(viewport, tests, {width: Math.min(640, data.w - 40), height: data.h - 140})
        wait(50)
        verify(scroll.contentHeight > scroll.height)
        scroll.contentY = scroll.contentHeight - scroll.height
        var save = findChild(scroll, "saveButton")
        verify(save.mapToItem(scroll, 0, save.height).y <= scroll.height)
    }
}
