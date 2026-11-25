pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Controls
import QtQuick.Controls.impl
import QtQuick.Layouts

ColumnLayout {
    id: root

    required property var manager
    property var words: []
    property var groups: []
    property bool loading: true
    property bool loaded: false
    property string errorMessage: ""
    property string query: ""
    property string sortMode: "newest"
    property var selectedPartOfSpeech: []
    property string pendingDeleteWordId: ""
    property string pendingDeleteWord: ""
    property real safeBottomPadding: 0

    readonly property color textMain: "#484848"
    readonly property color textMuted: "#888888"
    readonly property color surface: "#ffffff"
    readonly property color mutedSurface: "#eeeeee"
    readonly property color selectedSurface: "#dddddd"
    readonly property color red: "#dc3d48"
    readonly property url sortWordsIcon: Qt.resolvedUrl("../../assets/icons/sort_words_icon.svg")
    readonly property var partOfSpeechOptions: [
        { label: "Nomen", value: "noun" },
        { label: "Verb", value: "verb" },
        { label: "Adjektive", value: "adjective" },
        { label: "Adverb", value: "adverb" },
        { label: "Phrase", value: "phrase" }
    ]
    readonly property var sortOptions: [
        { label: "Newest", value: "newest" },
        { label: "Oldest", value: "oldest" },
        { label: "A-Z", value: "az" },
        { label: "Z-A", value: "za" }
    ]
    readonly property var filteredWords: filterWords()
    readonly property bool hasCriteria: query.trim().length > 0 || selectedPartOfSpeech.length > 0

    spacing: 12

    Component.onCompleted: reloadWords()

    Connections {
        target: root.manager

        function onWordsChanged() { root.reloadWords() }
        function onGroupsChanged() { root.reloadWords() }
    }

    function reloadWords() {
        loading = true
        loadTimer.restart()
    }

    function finishLoading() {
        var availableGroups = manager.availableGroups()
        var groupError = manager.lastError || ""
        var loadedWords = manager.loadWords(sortMode, "")
        errorMessage = groupError || manager.lastError || ""
        loaded = errorMessage.length === 0
        if (loaded) {
            groups = availableGroups
            words = loadedWords
        }
        loading = false
    }

    function setSortMode(mode) {
        if (sortMode === mode)
            return
        sortMode = mode
        reloadWords()
    }

    function normalizePartOfSpeech(value) {
        var normalized = String(value || "").trim().toLocaleLowerCase()
        if (normalized === "nomen" || normalized === "substantiv") return "noun"
        if (normalized === "adjektiv" || normalized === "adjektive") return "adjective"
        if (normalized === "andere" || normalized === "other") return "phrase"
        return normalized
    }

    function displayPartOfSpeech(value) {
        var normalized = normalizePartOfSpeech(value)
        for (var i = 0; i < partOfSpeechOptions.length; ++i) {
            if (partOfSpeechOptions[i].value === normalized)
                return partOfSpeechOptions[i].label
        }
        return value || ""
    }

    function filterWords() {
        var needle = query.trim().toLocaleLowerCase()
        return words.filter(function(word) {
            var german = String(word.german_word || "").toLocaleLowerCase()
            var translation = String(word.native_translation || "").toLocaleLowerCase()
            var matchesQuery = needle.length === 0 || german.indexOf(needle) >= 0 || translation.indexOf(needle) >= 0
            var matchesType = selectedPartOfSpeech.length === 0
                || selectedPartOfSpeech.indexOf(normalizePartOfSpeech(word.part_of_speech)) >= 0
            return matchesQuery && matchesType
        })
    }

    function togglePartOfSpeech(value) {
        var next = selectedPartOfSpeech.slice()
        var index = next.indexOf(value)
        if (index >= 0) next.splice(index, 1)
        else next.push(value)
        selectedPartOfSpeech = next
    }

    function clearCriteria() {
        query = ""
        selectedPartOfSpeech = []
    }

    function groupNamesFor(word) {
        var ids = word.group_ids || []
        if (ids.length === 0 && word.group_id) ids = [word.group_id]
        var names = []
        for (var i = 0; i < ids.length; ++i) {
            for (var j = 0; j < groups.length; ++j) {
                if (String(groups[j].id) === String(ids[i])) {
                    names.push(groups[j].name)
                    break
                }
            }
        }
        return names
    }

    function articleLabel(article) {
        return article === "plural_only" ? "Pl." : article || ""
    }

    function articleColor(article) {
        if (article === "der") return "#1726b5"
        if (article === "die") return "#ca0594"
        if (article === "das") return "#35a969"
        return root.selectedSurface
    }

    function requestDelete(word) {
        pendingDeleteWordId = String(word.id || "")
        pendingDeleteWord = String(word.german_word || "")
        deleteDialog.open()
    }

    function confirmDelete() {
        if (!pendingDeleteWordId) return
        if (!manager.deleteWord(pendingDeleteWordId)) {
            errorMessage = manager.lastError || "Could not delete the word."
            return
        }
        deleteDialog.close()
        pendingDeleteWordId = ""
        pendingDeleteWord = ""
    }

    Timer {
        id: loadTimer
        interval: 0
        onTriggered: root.finishLoading()
    }

    RowLayout {
        visible: !root.loading
        Layout.fillWidth: true
        Layout.preferredHeight: 72
        spacing: 12

        ColumnLayout {
            Layout.fillWidth: true
            spacing: 2
            Label {
                Layout.fillWidth: true
                text: "Words"
                color: root.textMain
                font.pixelSize: 34
                font.bold: true
                elide: Text.ElideRight
            }
            Label {
                Layout.fillWidth: true
                text: root.loaded ? root.words.length + (root.words.length === 1 ? " saved word" : " saved words") : ""
                color: root.textMuted
                font.pixelSize: 15
                elide: Text.ElideRight
            }
        }

        Button {
            id: newWordButton
            objectName: "newWord"
            visible: root.loaded && root.words.length > 0
            Layout.preferredWidth: Math.min(144, Math.max(112, implicitWidth))
            Layout.preferredHeight: 46
            text: "New Word  +"
            Accessible.name: "Add a new word"
            onClicked: root.manager.goAddEditWordPage()
            contentItem: Label {
                text: newWordButton.text
                color: "#111111"
                horizontalAlignment: Text.AlignHCenter
                verticalAlignment: Text.AlignVCenter
                font.pixelSize: 14
            }
            background: Rectangle { radius: 23; color: "#ebebeb" }
        }
    }

    ColumnLayout {
        objectName: "wordsSkeleton"
        visible: root.loading
        Layout.fillWidth: true
        spacing: 12
        Rectangle { Layout.preferredWidth: 110; implicitHeight: 28; radius: 5; color: "#e4e4e4" }
        Rectangle { Layout.preferredWidth: 110; implicitHeight: 12; radius: 4; color: "#e4e4e4" }
        RowLayout {
            Layout.fillWidth: true
            Rectangle { Layout.fillWidth: true; implicitHeight: 44; radius: 20; color: "#e9e9e9" }
            Rectangle { implicitWidth: 48; implicitHeight: 44; radius: 16; color: "#e9e9e9" }
        }
        Row {
            spacing: 8
            Repeater { model: 4; Rectangle { width: 92; height: 40; radius: 20; color: "#e1e1e1" } }
        }
        Repeater {
            model: 4
            Rectangle {
                Layout.fillWidth: true
                implicitHeight: 64
                radius: 22
                color: root.surface
                RowLayout {
                    anchors.fill: parent
                    anchors.margins: 14
                    Rectangle { implicitWidth: 76; implicitHeight: 12; radius: 4; color: "#e1e1e1" }
                    Item { Layout.fillWidth: true }
                    Rectangle { implicitWidth: 62; implicitHeight: 24; radius: 12; color: "#eeeeee" }
                    Rectangle { implicitWidth: 62; implicitHeight: 24; radius: 12; color: "#eeeeee" }
                }
            }
        }
    }

    ColumnLayout {
        visible: !root.loading && !root.loaded
        Layout.fillWidth: true
        Layout.topMargin: 24
        spacing: 12
        Label { Layout.fillWidth: true; text: root.errorMessage; color: root.red; wrapMode: Text.WordWrap }
        Button { text: "Retry"; onClicked: root.reloadWords() }
    }

    RowLayout {
        visible: !root.loading && root.loaded && root.words.length > 0
        Layout.fillWidth: true
        spacing: 8

        TextField {
            id: searchField
            objectName: "wordSearch"
            Layout.fillWidth: true
            Layout.preferredHeight: 46
            placeholderText: "Search German or translation"
            Accessible.name: "Search German word or translation"
            text: root.query
            selectByMouse: true
            leftPadding: 38
            rightPadding: clearSearch.visible ? 38 : 14
            onTextEdited: root.query = text
            background: Rectangle { radius: 16; color: root.surface }
            Label {
                anchors.left: parent.left
                anchors.leftMargin: 13
                anchors.verticalCenter: parent.verticalCenter
                text: "⌕"
                color: root.textMuted
                font.pixelSize: 23
            }
            ToolButton {
                id: clearSearch
                objectName: "clearWordSearch"
                visible: searchField.text.length > 0
                anchors.right: parent.right
                anchors.rightMargin: 4
                anchors.verticalCenter: parent.verticalCenter
                width: 34
                height: 34
                text: "×"
                Accessible.name: "Clear word search"
                onClicked: root.query = ""
                background: Item {}
            }
        }

        ComboBox {
            id: sortCombo
            objectName: "wordSort"
            Layout.preferredWidth: 48
            Layout.preferredHeight: 46
            model: root.sortOptions
            textRole: "label"
            Accessible.name: "Sort words"
            onActivated: function(index) { root.setSortMode(root.sortOptions[index].value) }
            indicator: null
            contentItem: Item {
                IconImage { anchors.centerIn: parent; source: root.sortWordsIcon; width: 22; height: 22; color: root.textMuted }
            }
            background: Rectangle { radius: 16; color: root.surface }
            popup: Popup {
                y: sortCombo.height + 5
                x: sortCombo.width - width
                width: 132
                implicitHeight: contentItem.implicitHeight
                padding: 0
                contentItem: ListView {
                    implicitHeight: contentHeight
                    model: sortCombo.popup.visible ? sortCombo.delegateModel : null
                    currentIndex: sortCombo.highlightedIndex
                    clip: true
                }
                background: Rectangle { radius: 14; color: root.surface; border.color: "#dddddd" }
            }
        }
    }

    Flickable {
        id: filterFlickable
        objectName: "wordFilters"
        visible: !root.loading && root.loaded && root.words.length > 0
        Layout.fillWidth: true
        Layout.alignment: Qt.AlignLeft
        Layout.preferredHeight: 42
        clip: true
        contentWidth: filterRow.implicitWidth
        contentHeight: height
        interactive: contentWidth > width
        flickableDirection: Flickable.HorizontalFlick
        boundsBehavior: Flickable.StopAtBounds
        Row {
            id: filterRow
            height: parent.height
            spacing: 8
            Repeater {
                model: root.partOfSpeechOptions
                Button {
                    id: filterChip
                    required property var modelData
                    readonly property bool selected: root.selectedPartOfSpeech.indexOf(modelData.value) >= 0
                    objectName: "wordFilter_" + modelData.value
                    width: Math.max(84, contentItem.implicitWidth + 34)
                    height: 40
                    text: modelData.label
                    checkable: true
                    checked: selected
                    Accessible.name: "Filter by " + modelData.label
                    onClicked: root.togglePartOfSpeech(modelData.value)
                    contentItem: Item {
                        implicitWidth: filterContent.implicitWidth
                        implicitHeight: filterContent.implicitHeight

                        Row {
                            id: filterContent
                            objectName: "wordFilterContent_" + filterChip.modelData.value
                            anchors.centerIn: parent
                            spacing: 6
                            Label { anchors.verticalCenter: parent.verticalCenter; text: filterChip.text; color: root.textMain; font.pixelSize: 12 }
                            Label { anchors.verticalCenter: parent.verticalCenter; text: filterChip.selected ? "✓" : ""; color: root.textMuted; font.pixelSize: 14 }
                        }
                    }
                    background: Rectangle { radius: 20; color: filterChip.selected ? root.selectedSurface : root.mutedSurface }
                }
            }
        }
    }

    Label {
        objectName: "wordResultCount"
        visible: !root.loading && root.loaded && root.hasCriteria && root.filteredWords.length > 0
        Layout.fillWidth: true
        text: root.filteredWords.length + (root.filteredWords.length === 1 ? " Result" : " Results")
        color: root.textMuted
        font.pixelSize: 14
    }

    ColumnLayout {
        id: wordCards
        objectName: "wordCards"
        property DLSwipeWordCard activeSwipeRow: null
        visible: !root.loading && root.loaded && root.filteredWords.length > 0
        Layout.fillWidth: true
        spacing: 8
        Repeater {
            model: root.filteredWords
            onItemRemoved: (index, item) => item.resetSwipe()
            DLSwipeWordCard {
                id: wordRow
                required property var modelData
                objectName: "wordRow_" + modelData.id
                Layout.fillWidth: true
                Layout.preferredHeight: 72
                cornerRadius: 20
                actionWidth: 64
                swipeList: wordCards
                onClicked: root.manager.openWordDetails(modelData.id)
                actions: Button {
                    id: deleteAction
                    objectName: "deleteWord_" + wordRow.modelData.id
                    leftInset: -wordRow.cornerRadius
                    text: "⌫"
                    Accessible.name: "Delete " + wordRow.modelData.german_word
                    onClicked: {
                        wordRow.settleSwipe(false)
                        root.requestDelete(wordRow.modelData)
                    }
                    contentItem: Label {
                        text: deleteAction.text
                        color: "white"
                        font.pixelSize: 23
                        horizontalAlignment: Text.AlignHCenter
                        verticalAlignment: Text.AlignVCenter
                    }
                    background: Rectangle {
                        color: root.red
                        topRightRadius: wordRow.cornerRadius
                        bottomRightRadius: wordRow.cornerRadius
                    }
                }
                contentItem: Rectangle {
                    radius: wordRow.cornerRadius
                    color: root.surface
                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: 16
                        anchors.rightMargin: 14
                        spacing: 10
                        ColumnLayout {
                            Layout.fillWidth: true
                            Layout.minimumWidth: 90
                            spacing: 2
                            RowLayout {
                                Layout.fillWidth: true
                                spacing: 5
                                Rectangle {
                                    visible: root.articleLabel(wordRow.modelData.article).length > 0
                                    implicitWidth: articleText.implicitWidth + 14
                                    implicitHeight: 22
                                    radius: 11
                                    color: root.articleColor(wordRow.modelData.article)
                                    Label {
                                        id: articleText
                                        anchors.centerIn: parent
                                        text: root.articleLabel(wordRow.modelData.article)
                                        color: wordRow.modelData.article === "plural_only" ? root.textMain : "white"
                                        font.pixelSize: 11
                                        font.bold: true
                                    }
                                }
                                Label {
                                    Layout.fillWidth: true
                                    text: wordRow.modelData.german_word || ""
                                    color: root.textMain
                                    font.pixelSize: 16
                                    font.bold: true
                                    elide: Text.ElideRight
                                }
                            }
                            Label {
                                Layout.fillWidth: true
                                text: wordRow.modelData.native_translation || ""
                                color: root.textMuted
                                font.pixelSize: 12
                                elide: Text.ElideRight
                            }
                        }
                        Flickable {
                            Layout.preferredWidth: Math.min(180, Math.max(84, wordRow.width * 0.42))
                            Layout.minimumWidth: 64
                            Layout.fillHeight: true
                            clip: true
                            contentWidth: metadataRow.implicitWidth
                            contentHeight: height
                            interactive: contentWidth > width
                            flickableDirection: Flickable.HorizontalFlick
                            boundsBehavior: Flickable.StopAtBounds
                            Row {
                                id: metadataRow
                                anchors.verticalCenter: parent.verticalCenter
                                spacing: 6
                                MetaPill { text: root.displayPartOfSpeech(wordRow.modelData.part_of_speech) }
                                Repeater {
                                    model: root.groupNamesFor(wordRow.modelData)
                                    MetaPill { required property string modelData; text: modelData }
                                }
                            }
                        }
                    }
                }
            }
        }
    }

    ColumnLayout {
        objectName: "emptyWords"
        visible: !root.loading && root.loaded && root.words.length === 0
        Layout.fillWidth: true
        Layout.topMargin: 52
        spacing: 16
        Rectangle {
            Layout.alignment: Qt.AlignHCenter
            implicitWidth: 136
            implicitHeight: 136
            radius: 22
            color: "#d9d9d9"
            Label { anchors.centerIn: parent; text: "◇"; color: "#f7f7f7"; font.pixelSize: 70 }
        }
        Label { Layout.fillWidth: true; text: "No words yet"; color: root.textMain; font.pixelSize: 22; font.bold: true; horizontalAlignment: Text.AlignHCenter }
        Label {
            Layout.fillWidth: true
            Layout.leftMargin: 10
            Layout.rightMargin: 10
            text: "Add your first German word to start building your vocabulary."
            color: root.textMuted
            font.pixelSize: 15
            lineHeight: 1.25
            wrapMode: Text.WordWrap
            horizontalAlignment: Text.AlignHCenter
        }
        Label { Layout.alignment: Qt.AlignHCenter; text: "↘"; color: root.textMuted; font.pixelSize: 58 }
    }

    ColumnLayout {
        objectName: "noMatchingWords"
        visible: !root.loading && root.loaded && root.words.length > 0 && root.filteredWords.length === 0
        Layout.fillWidth: true
        Layout.topMargin: 34
        spacing: 14
        Label { Layout.fillWidth: true; text: "No matching words"; color: root.textMain; font.pixelSize: 20; font.bold: true; horizontalAlignment: Text.AlignHCenter }
        Label { Layout.fillWidth: true; text: "Try another search term or clear the current filters."; color: root.textMuted; wrapMode: Text.WordWrap; horizontalAlignment: Text.AlignHCenter }
        Button {
            id: clearCriteriaButton
            objectName: "clearWordCriteria"
            Layout.alignment: Qt.AlignHCenter
            text: "Clear filters"
            onClicked: root.clearCriteria()
            background: Rectangle { radius: 18; color: root.mutedSurface }
        }
    }

    Item {
        Layout.preferredWidth: 0
        Layout.preferredHeight: 0

        Dialog {
            id: deleteDialog
            objectName: "deleteWordDialog"
            parent: Overlay.overlay
            anchors.centerIn: parent
            modal: true
            title: "Delete word?"
            standardButtons: Dialog.NoButton
            contentItem: ColumnLayout {
                spacing: 18
                Label { Layout.fillWidth: true; text: "Delete “" + root.pendingDeleteWord + "” from your vocabulary?"; color: root.textMain; wrapMode: Text.WordWrap }
                RowLayout {
                    Layout.fillWidth: true
                    Button { text: "Cancel"; Layout.fillWidth: true; onClicked: deleteDialog.close() }
                    Button {
                        id: confirmDeleteButton
                        objectName: "confirmDeleteWord"
                        text: "Delete"
                        Layout.fillWidth: true
                        onClicked: root.confirmDelete()
                        contentItem: Label { text: confirmDeleteButton.text; color: "white"; horizontalAlignment: Text.AlignHCenter; verticalAlignment: Text.AlignVCenter }
                        background: Rectangle { radius: 14; color: root.red }
                    }
                }
            }
        }
    }

    component MetaPill: Rectangle {
        property alias text: pillLabel.text
        implicitWidth: Math.min(104, pillLabel.implicitWidth + 18)
        implicitHeight: 24
        radius: 12
        color: "#f1f1f1"
        Label {
            id: pillLabel
            anchors.fill: parent
            anchors.leftMargin: 9
            anchors.rightMargin: 9
            text: ""
            color: root.textMuted
            font.pixelSize: 11
            horizontalAlignment: Text.AlignHCenter
            verticalAlignment: Text.AlignVCenter
            elide: Text.ElideRight
        }
    }
}
