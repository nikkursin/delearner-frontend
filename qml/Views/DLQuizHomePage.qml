pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import "../Components"

DLAppPage {
    id: root

    title: ""
    showHeader: false
    activeTab: "quiz"
    pageBackground: "#f4f4f4"
    pageBottomPadding: 24

    property var homeData: ({ counts: ({ hard: 0, learning: 0, mastered: 0 }), words: [], modes: [] })
    property var selectedMode: ({})
    property string errorMessage: ""

    readonly property color textColor: "#3f3f3f"
    readonly property color mutedText: "#8c8c8c"
    readonly property color panel: "#ffffff"
    readonly property color card: "#dddddd"
    readonly property color hardColor: "#ee2600"
    readonly property color learningColor: "#ffbd2e"
    readonly property color masteredColor: "#79b83e"
    readonly property var quizCards: [
        { type: "translation", title: "Translation", description: "Pick the native translation for each German word.", symbol: "A" },
        { type: "article", title: "Article", description: "Choose der, die, das or Plural for saved German nouns.", symbol: "der" },
        { type: "examples", title: "Examples", description: "Practice writing full sentences from your saved examples.", symbol: "↪", placeholder: true },
        { type: "writing", title: "Writing", description: "Practice active recall by typing German from your native language.", symbol: "⌨", placeholder: true }
    ]

    Component.onCompleted: reloadHome()

    Connections {
        target: appStateManager
        function onWordsChanged() { root.reloadHome() }
    }

    function reloadHome() {
        homeData = appStateManager.quizHomeData()
        errorMessage = appStateManager.lastError || ""
    }

    function activeMode(type) {
        var modes = homeData.modes || []
        for (var i = 0; i < modes.length; ++i) {
            if (modes[i].type === type)
                return modes[i]
        }
        return ({ type: type, available: false, availableCount: 0 })
    }

    function modeCard(card) {
        if (card.placeholder)
            return card
        var active = activeMode(card.type)
        return {
            type: card.type,
            title: card.title,
            description: card.description,
            symbol: card.symbol,
            placeholder: false,
            available: active.available,
            availableCount: active.availableCount,
            unavailableReason: active.unavailableReason
        }
    }

    function beginMode(mode) {
        if (mode.placeholder)
            return
        if (!mode.available) {
            errorMessage = mode.unavailableReason || "Not enough words for this quiz."
            return
        }
        if (!appStateManager.startDefaultQuiz(mode.type))
            errorMessage = appStateManager.lastError || "Unable to start this quiz."
    }

    function openActions(mode) {
        if (mode.placeholder)
            return
        selectedMode = mode
        modeActions.open()
    }

    function clearScore(wordId) {
        if (!appStateManager.clearQuizScore(wordId)) {
            errorMessage = appStateManager.lastError || "Unable to clear this score."
            return
        }
        errorMessage = ""
    }

    function articleColor(article) {
        if (article === "der") return "#303ec4"
        if (article === "die") return "#d52aa0"
        if (article === "das") return "#35a969"
        return "#777777"
    }

    function stateColor(state) {
        if (state === "hard") return hardColor
        if (state === "mastered") return masteredColor
        return learningColor
    }

    Item {
        Layout.fillWidth: true
        Layout.preferredHeight: 78

        Column {
            anchors { left: parent.left; right: parent.right; verticalCenter: parent.verticalCenter }
            spacing: 4
            Text {
                width: parent.width
                text: "Quiz"
                color: root.textColor
                font.pixelSize: 31
                font.weight: Font.Bold
                elide: Text.ElideRight
            }
            Text {
                width: parent.width
                text: "Choose a practice mode and start a session."
                color: root.mutedText
                font.pixelSize: 14
                elide: Text.ElideRight
            }
        }
    }

    ColumnLayout {
        Layout.fillWidth: true
        Layout.topMargin: 8
        spacing: 8

        Repeater {
            model: root.quizCards
            delegate: Rectangle {
                id: modeCard
                required property var modelData
                readonly property var mode: root.modeCard(modelData)

                objectName: "quizMode_" + mode.type
                Layout.fillWidth: true
                Layout.preferredHeight: 66
                radius: 17
                color: modeMouse.pressed && !mode.placeholder ? "#d3d3d3" : root.card
                opacity: mode.placeholder ? 0.72 : 1

                Behavior on color { ColorAnimation { duration: 100 } }

                RowLayout {
                    anchors.fill: parent
                    anchors.margins: 11
                    spacing: 9

                    Rectangle {
                        Layout.preferredWidth: 42
                        Layout.preferredHeight: 42
                        radius: 10
                        color: "#f8f8f8"
                        Text {
                            anchors.centerIn: parent
                            text: modeCard.mode.symbol
                            color: "#222222"
                            font.pixelSize: modeCard.mode.type === "article" ? 11 : 18
                            font.weight: Font.Bold
                        }
                    }

                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: 1
                        Text {
                            Layout.fillWidth: true
                            text: modeCard.mode.title
                            color: "#111111"
                            font.pixelSize: 14
                            font.weight: Font.Bold
                            elide: Text.ElideRight
                        }
                        Text {
                            Layout.fillWidth: true
                            text: modeCard.mode.description
                            color: "#7d7d7d"
                            font.pixelSize: 10
                            wrapMode: Text.WordWrap
                            maximumLineCount: 2
                            elide: Text.ElideRight
                        }
                    }

                    Button {
                        id: actionButton
                        objectName: "quizModeActions_" + modeCard.mode.type
                        Layout.preferredWidth: 36
                        Layout.preferredHeight: 44
                        enabled: !modeCard.mode.placeholder
                        padding: 0
                        text: "⋮"
                        onClicked: root.openActions(modeCard.mode)
                        contentItem: Text {
                            text: actionButton.text
                            color: "#111111"
                            font.pixelSize: 24
                            horizontalAlignment: Text.AlignHCenter
                            verticalAlignment: Text.AlignVCenter
                        }
                        background: Item {}
                    }
                }

                MouseArea {
                    id: modeMouse
                    anchors { fill: parent; rightMargin: 58 }
                    enabled: !modeCard.mode.placeholder
                    onClicked: root.beginMode(modeCard.mode)
                }
            }
        }

        Text {
            visible: root.errorMessage.length > 0
            Layout.fillWidth: true
            Layout.topMargin: 4
            Layout.bottomMargin: 4
            text: root.errorMessage
            color: root.hardColor
            font.pixelSize: 12
            font.weight: Font.DemiBold
            wrapMode: Text.WordWrap
        }
    }

    Text {
        Layout.fillWidth: true
        Layout.topMargin: 14
        Layout.bottomMargin: 8
        text: "STATISTICS"
        color: "#a3a3a3"
        font.pixelSize: 10
    }

    Rectangle {
        Layout.fillWidth: true
        Layout.preferredHeight: 205
        radius: 17
        color: root.panel

        RowLayout {
            anchors { fill: parent; leftMargin: 14; rightMargin: 14; topMargin: 12; bottomMargin: 14 }
            spacing: 12
            StatColumn { label: "Hard"; value: Number((root.homeData.counts || {}).hard || 0); barColor: root.hardColor; heightFactor: 0.56 }
            StatColumn { label: "Learning"; value: Number((root.homeData.counts || {}).learning || 0); barColor: root.learningColor; heightFactor: 0.92 }
            StatColumn { label: "Mastered"; value: Number((root.homeData.counts || {}).mastered || 0); barColor: root.masteredColor; heightFactor: 0.75 }
        }
    }

    Text {
        Layout.fillWidth: true
        Layout.topMargin: 14
        Layout.bottomMargin: 8
        text: "WORDS"
        color: "#a3a3a3"
        font.pixelSize: 10
    }

    Text {
        visible: (root.homeData.words || []).length === 0
        Layout.fillWidth: true
        Layout.topMargin: 14
        Layout.bottomMargin: 24
        text: "Add vocabulary to start practicing."
        color: root.mutedText
        horizontalAlignment: Text.AlignHCenter
        font.pixelSize: 13
    }

    ColumnLayout {
        id: wordCards
        property DLSwipeWordCard activeSwipeRow: null
        visible: (root.homeData.words || []).length > 0
        Layout.fillWidth: true
        spacing: 7

        Repeater {
            model: root.homeData.words || []
            onItemRemoved: (index, item) => item.resetSwipe()
            delegate: DLSwipeWordCard {
                id: wordRow
                required property var modelData

                objectName: "quizWord_" + modelData.id
                Layout.fillWidth: true
                Layout.preferredHeight: 56
                cornerRadius: 17
                actionWidth: 88
                swipeList: wordCards

                actions: Button {
                    id: clearAction
                    objectName: "clearScore_" + wordRow.modelData.id
                    leftInset: -wordRow.cornerRadius
                    padding: 0
                    text: "Clear\nScore"
                    Accessible.name: "Clear score for " + wordRow.modelData.german_word
                    onClicked: {
                        wordRow.settleSwipe(false)
                        root.clearScore(wordRow.modelData.id)
                    }
                    contentItem: Text {
                        text: clearAction.text
                        color: "white"
                        font.pixelSize: 10
                        horizontalAlignment: Text.AlignHCenter
                        verticalAlignment: Text.AlignVCenter
                    }
                    background: Rectangle {
                        color: "#dd3543"
                        topRightRadius: wordRow.cornerRadius
                        bottomRightRadius: wordRow.cornerRadius
                    }
                }

                contentItem: Rectangle {
                    radius: wordRow.cornerRadius
                    color: root.panel
                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: 12
                        anchors.rightMargin: 12
                        spacing: 8

                        Rectangle {
                            visible: String(wordRow.modelData.article || "").length > 0
                            Layout.preferredWidth: articleText.implicitWidth + 12
                            Layout.preferredHeight: 18
                            radius: 9
                            color: root.articleColor(wordRow.modelData.article)
                            Text {
                                id: articleText
                                anchors.centerIn: parent
                                text: wordRow.modelData.article === "plural_only" ? "Pl." : wordRow.modelData.article
                                color: "white"
                                font.pixelSize: 9
                                font.weight: Font.Bold
                            }
                        }

                        ColumnLayout {
                            Layout.fillWidth: true
                            spacing: 1
                            Text {
                                Layout.fillWidth: true
                                text: wordRow.modelData.german_word || ""
                                color: root.textColor
                                font.pixelSize: 14
                                font.weight: Font.DemiBold
                                elide: Text.ElideRight
                            }
                            Text {
                                Layout.fillWidth: true
                                text: wordRow.modelData.native_translation || ""
                                color: root.mutedText
                                font.pixelSize: 10
                                elide: Text.ElideRight
                            }
                        }

                        Item {
                            Layout.preferredWidth: 37
                            Layout.preferredHeight: 37
                            Canvas {
                                anchors.fill: parent
                                visible: wordRow.modelData.success_percent !== undefined && wordRow.modelData.success_percent !== null
                                onPaint: {
                                    var ctx = getContext("2d")
                                    var percent = Number(wordRow.modelData.success_percent || 0)
                                    ctx.reset()
                                    ctx.lineWidth = 2
                                    ctx.strokeStyle = "#dedede"
                                    ctx.beginPath()
                                    ctx.arc(width / 2, height / 2, width / 2 - 3, 0, Math.PI * 2)
                                    ctx.stroke()
                                    ctx.strokeStyle = root.stateColor(wordRow.modelData.learning_state)
                                    ctx.beginPath()
                                    ctx.arc(width / 2, height / 2, width / 2 - 3, -Math.PI / 2,
                                            -Math.PI / 2 + Math.PI * 2 * percent / 100)
                                    ctx.stroke()
                                }
                            }
                            Text {
                                anchors.centerIn: parent
                                text: wordRow.modelData.success_percent === undefined || wordRow.modelData.success_percent === null
                                      ? "New" : wordRow.modelData.success_percent + "%"
                                color: root.mutedText
                                font.pixelSize: 8
                            }
                        }
                    }
                }
            }
        }
    }

    component StatColumn: Item {
        id: stat
        required property string label
        required property int value
        required property color barColor
        required property real heightFactor
        Layout.fillWidth: true
        Layout.fillHeight: true

        Rectangle {
            anchors { left: parent.left; right: parent.right; bottom: statLabel.top; bottomMargin: 7 }
            height: Math.max(72, (parent.height - 34) * stat.heightFactor)
            radius: Math.min(width / 2, 24)
            color: stat.barColor
            Text {
                anchors { horizontalCenter: parent.horizontalCenter; bottom: parent.bottom; bottomMargin: 12 }
                text: String(stat.value)
                color: "white"
                font.pixelSize: 21
                font.weight: Font.DemiBold
            }
        }
        Text {
            id: statLabel
            anchors { horizontalCenter: parent.horizontalCenter; bottom: parent.bottom }
            text: stat.label
            color: stat.barColor
            font.pixelSize: 12
        }
    }

    Popup {
        id: modeActions
        objectName: "quizModeActionsSheet"
        parent: Overlay.overlay
        modal: true
        focus: true
        padding: 0
        width: parent ? parent.width : root.width
        height: Math.min(360, parent ? parent.height * 0.48 : 360)
        x: 0
        y: parent ? parent.height - height : 0
        closePolicy: Popup.CloseOnEscape | Popup.CloseOnPressOutside
        Overlay.modal: Rectangle { color: Qt.rgba(0, 0, 0, 0.36) }

        enter: Transition {
            NumberAnimation { property: "opacity"; from: 0; to: 1; duration: 170; easing.type: Easing.OutCubic }
            NumberAnimation { property: "scale"; from: 0.98; to: 1; duration: 170; easing.type: Easing.OutCubic }
        }
        exit: Transition { NumberAnimation { property: "opacity"; from: 1; to: 0; duration: 120; easing.type: Easing.InCubic } }
        background: Rectangle { color: "#fafafa"; radius: 28 }

        contentItem: ColumnLayout {
            spacing: 9
            Rectangle {
                Layout.alignment: Qt.AlignHCenter
                Layout.topMargin: 8
                Layout.preferredWidth: 11
                Layout.preferredHeight: 11
                radius: 6
                color: "#dddddd"
            }

            RowLayout {
                Layout.fillWidth: true
                Layout.leftMargin: 22
                Layout.rightMargin: 22
                spacing: 10
                Rectangle {
                    Layout.preferredWidth: 48
                    Layout.preferredHeight: 48
                    radius: 11
                    color: "#e1e1e1"
                    Text {
                        anchors.centerIn: parent
                        text: root.selectedMode.symbol || "A"
                        color: "#222222"
                        font.pixelSize: 17
                        font.weight: Font.Bold
                    }
                }
                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 2
                    Text {
                        Layout.fillWidth: true
                        text: root.selectedMode.title || "Quiz"
                        color: "#111111"
                        font.pixelSize: 17
                        font.weight: Font.Bold
                        elide: Text.ElideRight
                    }
                    Text {
                        Layout.fillWidth: true
                        text: Number(root.selectedMode.availableCount || 0) + " words"
                        color: root.mutedText
                        font.pixelSize: 12
                    }
                }
            }

            SheetAction {
                label: "⚙  Custom"
                onTriggered: {
                    modeActions.close()
                    appStateManager.goQuizSetupPage(root.selectedMode.type)
                }
            }
            SheetAction { label: "ⓘ  Report a problem"; onTriggered: modeActions.close() }

            Button {
                id: beginButton
                objectName: "beginDefaultQuiz"
                Layout.fillWidth: true
                Layout.leftMargin: 22
                Layout.rightMargin: 22
                Layout.topMargin: 2
                Layout.bottomMargin: 18
                Layout.preferredHeight: 49
                text: "Begin"
                enabled: root.selectedMode.available === true
                onClicked: {
                    modeActions.close()
                    root.beginMode(root.selectedMode)
                }
                contentItem: Text {
                    text: beginButton.text
                    color: "white"
                    font.pixelSize: 14
                    font.weight: Font.DemiBold
                    horizontalAlignment: Text.AlignHCenter
                    verticalAlignment: Text.AlignVCenter
                }
                background: Rectangle { radius: 24; color: beginButton.enabled ? "#929292" : "#c7c7c7" }
            }
        }
    }

    component SheetAction: Button {
        id: sheetAction
        required property string label
        signal triggered()
        Layout.fillWidth: true
        Layout.leftMargin: 22
        Layout.rightMargin: 22
        Layout.preferredHeight: 49
        padding: 0
        onClicked: triggered()
        contentItem: RowLayout {
            spacing: 8
            Text {
                Layout.fillWidth: true
                Layout.leftMargin: 16
                text: sheetAction.label
                color: "#222222"
                font.pixelSize: 14
                elide: Text.ElideRight
            }
            Text { Layout.rightMargin: 16; text: "›"; color: "#222222"; font.pixelSize: 24 }
        }
        background: Rectangle { radius: 13; color: sheetAction.down ? "#eeeeee" : "#ffffff" }
    }
}
