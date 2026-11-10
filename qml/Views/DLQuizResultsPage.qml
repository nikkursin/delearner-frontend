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
    pagePadding: 20
    pageTopPadding: 0
    pageBottomPadding: 24

    property var result: ({})

    readonly property int correctCount: Math.max(0, Number(result.correct || 0))
    readonly property int wrongCount: Math.max(0, Number(result.wrong || 0))
    readonly property int answeredCount: correctCount + wrongCount
    readonly property int accuracy: answeredCount > 0
                                            ? Math.round((correctCount * 100) / answeredCount)
                                            : 0
    readonly property string scoreTier: result.scoreTier || scoreTierFor(accuracy)
    readonly property color success: "#54b50a"
    readonly property color error: "#e3262e"
    readonly property color track: "#dddddd"
    readonly property color practiceAccent: "#ef5b3f"
    readonly property color goodAccent: "#ef9b22"
    readonly property color excellentAccent: "#54b50a"
    readonly property color accent: scoreTier === "practice"
                                            ? practiceAccent
                                            : (scoreTier === "good" ? goodAccent : excellentAccent)

    Component.onCompleted: result = appStateManager.quizResult()

    function scoreTierFor(accuracy) {
        return accuracy <= 40 ? "practice" : (accuracy <= 80 ? "good" : "excellent");
    }

    function resultTitle() {
        return ({
            practice: "Keep Practicing",
            good: "Good Job!",
            excellent: "Excellent!"
        })[scoreTier];
    }

    function resultSubtitle() {
        return ({
            practice: "You completed the quiz. Review the misses and give it another round.",
            good: "You completed the quiz. You're doing great. Keep it up.",
            excellent: "You completed the quiz. You've mastered this session."
        })[scoreTier];
    }

    function retryQuiz() {
        appStateManager.retryQuiz();
    }

    function backHome() {
        appStateManager.resetQuiz();
        appStateManager.goQuizHomePage();
    }

    Item {
        Layout.fillWidth: true
        Layout.preferredHeight: 58

        Button {
            objectName: "quizResultsBack"

            anchors {
                left: parent.left
                verticalCenter: parent.verticalCenter
            }
            width: 42
            height: 42
            onClicked: root.backHome()

            contentItem: IconImage {
                anchors.centerIn: parent
                source: Qt.resolvedUrl("../../assets/icons/back_arrow_icon.svg")
                width: 12
                height: 20
                color: "#1e1e1e"
            }

            background: Item {}
        }
    }

    ColumnLayout {
        Layout.fillWidth: true
        Layout.maximumWidth: 560
        Layout.alignment: Qt.AlignHCenter
        Layout.topMargin: Math.max(6, Math.min(20, root.height * 0.025))
        spacing: 0

        Item {
            Layout.alignment: Qt.AlignHCenter
            Layout.preferredWidth: 170
            Layout.preferredHeight: 170

            Canvas {
                id: scoreRing

                anchors.fill: parent
                antialiasing: true

                onPaint: {
                    var context = getContext("2d");
                    var center = width / 2;
                    var radius = Math.max(0, center - 15);
                    var start = -Math.PI / 2;
                    var finish = start + (Math.PI * 2 * root.accuracy / 100);
                    context.clearRect(0, 0, width, height);
                    context.lineWidth = 13;
                    context.lineCap = "round";
                    context.strokeStyle = root.track;
                    context.beginPath();
                    context.arc(center, height / 2, radius, 0, Math.PI * 2);
                    context.stroke();
                    if (root.accuracy > 0) {
                        context.strokeStyle = root.accent;
                        context.beginPath();
                        context.arc(center, height / 2, radius, start, finish);
                        context.stroke();
                    }
                }

                Connections {
                    target: root

                    function onAccuracyChanged() {
                        scoreRing.requestPaint();
                    }

                    function onAccentChanged() {
                        scoreRing.requestPaint();
                    }
                }
            }

            Rectangle {
                anchors.centerIn: parent
                width: 116
                height: 116
                radius: 58
                color: "#ffffff"

                Text {
                    objectName: "quizResultsPercentage"

                    anchors.centerIn: parent
                    text: root.accuracy + "%"
                    color: "#4b4b4b"
                    font.pixelSize: 25
                    font.weight: Font.DemiBold
                }
            }
        }

        Text {
            objectName: "quizResultsTitle"

            Layout.fillWidth: true
            Layout.topMargin: 28
            text: root.resultTitle()
            color: "#4b4b4b"
            horizontalAlignment: Text.AlignHCenter
            wrapMode: Text.WordWrap
            font.pixelSize: Math.max(30, Math.min(38, root.width * 0.09))
            font.weight: Font.ExtraBold
        }

        Text {
            objectName: "quizResultsSubtitle"

            Layout.fillWidth: true
            Layout.leftMargin: Math.min(24, root.width * 0.04)
            Layout.rightMargin: Math.min(24, root.width * 0.04)
            Layout.topMargin: 10
            text: root.resultSubtitle()
            color: "#858585"
            horizontalAlignment: Text.AlignHCenter
            wrapMode: Text.WordWrap
            font.pixelSize: 15
            lineHeight: 1.22
        }

        RowLayout {
            Layout.fillWidth: true
            Layout.topMargin: 22
            spacing: 12

            ResultCard {
                objectName: "quizResultsCorrect"
                label: "Correct"
                value: String(root.correctCount)
                accentColor: root.success
            }

            ResultCard {
                objectName: "quizResultsWrong"
                label: "Wrong"
                value: String(root.wrongCount)
                accentColor: root.error
            }
        }

        RowLayout {
            Layout.fillWidth: true
            Layout.topMargin: Math.max(34, Math.min(76, root.height * 0.09))
            spacing: 12

            ResultButton {
                objectName: "quizResultsRetry"
                visible: root.accuracy <= 80
                label: "Retry"
                outlined: true
                onClicked: root.retryQuiz()
            }

            ResultButton {
                objectName: "quizResultsContinue"
                label: "Continue"
                onClicked: root.backHome()
            }
        }
    }

    component ResultCard: Rectangle {
        id: resultCard

        property string label: ""
        property string value: "0"
        property color accentColor: root.accent

        Layout.fillWidth: true
        Layout.preferredHeight: 76
        radius: 16
        color: "#ffffff"

        Column {
            anchors.centerIn: parent
            width: parent.width - 16
            spacing: 3

            Text {
                width: parent.width
                text: resultCard.value
                color: resultCard.accentColor
                horizontalAlignment: Text.AlignHCenter
                font.pixelSize: 24
                font.weight: Font.Bold
                elide: Text.ElideRight
            }

            Text {
                width: parent.width
                text: resultCard.label
                color: "#4b4b4b"
                horizontalAlignment: Text.AlignHCenter
                font.pixelSize: 11
                font.weight: Font.Medium
                elide: Text.ElideRight
            }
        }
    }

    component ResultButton: Button {
        id: resultButton

        property string label: ""
        property bool outlined: false

        Layout.fillWidth: true
        Layout.preferredHeight: 52
        text: label
        font.pixelSize: 14
        font.weight: Font.DemiBold

        contentItem: Text {
            text: resultButton.text
            color: resultButton.outlined ? "#858585" : "#ffffff"
            horizontalAlignment: Text.AlignHCenter
            verticalAlignment: Text.AlignVCenter
            font: resultButton.font
            elide: Text.ElideRight
        }

        background: Rectangle {
            radius: 22
            color: resultButton.outlined ? "transparent" : "#929090"
            border.width: resultButton.outlined ? 1.5 : 0
            border.color: "#929090"
        }
    }
}
