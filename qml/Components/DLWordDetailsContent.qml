pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Controls
import QtQuick.Layouts

ColumnLayout {
    id: root
    property var word: ({})
    property var groups: []
    signal backRequested()
    signal editRequested()
    spacing: 8

    function field(key) {
        return word && word[key] !== undefined && word[key] !== null ? String(word[key]).trim() : ""
    }
    readonly property string partOfSpeech: ({noun: "Nomen", Substantiv: "Nomen", verb: "Verb",
        adjective: "Adjektiv", Adj: "Adjektiv", adverb: "Adverb", Adv: "Adverb", phrase: "Phrase"})[field("part_of_speech")] || field("part_of_speech") || "Andere"
    readonly property string article: partOfSpeech === "Nomen" ? (field("article") === "plural_only" ? "Plural" : field("article")) : ""
    readonly property color articleColor: ({der: "#7873d1", die: "#d780c1", das: "#00b91c", Plural: "#d1ac71"})[article] || "#858585"
    readonly property var memberships: {
        var ids = word.group_ids || (word.group_id ? [word.group_id] : [])
        return groups.filter(group => ids.indexOf(group.id) >= 0)
    }
    readonly property var formRows: {
        var rows = []
        function add(label, key) { if (root.field(key)) rows.push({label: label, value: root.field(key)}) }
        if (partOfSpeech === "Nomen" && article !== "Plural") add("Plural", "plural_form")
        if (partOfSpeech === "Verb") {
            add("Präsens (3rd person)", "praesens_third_person_form")
            add("Präteritum", "praeteritum_form")
            add("Partizip II", "partizip_ii_form")
        }
        if (partOfSpeech === "Adjektiv") {
            add("Comparative", "comparative_form")
            add("Superlative", "superlative_form")
        }
        return rows
    }
    function lastReviewed() {
        var seconds = Number(word.last_reviewed_at || 0)
        if (seconds <= 0) return "Never"
        var date = new Date(seconds * 1000)
        return date.toDateString() === new Date().toDateString() ? "Today" : Qt.formatDateTime(date, "MMM d, yyyy")
    }

    RowLayout {
        Layout.fillWidth: true
        Layout.preferredHeight: 48
        Layout.bottomMargin: 12
        Button {
            text: "←"
            Accessible.name: "Back to words"
            flat: true
            onClicked: root.backRequested()
        }
        Text {
            text: "Details"
            Layout.fillWidth: true
            horizontalAlignment: Text.AlignHCenter
            color: "#444444"
            font.pixelSize: 16
        }
        Button {
            objectName: "editWordButton"
            text: "✎"
            Accessible.name: "Edit Word"
            enabled: root.field("id").length > 0
            Layout.preferredWidth: 46
            Layout.preferredHeight: 46
            font.pixelSize: 24
            background: Rectangle { radius: 23; color: "#ebebeb" }
            onClicked: root.editRequested()
        }
    }

    Rectangle {
        Layout.fillWidth: true
        implicitHeight: hero.implicitHeight + 36
        radius: 24
        color: "#d8d8d8"
        ColumnLayout {
            id: hero
            anchors { left: parent.left; right: parent.right; top: parent.top; margins: 18 }
            spacing: 12
            Row {
                Layout.alignment: Qt.AlignHCenter
                spacing: 12
                Rectangle {
                    visible: root.article.length > 0
                    width: articleText.implicitWidth + 30
                    height: 34
                    anchors.verticalCenter: parent.verticalCenter
                    radius: 17
                    color: root.articleColor
                    Text { id: articleText; anchors.centerIn: parent; text: root.article; color: "white"; font.pixelSize: 24 }
                }
                Text {
                    objectName: "germanWord"
                    text: root.field("german_word")
                    width: Math.min(implicitWidth, hero.width - (root.article ? articleText.implicitWidth + 42 : 0))
                    wrapMode: Text.Wrap
                    horizontalAlignment: Text.AlignHCenter
                    color: "#444444"
                    font.pixelSize: root.partOfSpeech === "Phrase" ? 24 : 34
                    font.weight: Font.DemiBold
                }
            }
            Text {
                text: root.field("native_translation")
                Layout.fillWidth: true
                wrapMode: Text.Wrap
                horizontalAlignment: Text.AlignHCenter
                color: "#888888"
                font.pixelSize: 17
            }
        }
    }
    SectionTitle { text: "WORD INFO" }
    Rectangle {
        Layout.fillWidth: true
        implicitHeight: speechRow.implicitHeight + 24
        radius: 24
        color: "white"
        RowLayout {
            id: speechRow
            anchors { left: parent.left; right: parent.right; top: parent.top; margins: 12 }
            Text { text: "Part of speech"; color: "#888888"; font.pixelSize: 16; Layout.fillWidth: true; wrapMode: Text.Wrap }
            Pill { text: root.partOfSpeech }
        }
    }
    Rectangle {
        objectName: "membershipCard"
        visible: root.memberships.length > 0
        Layout.fillWidth: true
        implicitHeight: groupRow.implicitHeight + 24
        radius: 24
        color: "white"
        RowLayout {
            id: groupRow
            anchors { left: parent.left; right: parent.right; top: parent.top; margins: 12 }
            Text { text: "Group"; color: "#888888"; font.pixelSize: 16 }
            Flow {
                id: groupFlow
                Layout.fillWidth: true
                layoutDirection: Qt.RightToLeft
                spacing: 6
                Repeater {
                    model: root.memberships
                    Pill {
                        required property var modelData
                        text: modelData.name
                        width: Math.min(implicitWidth, groupFlow.width)
                    }
                }
            }
        }
    }
    Rectangle {
        objectName: "formsCard"
        visible: root.formRows.length > 0
        Layout.fillWidth: true
        implicitHeight: forms.implicitHeight + 8
        radius: 24
        color: "white"
        ColumnLayout {
            id: forms
            anchors { left: parent.left; right: parent.right; top: parent.top; margins: 16; topMargin: 4 }
            spacing: 0
            Repeater {
                model: root.formRows
                ColumnLayout {
                    required property var modelData
                    required property int index
                    Layout.fillWidth: true
                    spacing: 0
                    RowLayout {
                        Layout.fillWidth: true
                        Layout.topMargin: 12
                        Layout.bottomMargin: 12
                        Text { text: modelData.label; Layout.fillWidth: true; Layout.preferredWidth: 1; wrapMode: Text.Wrap; color: "#888888"; font.pixelSize: 16 }
                        Text { text: modelData.value; Layout.fillWidth: true; Layout.preferredWidth: 1; wrapMode: Text.Wrap; horizontalAlignment: Text.AlignRight; color: "#222222"; font.pixelSize: 16 }
                    }
                    Rectangle { visible: index < root.formRows.length - 1; Layout.fillWidth: true; implicitHeight: 1; color: "#dddddd" }
                }
            }
        }
    }
    SectionTitle { visible: literalCard.visible; text: "LITERAL TRANSLATION" }
    TextCard {
        id: literalCard
        objectName: "literalCard"
        visible: root.partOfSpeech === "Phrase" && root.field("literal_translation").length > 0
        text: root.field("literal_translation")
        textColor: "#888888"
    }
    SectionTitle { visible: exampleCard.visible; text: "EXAMPLE" }
    TextCard {
        id: exampleCard
        objectName: "exampleCard"
        visible: text.length > 0 || translation.length > 0
        text: root.field("example_phrase_de")
        translation: root.field("example_phrase_native")
    }
    SectionTitle { visible: memoCard.visible; text: "MEMO" }
    TextCard { id: memoCard; objectName: "memoCard"; visible: text.length > 0; text: root.field("notes") }
    Text {
        Layout.fillWidth: true
        Layout.topMargin: 6
        Layout.bottomMargin: 16
        text: "Last reviewed   " + root.lastReviewed()
        horizontalAlignment: Text.AlignHCenter
        color: "#888888"
        font.pixelSize: 11
    }
    component SectionTitle: Text {
        Layout.fillWidth: true
        Layout.topMargin: 8
        text: ""
        color: "#aaaaaa"
        font.pixelSize: 11
    }
    component Pill: Rectangle {
        id: pill
        property string text: ""
        implicitWidth: label.implicitWidth + 26
        implicitHeight: 24
        radius: 12
        color: "#f4f4f4"
        Text {
            id: label
            anchors.fill: parent
            anchors.leftMargin: 10
            anchors.rightMargin: 10
            text: pill.text
            elide: Text.ElideRight
            horizontalAlignment: Text.AlignHCenter
            verticalAlignment: Text.AlignVCenter
            color: "#888888"
            font.pixelSize: 11
        }
    }
    component TextCard: Rectangle {
        id: card
        property string text: ""
        property string translation: ""
        property color textColor: "#222222"
        Layout.fillWidth: true
        implicitHeight: contents.implicitHeight + 28
        radius: 24
        color: "white"
        ColumnLayout {
            id: contents
            anchors { left: parent.left; right: parent.right; top: parent.top; margins: 16; topMargin: 14 }
            spacing: 4
            Text { visible: text.length > 0; text: card.text; Layout.fillWidth: true; wrapMode: Text.Wrap; font.pixelSize: 16; color: card.textColor }
            Text { visible: text.length > 0; text: card.translation; Layout.fillWidth: true; wrapMode: Text.Wrap; font.pixelSize: 16; color: "#888888" }
        }
    }
}
