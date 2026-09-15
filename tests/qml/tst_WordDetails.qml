import QtQuick
import QtTest
import "../../qml/Components"

TestCase {
    id: tests
    name: "WordDetails"
    when: windowShown
    visible: true
    width: 1024
    height: 900
    Component { id: content; DLWordDetailsContent {} }
    Component { id: notice; DLWordSavedNotice {} }
    function test_savedNotification() {
        var popup = createTemporaryObject(notice, tests)
        popup.open()
        tryCompare(popup, "opened", true)
        findChild(popup, "dismissSavedNotice").clicked()
        tryCompare(popup, "visible", false)
        popup.open()
        tryCompare(popup, "visible", false, 5000)
    }
    function test_conditionalRows_data() {
        return [
            {tag: "noun", pos: "noun", article: "das", labels: ["Plural"]},
            {tag: "plural-only", pos: "noun", article: "plural_only", labels: []},
            {tag: "verb", pos: "verb", article: "", labels: ["Präsens (3rd person)", "Präteritum", "Partizip II"]},
            {tag: "adjective", pos: "adjective", article: "", labels: ["Comparative", "Superlative"]},
            {tag: "adverb", pos: "adverb", article: "", labels: []},
            {tag: "phrase", pos: "phrase", article: "", labels: []}
        ]
    }
    function test_conditionalRows(data) {
        var word = {id:"word", german_word:"Wort", native_translation:"word", part_of_speech:data.pos,
            article:data.article, plural_form:"Wörter", praesens_third_person_form:"geht", praeteritum_form:"ging",
            partizip_ii_form:"gegangen", comparative_form:"schöner", superlative_form:"am schönsten",
            literal_translation:"literal", notes:"memo", example_phrase_de:"Beispiel", example_phrase_native:"example",
            correct_answers:9, wrong_answers:2, last_reviewed_at:1234}
        var page = createTemporaryObject(content, tests, {width:353, word:word})
        verify(page !== null)
        compare(page.formRows.map(row => row.label), data.labels)
        compare(findChild(page,"literalCard").visible, data.pos === "phrase")
        verify(findChild(page,"memoCard").visible)
        verify(findChild(page,"exampleCard").visible)
        compare(page.word.correct_answers, 9)
        compare(page.word.wrong_answers, 2)
        verify(page.lastReviewed() !== "Never")
    }
    function test_missingOptionalsAndMultipleGroups() {
        var page = createTemporaryObject(content, tests, {width:353,
            word:{id:"w", part_of_speech:"verb", group_ids:["1","2","3","4"]},
            groups:[1,2,3,4,5].map(n => ({id:String(n), name:"Group " + n}))})
        compare(page.memberships.length, 4)
        compare(page.formRows, [])
        verify(!findChild(page,"formsCard").visible)
        verify(!findChild(page,"literalCard").visible)
        verify(!findChild(page,"exampleCard").visible)
        verify(!findChild(page,"memoCard").visible)
        compare(page.lastReviewed(), "Never")
        page.word = {id:"w", group_ids:[], group_id:"1", example_phrase_native:"Translation only"}
        compare(page.memberships.length, 0)
        verify(!findChild(page,"membershipCard").visible)
        verify(findChild(page,"exampleCard").visible)
    }
    function test_responsive_data() { return [{tag:"phone", w:280}, {tag:"tablet",w:640}] }
    function test_responsive(data) {
        var page = createTemporaryObject(content, tests, {width:data.w,
            word:{id:"w", part_of_speech:"noun", article:"plural_only", german_word:"Sehr lange Wörter und Ausdrücke", native_translation:"Long translation", group_ids:["1","2","3","4"]},
            groups:[1,2,3,4].map(n => ({id:String(n), name:"A very long group name " + n}))})
        wait(50)
        var title = findChild(page,"germanWord")
        verify(title.width > 0)
        verify(title.mapToItem(page, title.width, 0).x <= page.width)
        verify(page.implicitHeight > 0)
        verify(findChild(page,"membershipCard").height >= 48)
    }
}
