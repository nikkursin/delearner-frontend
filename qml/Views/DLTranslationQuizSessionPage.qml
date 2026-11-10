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
    pageBackground: "#f5f5f5"
    pagePadding: 15
    pageTopPadding: 0
    pageBottomPadding: 20

    property var question: ({})
    property var progress: ({})
    property string errorMessage: ""

    readonly property color ink: "#4b4b4b"
    readonly property color lineColor: "#dddddd"
    readonly property color success: "#22b744"
    readonly property color error: "#ff493d"
    readonly property color continueColor: "#929090"

    Component.onCompleted: refreshQuizState()

    Connections {
        target: appStateManager

        function onQuizStateChanged() {
            root.refreshQuizState();
        }
    }

    function refreshQuizState() {
        question = appStateManager.currentQuizQuestion();
        progress = appStateManager.quizProgress();
        errorMessage = appStateManager.lastError || "";
    }

    function submitAnswer(answer) {
        if (Boolean(question.isAnswered)) {
            return;
        }

        question = appStateManager.submitQuizAnswer(answer);
        progress = appStateManager.quizProgress();
        errorMessage = appStateManager.lastError || "";
    }

    function continueQuiz() {
        appStateManager.nextQuizQuestion();
        refreshQuizState();
    }

    function exitQuiz() {
        appStateManager.resetQuiz();
        appStateManager.goQuizHomePage();
    }

    function progressRatio() {
        var total = Number(progress.total || 0);
        var number = Number(progress.number || 0);
        return total > 0 ? Math.max(0, Math.min(1, number / total)) : 0;
    }

    function optionOutline(option) {
        if (!Boolean(question.isAnswered)) {
            return "transparent";
        }

        if (question.answer === option) {
            return success;
        }

        return question.selectedAnswer === option ? error : lineColor;
    }

    QuizHeader {
        titleText: "Translation"
    }

    ColumnLayout {
        Layout.fillWidth: true
        Layout.topMargin: 12
        spacing: 0

        ProgressBlock {}

        Text {
            objectName: "translationQuizPrompt"

            Layout.fillWidth: true
            Layout.topMargin: Math.max(34, Math.min(58, root.height * 0.075))
            text: root.question.prompt || ""
            color: root.ink
            horizontalAlignment: Text.AlignHCenter
            wrapMode: Text.WordWrap
            maximumLineCount: 2
            elide: Text.ElideRight
            font.pixelSize: 25
            font.weight: Font.DemiBold
        }

        Text {
            visible: root.errorMessage.length > 0
            Layout.fillWidth: true
            Layout.topMargin: 12
            text: root.errorMessage
            color: root.error
            horizontalAlignment: Text.AlignHCenter
            wrapMode: Text.WordWrap
            font.pixelSize: 13
            font.weight: Font.DemiBold
        }

        ColumnLayout {
            Layout.fillWidth: true
            Layout.topMargin: Math.max(36, Math.min(54, root.height * 0.065))
            spacing: 7

            Repeater {
                model: root.question.options || []

                delegate: TranslationOption {
                    required property string modelData

                    text: modelData
                    outlineColor: root.optionOutline(modelData)
                    enabled: !Boolean(root.question.isAnswered)
                    onClicked: root.submitAnswer(modelData)
                }
            }
        }

        Text {
            objectName: "translationQuizFeedback"

            visible: Boolean(root.question.isAnswered)
            Layout.fillWidth: true
            Layout.topMargin: 14
            text: root.question.feedback || ""
            color: root.question.isCorrect ? root.success : root.error
            horizontalAlignment: Text.AlignHCenter
            wrapMode: Text.WordWrap
            font.pixelSize: 15
            font.weight: Font.DemiBold
        }

        ContinueButton {
            objectName: "translationQuizContinue"

            visible: Boolean(root.question.isAnswered)
            Layout.topMargin: 14
            text: (root.progress.number || 0) >= (root.progress.total || 0) ? "Show Results" : "Next Question"
            onClicked: root.continueQuiz()
        }
    }

    component QuizHeader: Item {
        id: quizHeader

        property string titleText: ""

        Layout.fillWidth: true
        Layout.preferredHeight: 58

        Button {
            objectName: "translationQuizBack"

            anchors {
                left: parent.left
                verticalCenter: parent.verticalCenter
            }
            width: 34
            height: 42
            onClicked: root.exitQuiz()

            contentItem: IconImage {
                anchors.centerIn: parent
                source: Qt.resolvedUrl("../../assets/icons/back_arrow_icon.svg")
                width: 12
                height: 18
                color: "#1e1e1e"
            }

            background: Item {}
        }

        Text {
            anchors.centerIn: parent
            text: quizHeader.titleText
            color: "#151515"
            font.pixelSize: 13
            font.weight: Font.DemiBold
        }

        Rectangle {
            anchors {
                left: parent.left
                right: parent.right
                bottom: parent.bottom
            }
            height: 1
            color: root.lineColor
        }
    }

    component ProgressBlock: ColumnLayout {
        Layout.fillWidth: true
        spacing: 4

        Rectangle {
            objectName: "translationQuizProgressTrack"

            Layout.fillWidth: true
            Layout.preferredHeight: 4
            radius: 2
            color: "#d9d9d9"
            clip: true

            Rectangle {
                objectName: "translationQuizProgressFill"

                anchors {
                    left: parent.left
                    top: parent.top
                    bottom: parent.bottom
                }
                width: parent.width * root.progressRatio()
                radius: 2
                color: "#303030"

                Behavior on width {
                    NumberAnimation {
                        duration: 120
                        easing.type: Easing.OutCubic
                    }
                }
            }
        }

        Text {
            objectName: "translationQuizProgressText"

            Layout.fillWidth: true
            text: (root.progress.number || 0) + " of " + (root.progress.total || 0)
            color: "#8e8e8e"
            horizontalAlignment: Text.AlignHCenter
            font.pixelSize: 8
        }
    }

    component TranslationOption: Button {
        id: optionButton

        objectName: "translationOption_" + text

        property color outlineColor: "transparent"

        Layout.fillWidth: true
        Layout.preferredHeight: 36
        opacity: 1
        font.pixelSize: 13
        font.weight: Font.Medium

        contentItem: Text {
            leftPadding: 14
            rightPadding: 14
            text: optionButton.text
            color: "#151515"
            horizontalAlignment: Text.AlignHCenter
            verticalAlignment: Text.AlignVCenter
            wrapMode: Text.WordWrap
            maximumLineCount: 2
            elide: Text.ElideRight
            font: optionButton.font
        }

        background: Rectangle {
            radius: 9
            color: "#ffffff"
            border.color: optionButton.outlineColor
            border.width: optionButton.outlineColor === "transparent" ? 0 : 1

            Behavior on border.color {
                ColorAnimation {
                    duration: 120
                }
            }
        }
    }

    component ContinueButton: Button {
        id: continueButton

        Layout.fillWidth: true
        Layout.preferredHeight: 42
        font.pixelSize: 13
        font.weight: Font.Medium

        contentItem: Text {
            text: continueButton.text
            color: "#ffffff"
            horizontalAlignment: Text.AlignHCenter
            verticalAlignment: Text.AlignVCenter
            font: continueButton.font
        }

        background: Rectangle {
            radius: 12
            color: root.continueColor
        }
    }
}
