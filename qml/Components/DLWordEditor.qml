pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Controls
import QtQuick.Layouts

ColumnLayout {
    id: root

    property bool editMode: false
    property string wordId: ""
    property string initialGroupId: ""

    property var groupOptions: []
    property var selectedGroupIds: []
    property string preservedPositiveForm: ""
    property string loadedPartOfSpeech: ""
    property string loadedArticle: ""
    property string selectedArticle: ""
    property string selectedPartOfSpeech: "Nomen"
    property string errorMessage: ""
    property string suggestionMessage: ""

    property real safeAreaBottom: 0
    readonly property color textMain: "#222222"
    readonly property color textMuted: "#888888"
    readonly property color cardBg: "#ffffff"
    readonly property color line: "#dddddd"
    readonly property color blue: "#858585"
    spacing: 0

    onSelectedArticleChanged: if (selectedArticle === "Plural") pluralFormField.text = ""

    readonly property var articleOptions: [
        { label: "der", value: "der" },
        { label: "die", value: "die" },
        { label: "das", value: "das" },
        { label: "Plural", value: "Plural" }
    ]
    readonly property var partOfSpeechOptions: [
        "Nomen",
        "Verb",
        "Adjektiv",
        "Adverb",
        "Phrase"
    ]

    readonly property color fieldBg: "#ffffff"
    readonly property color red: "#dc3545"
    readonly property color redSoft: Qt.rgba(220 / 255, 53 / 255, 69 / 255, 0.10)

    Component.onCompleted: {
        loadGroups()

        if (editMode) {
            loadWord()
        } else {
            var trimmedGroupId = initialGroupId.trim()
            selectedGroupIds = trimmedGroupId.length > 0 ? [trimmedGroupId] : []
        }
    }

    function groupName(id) {
        for (var i = 0; i < groupOptions.length; ++i)
            if (groupOptions[i].id === id) return groupOptions[i].name
        return "Group"
    }

    DLGroupSelector {
        id: groupSelector
        objectName: "groupSelector"
        groups: root.groupOptions
        safeBottomPadding: root.safeAreaBottom
        onApplied: ids => root.selectedGroupIds = ids
    }

    function loadGroups() {
        groupOptions = appStateManager.availableGroups()
    }

    function loadWord() {
        var id = wordId.trim()
        if (id.length === 0) {
            errorMessage = "Unable to load this word."
            return
        }

        var word = appStateManager.wordById(id)
        if (!word || !word.id) {
            errorMessage = appStateManager.lastError || "Unable to load this word."
            return
        }

        germanWordField.text = word.german_word || ""
        translationField.text = word.native_translation || ""
        loadedArticle = word.article || ""
        selectedArticle = loadedArticle === "plural_only" ? "Plural" : loadedArticle
        loadedPartOfSpeech = word.part_of_speech || "Nomen"
        selectedPartOfSpeech = normalizedPartOfSpeech(loadedPartOfSpeech)
        selectedGroupIds = word.group_ids ? Array.from(word.group_ids) : (word.group_id ? [word.group_id] : [])
        pluralFormField.text = selectedArticle === "Plural" ? "" : (word.plural_form || word.pluralForm || "")
        praesensFormField.text = word.praesens_third_person_form || word.praesensThirdPersonForm || ""
        literalTranslationField.text = word.literal_translation || word.literalTranslation || ""
        memoField.text = word.notes || ""
        praeteritumFormField.text = word.praeteritum_form || word.praeteritumForm || ""
        partizipIIFormField.text = word.partizip_ii_form || word.partizipIIForm || ""
        preservedPositiveForm = word.positive_form || word.positiveForm || ""
        comparativeFormField.text = word.comparative_form || word.comparativeForm || ""
        superlativeFormField.text = word.superlative_form || word.superlativeForm || ""
        germanExampleField.text = word.example_phrase_de || ""
        nativeExampleField.text = word.example_phrase_native || ""

        updateSuggestion()
    }

    function normalizedPartOfSpeech(value) {
        var trimmedValue = (value || "").trim()

        var canonicalLabels = {noun: "Nomen", verb: "Verb", adjective: "Adjektiv", adverb: "Adverb", phrase: "Phrase", other: "Andere"}
        if (canonicalLabels[trimmedValue]) return canonicalLabels[trimmedValue]

        if (trimmedValue === "Adj") {
            return "Adjektiv"
        }

        if (trimmedValue === "Adv") {
            return "Adverb"
        }

        if (trimmedValue === "Substantiv") {
            return "Nomen"
        }

        if (partOfSpeechOptions.indexOf(trimmedValue) >= 0) {
            return trimmedValue
        }

        return "Andere"
    }

    function articleFromGermanWord(value) {
        var match = (value || "").trim().match(/^(der|die|das)\s+(.+)$/i)
        if (!match) {
            return null
        }

        return {
            article: match[1].toLowerCase(),
            word: match[2].trim()
        }
    }

    function applyArticleDetection() {
        var parsed = articleFromGermanWord(germanWordField.text)
        if (!parsed || parsed.word.length === 0) {
            return
        }

        selectedArticle = parsed.article
        selectedPartOfSpeech = "Nomen"
        germanWordField.text = parsed.word
        germanWordField.cursorPosition = germanWordField.text.length
        updateSuggestion()
    }

    function updateSuggestion() {
        suggestionMessage = selectedPartOfSpeech === "Nomen" && selectedArticle.length === 0
            ? "Article is strongly suggested for nouns."
            : ""
    }

    function validateForm() {
        applyArticleDetection()

        if (germanWordField.text.trim().length === 0) {
            errorMessage = "German word is required."
            germanWordField.forceActiveFocus()
            return false
        }

        if (translationField.text.trim().length === 0) {
            errorMessage = "Native translation is required."
            translationField.forceActiveFocus()
            return false
        }

        errorMessage = ""
        updateSuggestion()
        return true
    }

    function wordPayload() {
        return {
            german_word: germanWordField.text.trim(),
            native_translation: translationField.text.trim(),
            article: selectedPartOfSpeech === "Nomen" ? (selectedArticle === "Plural" ? "plural_only" : selectedArticle) : "",
            part_of_speech: loadedPartOfSpeech && normalizedPartOfSpeech(loadedPartOfSpeech) === selectedPartOfSpeech
                ? loadedPartOfSpeech : ({Nomen: "noun", Verb: "verb", Adjektiv: "adjective", Adverb: "adverb", Phrase: "phrase", Andere: "other"})[selectedPartOfSpeech],
            group_ids: selectedGroupIds,
            notes: memoField.text.trim(),
            literal_translation: literalTranslationField.text.trim(),
            praesens_third_person_form: praesensFormField.text.trim(),
            plural_form: selectedArticle === "Plural" ? "" : pluralFormField.text.trim(),
            praeteritum_form: praeteritumFormField.text.trim(),
            partizip_ii_form: partizipIIFormField.text.trim(),
            positive_form: preservedPositiveForm,
            comparative_form: comparativeFormField.text.trim(),
            superlative_form: superlativeFormField.text.trim(),
            example_phrase_de: germanExampleField.text.trim(),
            example_phrase_native: nativeExampleField.text.trim()
        }
    }

    function saveWord() {
        if (!validateForm()) {
            return
        }

        if (editMode) {
            var existingId = wordId.trim()
            if (existingId.length === 0) {
                errorMessage = "Unable to save this word."
                return
            }

            if (!appStateManager.updateWord(existingId, wordPayload())) {
                errorMessage = appStateManager.lastError || "Unable to save this word."
                return
            }
        } else {
            var newId = appStateManager.createWord(wordPayload())
            if (newId.length === 0) {
                errorMessage = appStateManager.lastError || "Unable to save this word."
                return
            }
        }

        if (editMode)
            appStateManager.openWordDetails(wordId, true)
        else
            appStateManager.goWordsPage()
    }

    function cancel() {
        if (editMode) appStateManager.openWordDetails(wordId)
        else appStateManager.goWordsPage()
    }

    function deleteWord() {
        if (!appStateManager.deleteWord(wordId)) {
            errorMessage = appStateManager.lastError || "Unable to delete this word."
            return
        }
        appStateManager.goWordsPage()
    }

    Dialog {
        id: deleteDialog
        objectName: "deleteWordDialog"
        parent: Overlay.overlay
        x: (parent.width - width) / 2
        y: (parent.height - height) / 2
        title: "Delete word?"
        modal: true
        standardButtons: Dialog.Cancel | Dialog.Ok
        width: Math.min(root.width, 360)
        Label {
            width: parent.width
            text: "Permanently delete this word from all groups and your vocabulary?"
            wrapMode: Text.WordWrap
        }
        onAccepted: root.deleteWord()
    }

    Item {
        Layout.fillWidth: true
        Layout.preferredHeight: 48

        Text {
            anchors {
                left: parent.left
                verticalCenter: parent.verticalCenter
            }
            text: "←"
            color: root.textMain
            font.pixelSize: 15
            font.weight: Font.Bold

            MouseArea {
                anchors.fill: parent
                anchors.margins: -10
                onClicked: root.cancel()
            }
        }

        Text {
            anchors.centerIn: parent
            text: root.editMode ? "Edit Word" : "Add Word"
            color: root.textMain
            font.pixelSize: 18
            font.weight: Font.Normal
            elide: Text.ElideRight
        }

    }

    ColumnLayout {
        Layout.fillWidth: true
        spacing: 16

        Text {
            visible: root.errorMessage.length > 0
            Layout.fillWidth: true
            text: root.errorMessage
            color: root.red
            wrapMode: Text.WordWrap
            font.pixelSize: 14
            font.weight: Font.DemiBold

            Rectangle {
                anchors {
                    fill: parent
                    margins: -10
                }
                z: -1
                radius: 14
                color: root.redSoft
            }
        }

        FieldBlock {
            label: "German word"
            requiredField: true

            TextField {
                id: germanWordField
                objectName: "germanWordField"
                Layout.fillWidth: true
                placeholderText: "Tisch"
                font.pixelSize: 15
                color: root.textMain
                selectByMouse: true
                background: FieldBackground {}
                onTextChanged: if (root.errorMessage.length > 0) root.errorMessage = ""
                onTextEdited: root.applyArticleDetection()
            }
        }

        FieldBlock {
            label: "Translation"
            requiredField: true

            TextField {
                id: translationField
                objectName: "translationField"
                Layout.fillWidth: true
                placeholderText: "table"
                font.pixelSize: 15
                color: root.textMain
                selectByMouse: true
                background: FieldBackground {}
                onTextChanged: if (root.errorMessage.length > 0) root.errorMessage = ""
            }
        }

        FieldBlock {
            label: "Part of speech"

            SegmentedSelector {
                Layout.fillWidth: true
                Layout.preferredHeight: 50
                model: root.selectedPartOfSpeech === "Andere" ? root.partOfSpeechOptions.concat(["Andere"]) : root.partOfSpeechOptions
                selectedValue: root.selectedPartOfSpeech
                onSelected: function(value) {
                    root.selectedPartOfSpeech = value
                    root.updateSuggestion()
                }
            }
        }

        FieldBlock {
            label: "Article"
            visible: root.selectedPartOfSpeech === "Nomen"
            Layout.fillWidth: true

            SegmentedSelector {
                Layout.fillWidth: true
                Layout.preferredHeight: 50
                articleSelector: true
                model: root.articleOptions
                selectedValue: root.selectedArticle
                onSelected: function(value) {
                    root.selectedArticle = root.selectedArticle === value ? "" : value
                    root.updateSuggestion()
                }
            }
        }

        Text {
            visible: root.suggestionMessage.length > 0
            Layout.fillWidth: true
            Layout.leftMargin: 4
            text: root.suggestionMessage
            color: root.textMuted
            wrapMode: Text.WordWrap
            font.pixelSize: 13
            font.weight: Font.DemiBold
        }

        FieldBlock {
            label: "Plural"
            visible: root.selectedPartOfSpeech === "Nomen" && root.selectedArticle !== "Plural"
            Layout.fillWidth: true

            TextField {
                id: pluralFormField
                objectName: "pluralFormField"
                Layout.fillWidth: true
                placeholderText: "Tische"
                font.pixelSize: 15
                color: root.textMain
                selectByMouse: true
                background: FieldBackground {}
            }
        }

        FieldBlock {
            label: "Group"

            Button {
                id: groupSelectorButton

                objectName: "groupSelectorButton"
                Layout.fillWidth: true
                Layout.preferredHeight: Math.max(52, groupLabels.implicitHeight + 20)
                leftPadding: 16
                rightPadding: 16
                topPadding: 10
                bottomPadding: 10
                onClicked: groupSelector.openSelection(root.selectedGroupIds)
                background: FieldBackground {}

                contentItem: Item {
                    implicitHeight: Math.max(groupLabels.implicitHeight, groupSelectorChevron.implicitHeight)

                    Flow {
                        id: groupLabels

                        anchors {
                            left: parent.left
                            right: groupSelectorChevron.left
                            verticalCenter: parent.verticalCenter
                            rightMargin: 10
                        }
                        spacing: 6

                        Text {
                            id: groupPlaceholder

                            objectName: "groupPlaceholder"
                            visible: root.selectedGroupIds.length === 0
                            text: "No Group"
                            color: root.textMuted
                            font.pixelSize: 15
                            verticalAlignment: Text.AlignVCenter
                        }

                        Repeater {
                            model: root.selectedGroupIds

                            delegate: Button {
                                required property string modelData

                                text: root.groupName(modelData) + " ×"
                                width: Math.min(implicitWidth, groupLabels.width)
                                onClicked: root.selectedGroupIds = root.selectedGroupIds.filter(id => id !== modelData)
                                background: Rectangle { radius: 12; color: "#f6f6f6" }
                            }
                        }
                    }

                    Item {
                        id: groupSelectorChevron

                        objectName: "groupSelectorChevron"
                        anchors {
                            right: parent.right
                            verticalCenter: parent.verticalCenter
                        }
                        implicitWidth: 16
                        implicitHeight: 16
                        width: implicitWidth
                        height: implicitHeight

                        Rectangle {
                            anchors.centerIn: parent
                            anchors.horizontalCenterOffset: -2.5
                            width: 7
                            height: 1.5
                            radius: 0.75
                            rotation: 45
                            color: root.textMuted
                        }

                        Rectangle {
                            anchors.centerIn: parent
                            anchors.horizontalCenterOffset: 2.5
                            width: 7
                            height: 1.5
                            radius: 0.75
                            rotation: -45
                            color: root.textMuted
                        }
                    }
                }
            }
        }

        FieldBlock {
            label: "Präsens (3rd person)"
            visible: root.selectedPartOfSpeech === "Verb"
            TextField {
                id: praesensFormField
                objectName: "praesensFormField"
                Layout.fillWidth: true

                placeholderText: "Präsens (3rd person)"
                font.pixelSize: 15
                selectByMouse: true
                background: FieldBackground {}
            }
        }

        FieldBlock {
            label: "Literal translation"
            visible: root.selectedPartOfSpeech === "Phrase"
            TextField {
                id: literalTranslationField
                objectName: "literalTranslationField"
                Layout.fillWidth: true

                placeholderText: "Literal translation"
                font.pixelSize: 15
                selectByMouse: true
                background: FieldBackground {}
            }
        }

        FieldBlock {
            label: "Präteritum"
            visible: root.selectedPartOfSpeech === "Verb"
            Layout.fillWidth: true

            TextField {
                id: praeteritumFormField
                objectName: "praeteritumFormField"
                Layout.fillWidth: true
                placeholderText: "ging"
                font.pixelSize: 15
                color: root.textMain
                selectByMouse: true
                background: FieldBackground {}
            }
        }

        FieldBlock {
            label: "Partizip II"
            visible: root.selectedPartOfSpeech === "Verb"
            Layout.fillWidth: true

            TextField {
                id: partizipIIFormField
                objectName: "partizipIIFormField"
                Layout.fillWidth: true
                placeholderText: "gegangen"
                font.pixelSize: 15
                color: root.textMain
                selectByMouse: true
                background: FieldBackground {}
            }
        }

        FieldBlock {
            label: "Comparative"
            visible: root.selectedPartOfSpeech === "Adjektiv"
            Layout.fillWidth: true

            TextField {
                id: comparativeFormField
                objectName: "comparativeFormField"
                Layout.fillWidth: true
                placeholderText: "besser"
                font.pixelSize: 15
                color: root.textMain
                selectByMouse: true
                background: FieldBackground {}
            }
        }

        FieldBlock {
            label: "Superlative"
            visible: root.selectedPartOfSpeech === "Adjektiv"
            Layout.fillWidth: true

            TextField {
                id: superlativeFormField
                objectName: "superlativeFormField"
                Layout.fillWidth: true
                placeholderText: "am besten"
                font.pixelSize: 15
                color: root.textMain
                selectByMouse: true
                background: FieldBackground {}
            }
        }

        FieldBlock {
            label: "German example"

            TextArea {
                id: germanExampleField
                objectName: "germanExampleField"
                Layout.fillWidth: true
                Layout.preferredHeight: 88
                placeholderText: "Der Tisch ist gross."
                font.pixelSize: 15
                color: root.textMain
                wrapMode: TextArea.Wrap
                selectByMouse: true
                background: FieldBackground {}
            }
        }

        FieldBlock {
            label: "Translation of the example"

            TextArea {
                id: nativeExampleField
                objectName: "nativeExampleField"
                Layout.fillWidth: true
                Layout.preferredHeight: 88
                placeholderText: "The table is big."
                font.pixelSize: 15
                color: root.textMain
                wrapMode: TextArea.Wrap
                selectByMouse: true
                background: FieldBackground {}
            }
        }

        FieldBlock {
            label: "Memo"
            visible: true
            TextArea {
                id: memoField
                objectName: "memoField"
                Layout.fillWidth: true
                Layout.preferredHeight: 88; wrapMode: TextArea.Wrap
                placeholderText: "Memo"
                font.pixelSize: 15
                selectByMouse: true
                background: FieldBackground {}
            }
        }

        Button {
            id: saveButton
            objectName: "saveButton"
            enabled: germanWordField.text.trim().length > 0 && translationField.text.trim().length > 0

            Layout.fillWidth: true
            Layout.preferredHeight: 52
            text: root.editMode ? "Save Changes" : "Save"
            font.pixelSize: 16
            font.weight: Font.Normal
            onClicked: root.saveWord()
            contentItem: Text {
                text: saveButton.text
                color: "white"
                horizontalAlignment: Text.AlignHCenter
                verticalAlignment: Text.AlignVCenter
                font: saveButton.font
            }
            background: Rectangle {
                radius: 26
                color: saveButton.enabled ? "#858585" : "#dddddd"
            }
        }

        Button {
            id: deleteButton
            objectName: "deleteWordButton"
            visible: root.editMode
            Layout.fillWidth: true
            Layout.preferredHeight: 52
            text: "Delete Word"
            onClicked: deleteDialog.open()
            contentItem: Text {
                text: deleteButton.text
                color: root.red
                font.pixelSize: 16
                horizontalAlignment: Text.AlignHCenter
                verticalAlignment: Text.AlignVCenter
            }
            background: Rectangle {
                radius: 26
                color: "transparent"
                border.color: root.red
                border.width: 1
            }
        }

        Item {
            Layout.fillWidth: true
            Layout.preferredHeight: 14
        }
    }

    component FieldBlock: ColumnLayout {
        property string label: ""
        property bool requiredField: false

        Layout.fillWidth: true
        spacing: 9

        Text {
            Layout.leftMargin: 4
            text: parent.requiredField ? parent.label + " *" : parent.label
            color: root.textMuted
            font.pixelSize: 12
            font.weight: Font.Normal
        }
    }

    component FieldBackground: Rectangle {
        implicitHeight: 52
        radius: 16
        color: root.fieldBg
        border.color: root.line
        border.width: 0
    }

    component SegmentedSelector: Rectangle {
        id: selector

        property bool articleSelector: false
        property var model: []
        property var selectedValue: ""

        signal selected(var value)

        implicitHeight: 50
        radius: 16
        color: articleSelector ? "transparent" : "#dadada"
        border.color: root.line
        border.width: 0
        clip: true

        function optionLabel(option) {
            if (typeof option === "object" && option !== null && option.label !== undefined) {
                return option.label
            }

            return option
        }

        function optionValue(option) {
            if (typeof option === "object" && option !== null && option.value !== undefined) {
                return option.value
            }

            return option
        }

        RowLayout {
            anchors.fill: parent
            spacing: 0

            Repeater {
                model: selector.model

                delegate: Item {
                    id: segment

                    required property int index
                    required property var modelData

                    Layout.fillWidth: true
                    Layout.fillHeight: true

                    readonly property var value: selector.optionValue(segment.modelData)
                    readonly property bool checked: selector.selectedValue === segment.value

                    Rectangle {
                        anchors {
                            fill: parent
                            margins: 3
                        }
                        radius: selector.radius
                        color: selector.articleSelector ? (["#7873d1", "#d780c1", "#00b91c", "#d1ac71"][segment.index]) : (segment.checked ? "white" : "transparent")
                        opacity: selector.articleSelector && !segment.checked ? 0.3 : 1
                    }

                    Rectangle {
                        visible: false
                        anchors {
                            left: parent.left
                            verticalCenter: parent.verticalCenter
                        }
                        width: 1
                        height: parent.height - 18
                        color: root.line
                    }

                    Text {
                        anchors {
                            fill: parent
                            leftMargin: 4
                            rightMargin: 4
                        }
                        text: selector.optionLabel(segment.modelData)
                        color: selector.articleSelector ? "white" : root.textMain
                        font.pixelSize: 13
                        font.weight: segment.checked ? Font.ExtraBold : Font.DemiBold
                        horizontalAlignment: Text.AlignHCenter
                        verticalAlignment: Text.AlignVCenter
                        elide: Text.ElideRight
                    }

                    MouseArea {
                        anchors.fill: parent
                        onClicked: selector.selected(segment.value)
                    }
                }
            }
        }
    }
}
