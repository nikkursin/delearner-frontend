pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Controls
import QtQuick.Controls.impl
import QtQuick.Layouts

DLAppPage {
    id: root

    title: ""
    showHeader: false
    showBottomNavigation: false
    activeTab: "quiz"
    pageBackground: "#f7f7f7"
    pagePadding: 18
    pageTopPadding: 8
    pageBottomPadding: 28

    property string quizType: ""
    property var groupOptions: []
    property var selectedGroupIds: []
    property int questionCount: 10
    property int availableCount: 0
    property string errorMessage: ""
    property string direction: "german_to_native"
    property var selectedPartsOfSpeech: []
    property var selectedLearningStates: ["hard", "learning", "mastered"]

    readonly property var partOfSpeechOptions: ["Nomen", "Verb", "Adjektiv", "Adverb", "Phrase", "Andere"]
    readonly property var learningStateOptions: [
        {key: "hard", title: "Hard", description: "Need more practice and repetition."},
        {key: "learning", title: "Learning", description: "You are familiar with these items."},
        {key: "mastered", title: "Mastered", description: "Fully learned. Ready for review."}
    ]
    readonly property bool isArticle: quizType === "article"
    readonly property bool hasRequiredFilters: selectedLearningStates.length > 0
                                               && (isArticle || selectedPartsOfSpeech.length > 0)
    readonly property bool canStartSelectedQuiz: hasRequiredFilters && availableCount > 0
                                                   && questionCount > 0 && questionCount <= availableCount
    readonly property color ink: "#202020"
    readonly property color secondaryInk: "#777777"
    readonly property color panel: "#ffffff"
    readonly property color controlFill: "#dddddd"
    readonly property color lineColor: "#e2e2e2"
    readonly property color errorColor: "#b3261e"

    Component.onCompleted: reloadSetup()

    function contains(values, value) {
        return values.indexOf(value) !== -1;
    }

    function toggled(values, value) {
        var result = values.slice();
        var index = result.indexOf(value);
        if (index === -1) {
            result.push(value);
        } else {
            result.splice(index, 1);
        }
        return result;
    }

    function reloadSetup() {
        quizType = appStateManager.selectedQuizType();
        if (quizType.length === 0) {
            quizType = "translation";
        }
        selectedPartsOfSpeech = partOfSpeechOptions.slice();
        selectedLearningStates = ["hard", "learning", "mastered"];
        selectedGroupIds = [];
        loadGroups();
        refreshAvailability();
    }

    function loadGroups() {
        var groups = appStateManager.availableGroups();
        var options = [];
        for (var i = 0; i < groups.length; ++i) {
            var count = isArticle
                    ? appStateManager.availableArticleQuizQuestionCount(
                          [groups[i].id], selectedLearningStates)
                    : appStateManager.availableTranslationQuizQuestionCount(
                          [groups[i].id], selectedPartsOfSpeech, selectedLearningStates);
            options.push({id: groups[i].id, name: groups[i].name, count: count});
        }
        groupOptions = options;
    }

    function refreshAvailability() {
        availableCount = isArticle
                ? appStateManager.availableArticleQuizQuestionCount(
                      selectedGroupIds, selectedLearningStates)
                : appStateManager.availableTranslationQuizQuestionCount(
                      selectedGroupIds, selectedPartsOfSpeech, selectedLearningStates);
        questionCount = availableCount > 0 ? Math.max(1, Math.min(questionCount, availableCount)) : 0;
        validateSetup();
    }

    function validateSetup() {
        errorMessage = "";
        if (isArticle) {
            appStateManager.canStartArticleQuiz(
                        selectedGroupIds, selectedLearningStates, questionCount);
        } else {
            appStateManager.canStartTranslationQuiz(selectedGroupIds, selectedPartsOfSpeech,
                                                    selectedLearningStates, questionCount, direction);
        }
        if (appStateManager.lastError) {
            errorMessage = appStateManager.lastError;
        }
    }

    function selectGroup(groupId) {
        selectedGroupIds = toggled(selectedGroupIds, groupId);
        refreshAvailability();
    }

    function selectPartOfSpeech(partOfSpeech) {
        selectedPartsOfSpeech = toggled(selectedPartsOfSpeech, partOfSpeech);
        loadGroups();
        refreshAvailability();
    }

    function selectLearningState(learningState) {
        selectedLearningStates = toggled(selectedLearningStates, learningState);
        loadGroups();
        refreshAvailability();
    }

    function selectQuestionCount(count) {
        questionCount = availableCount > 0 ? Math.max(1, Math.min(Math.round(count), availableCount)) : 0;
        validateSetup();
    }

    function selectDirection(value) {
        direction = value;
        validateSetup();
    }

    function startQuiz() {
        var started = isArticle
                ? appStateManager.startArticleQuiz(
                      selectedGroupIds, selectedLearningStates, questionCount)
                : appStateManager.startTranslationQuiz(selectedGroupIds, selectedPartsOfSpeech,
                                                       selectedLearningStates, questionCount, direction);
        if (!started) {
            errorMessage = appStateManager.lastError || "Unable to start quiz.";
        }
    }

    Item {
        Layout.fillWidth: true
        Layout.preferredHeight: 54

        Button {
            anchors.left: parent.left
            anchors.verticalCenter: parent.verticalCenter
            width: 42
            height: 42
            onClicked: appStateManager.goQuizHomePage()
            contentItem: IconImage {
                source: Qt.resolvedUrl("../../assets/icons/back_arrow_icon.svg")
                color: root.ink
                sourceSize.width: 14
                sourceSize.height: 22
            }
            background: Item {}
        }
        Text {
            anchors.centerIn: parent
            text: root.isArticle ? "Article quiz custom" : "Quiz custom"
            color: root.ink
            font.pixelSize: 14
            font.weight: Font.DemiBold
        }
    }

    ColumnLayout {
        Layout.fillWidth: true
        Layout.topMargin: 10
        spacing: 14

        Rectangle {
            Layout.fillWidth: true
            Layout.preferredHeight: 62
            radius: 14
            color: "#d9d9d9"

            RowLayout {
                anchors.fill: parent
                anchors.margins: 10
                spacing: 8
                Rectangle {
                    Layout.preferredWidth: 38
                    Layout.preferredHeight: 38
                    radius: 9
                    color: "#f4f4f4"
                    Text {
                        anchors.centerIn: parent
                        text: root.isArticle ? "der" : "🌐"
                        color: root.ink
                        font.pixelSize: root.isArticle ? 11 : 20
                        font.weight: Font.Bold
                    }
                }
                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 1
                    Text {
                        Layout.fillWidth: true
                        text: root.isArticle ? "Article" : "Translation"
                        color: root.ink
                        font.pixelSize: 14
                        font.weight: Font.Bold
                    }
                    Text {
                        Layout.fillWidth: true
                        text: root.isArticle ? "Choose der, die, das, or Plural for saved German nouns."
                                             : "Pick the translation in the selected direction."
                        color: root.secondaryInk
                        font.pixelSize: 10
                        elide: Text.ElideRight
                    }
                }
            }
        }

        SetupSection {
            visible: !root.isArticle
            Layout.preferredHeight: visible ? implicitHeight : 0
            title: "Translation direction *"
            Rectangle {
                Layout.fillWidth: true
                Layout.preferredHeight: 38
                radius: 12
                color: root.controlFill
                RowLayout {
                    anchors.fill: parent
                    anchors.margins: 2
                    spacing: 2
                    DirectionButton { Layout.fillWidth: true; label: "Deutsch  →  Native"; value: "german_to_native" }
                    DirectionButton { Layout.fillWidth: true; label: "Native  →  Deutsch"; value: "native_to_german" }
                }
            }
            Text {
                Layout.fillWidth: true
                text: root.direction === "german_to_native"
                      ? "See a German word, choose its native translation."
                      : "See a native word, choose its German translation."
                color: "#aaaaaa"
                font.pixelSize: 9
                horizontalAlignment: Text.AlignHCenter
            }
        }

        SetupSection {
            visible: !root.isArticle
            Layout.preferredHeight: visible ? implicitHeight : 0
            title: "Part of speech"
            Flickable {
                Layout.fillWidth: true
                Layout.preferredHeight: 40
                contentWidth: partRow.implicitWidth
                contentHeight: height
                flickableDirection: Flickable.HorizontalFlick
                boundsBehavior: Flickable.StopAtBounds
                clip: true
                RowLayout {
                    id: partRow
                    height: parent.height
                    spacing: 6
                    Repeater {
                        model: root.partOfSpeechOptions
                        delegate: FilterChip {
                            required property string modelData
                            label: modelData
                            selected: root.contains(root.selectedPartsOfSpeech, modelData)
                            onClicked: root.selectPartOfSpeech(modelData)
                        }
                    }
                }
            }
        }

        SetupSection {
            title: "Group"
            Rectangle {
                Layout.fillWidth: true
                Layout.preferredHeight: root.groupOptions.length > 0 ? Math.min(root.groupOptions.length, 4) * 48 : 58
                radius: 12
                color: root.panel
                clip: true
                ListView {
                    anchors.fill: parent
                    model: root.groupOptions
                    interactive: root.groupOptions.length > 4
                    boundsBehavior: Flickable.StopAtBounds
                    clip: true
                    delegate: Button {
                        id: groupRow
                        required property int index
                        required property var modelData
                        readonly property bool selected: root.contains(root.selectedGroupIds, modelData.id)
                        width: ListView.view.width
                        height: 48
                        onClicked: root.selectGroup(modelData.id)
                        contentItem: RowLayout {
                            spacing: 10
                            CheckCircle { checked: groupRow.selected }
                            Text {
                                Layout.fillWidth: true
                                text: groupRow.modelData.name
                                color: root.ink
                                font.pixelSize: 13
                                elide: Text.ElideRight
                            }
                            Text {
                                text: groupRow.modelData.count + (root.isArticle ? " nouns" : " words")
                                color: "#999999"
                                font.pixelSize: 10
                            }
                        }
                        background: Rectangle {
                            color: groupRow.down ? "#f3f3f3" : "transparent"
                            Rectangle {
                                anchors.left: parent.left
                                anchors.right: parent.right
                                anchors.bottom: parent.bottom
                                anchors.leftMargin: 12
                                anchors.rightMargin: 12
                                height: 1
                                color: root.lineColor
                                visible: groupRow.index < root.groupOptions.length - 1
                            }
                        }
                    }
                    Text {
                        anchors.centerIn: parent
                        visible: root.groupOptions.length === 0
                        text: "No saved groups yet."
                        color: root.secondaryInk
                        font.pixelSize: 12
                    }
                }
            }
            Text {
                Layout.fillWidth: true
                text: root.isArticle
                      ? "Select specific groups or leave all unselected to include every eligible noun."
                      : "Select specific groups or leave all unselected to include every eligible word."
                color: "#aaaaaa"
                font.pixelSize: 9
                horizontalAlignment: Text.AlignHCenter
                wrapMode: Text.WordWrap
            }
        }

        SetupSection {
            title: "Number of questions"
            Rectangle {
                Layout.fillWidth: true
                Layout.preferredHeight: 100
                radius: 12
                color: root.panel
                ColumnLayout {
                    anchors.fill: parent
                    anchors.margins: 14
                    spacing: 6
                    RowLayout {
                        Layout.fillWidth: true
                        Text { Layout.fillWidth: true; text: "Questions"; color: root.ink; font.pixelSize: 13; font.weight: Font.DemiBold }
                        Text { text: String(root.questionCount); color: root.ink; font.pixelSize: 18; font.weight: Font.Bold }
                    }
                    Slider {
                        id: questionSlider
                        Layout.fillWidth: true
                        from: 1
                        to: Math.max(1, root.availableCount)
                        value: Math.max(1, root.questionCount)
                        stepSize: 1
                        snapMode: Slider.SnapAlways
                        enabled: root.availableCount > 0
                        onMoved: root.selectQuestionCount(value)
                        background: Rectangle {
                            x: questionSlider.leftPadding
                            y: questionSlider.topPadding + questionSlider.availableHeight / 2 - height / 2
                            width: questionSlider.availableWidth
                            height: 3
                            radius: 2
                            color: "#d3d3d3"
                            Rectangle { width: parent.width * questionSlider.visualPosition; height: parent.height; radius: 2; color: root.ink }
                        }
                        handle: Rectangle {
                            x: questionSlider.leftPadding + questionSlider.visualPosition * (questionSlider.availableWidth - width)
                            y: questionSlider.topPadding + questionSlider.availableHeight / 2 - height / 2
                            width: 13
                            height: 13
                            radius: 7
                            color: root.ink
                        }
                    }
                    RowLayout {
                        Layout.fillWidth: true
                        Text { Layout.fillWidth: true; text: root.availableCount > 0 ? "1" : "0"; color: "#999999"; font.pixelSize: 9 }
                        Text { text: String(root.availableCount); color: "#999999"; font.pixelSize: 9 }
                    }
                }
            }
            Text {
                Layout.fillWidth: true
                text: root.availableCount + (root.isArticle ? " distinct nouns available · " : " distinct words available · ")
                      + root.questionCount + " selected"
                color: "#aaaaaa"
                font.pixelSize: 9
                horizontalAlignment: Text.AlignHCenter
            }
        }

        SetupSection {
            title: "Select content"
            Rectangle {
                Layout.fillWidth: true
                Layout.preferredHeight: root.learningStateOptions.length * 48
                radius: 12
                color: root.panel
                ColumnLayout {
                    anchors.fill: parent
                    spacing: 0
                    Repeater {
                        model: root.learningStateOptions
                        delegate: Button {
                            id: stateRow
                            required property int index
                            required property var modelData
                            readonly property bool selected: root.contains(root.selectedLearningStates, modelData.key)
                            Layout.fillWidth: true
                            Layout.fillHeight: true
                            onClicked: root.selectLearningState(modelData.key)
                            contentItem: RowLayout {
                                spacing: 8
                                ColumnLayout {
                                    Layout.fillWidth: true
                                    spacing: 0
                                    Text { text: stateRow.modelData.title; color: root.ink; font.pixelSize: 12 }
                                    Text { text: stateRow.modelData.description; color: "#aaaaaa"; font.pixelSize: 9 }
                                }
                                CheckCircle { checked: stateRow.selected }
                            }
                            background: Rectangle {
                                color: stateRow.down ? "#f3f3f3" : "transparent"
                                Rectangle {
                                    anchors.left: parent.left
                                    anchors.right: parent.right
                                    anchors.bottom: parent.bottom
                                    anchors.leftMargin: 10
                                    anchors.rightMargin: 10
                                    height: 1
                                    color: root.lineColor
                                    visible: stateRow.index < root.learningStateOptions.length - 1
                                }
                            }
                        }
                    }
                }
            }
            Text {
                Layout.fillWidth: true
                text: "Mix the learning states you want to practise."
                color: "#aaaaaa"
                font.pixelSize: 9
                horizontalAlignment: Text.AlignHCenter
            }
        }

        SetupSection {
            visible: root.isArticle
            Layout.preferredHeight: visible ? implicitHeight : 0
            title: "Repeat correct answers"
            Rectangle {
                Layout.fillWidth: true
                Layout.preferredHeight: 62
                radius: 12
                color: root.panel
                RowLayout {
                    anchors.fill: parent
                    anchors.margins: 12
                    spacing: 10
                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: 1
                        Text { text: "Repeat Correct Answers"; color: root.ink; font.pixelSize: 12 }
                        Text {
                            Layout.fillWidth: true
                            text: "Not used by the current choice-based Article Quiz."
                            color: "#aaaaaa"
                            font.pixelSize: 9
                            wrapMode: Text.WordWrap
                        }
                    }
                    Switch { checked: false; enabled: false }
                }
            }
        }

        Text {
            visible: root.errorMessage.length > 0
            Layout.fillWidth: true
            text: root.errorMessage
            color: root.errorColor
            font.pixelSize: 11
            horizontalAlignment: Text.AlignHCenter
            wrapMode: Text.WordWrap
        }

        Button {
            id: beginButton
            objectName: "translationQuizBeginButton"
            Layout.fillWidth: true
            Layout.preferredHeight: 50
            enabled: root.canStartSelectedQuiz
            text: "Begin"
            onClicked: root.startQuiz()
            contentItem: Text {
                text: beginButton.text
                color: "white"
                font.pixelSize: 14
                font.weight: Font.DemiBold
                horizontalAlignment: Text.AlignHCenter
                verticalAlignment: Text.AlignVCenter
            }
            background: Rectangle {
                radius: 18
                color: beginButton.enabled ? "#8d8d8d" : "#c9c9c9"
                Behavior on color { ColorAnimation { duration: 120 } }
            }
        }

        Button {
            id: savePresetButton
            visible: root.isArticle
            Layout.fillWidth: true
            Layout.preferredHeight: visible ? 42 : 0
            enabled: false
            text: "Save as preset"
            contentItem: Text {
                text: savePresetButton.text
                color: "#999999"
                font.pixelSize: 13
                horizontalAlignment: Text.AlignHCenter
                verticalAlignment: Text.AlignVCenter
            }
            background: Rectangle {
                radius: 18
                color: "transparent"
                border.color: "#999999"
                border.width: 1
            }
        }
    }

    component SetupSection: ColumnLayout {
        id: section
        property string title: ""
        Layout.fillWidth: true
        spacing: 6
        Text { Layout.fillWidth: true; text: section.title; color: "#8f8f8f"; font.pixelSize: 10 }
    }

    component DirectionButton: Button {
        id: directionButton
        required property string label
        required property string value
        readonly property bool selected: root.direction === value
        Layout.fillHeight: true
        onClicked: root.selectDirection(value)
        contentItem: Text {
            text: directionButton.label
            color: root.ink
            font.pixelSize: 9
            horizontalAlignment: Text.AlignHCenter
            verticalAlignment: Text.AlignVCenter
        }
        background: Rectangle {
            radius: 10
            color: directionButton.selected ? "#ffffff" : "transparent"
            Behavior on color { ColorAnimation { duration: 120 } }
        }
    }

    component FilterChip: Button {
        id: chip
        required property string label
        required property bool selected
        Layout.preferredWidth: Math.max(72, chipLabel.implicitWidth + 30)
        Layout.preferredHeight: 36
        contentItem: RowLayout {
            spacing: 5
            Text { id: chipLabel; text: chip.label; color: root.ink; font.pixelSize: 10 }
            Text { visible: chip.selected; text: "✓"; color: "#777777"; font.pixelSize: 11; font.weight: Font.Bold }
        }
        background: Rectangle {
            radius: 18
            color: chip.selected ? "#d7d7d7" : "#eeeeee"
            border.color: chip.selected ? "transparent" : "#dfdfdf"
            border.width: 1
            Behavior on color { ColorAnimation { duration: 120 } }
        }
    }

    component CheckCircle: Rectangle {
        required property bool checked
        Layout.preferredWidth: 20
        Layout.preferredHeight: 20
        radius: 10
        color: checked ? "#d0d0d0" : "#d8d8d8"
        Text {
            anchors.centerIn: parent
            visible: parent.checked
            text: "✓"
            color: "#888888"
            font.pixelSize: 12
            font.weight: Font.Bold
        }
    }
}
