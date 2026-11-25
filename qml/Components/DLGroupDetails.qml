pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import "DLGroupAppearance.js" as Appearance

ColumnLayout {
    id: root

    property string groupId: ""
    property var group: ({})
    property var groups: []
    property var words: []
    property var actionWord: ({})
    property string moveDestinationId: ""
    property string undoWordId: ""
    property string errorMessage: ""
    property real horizontalOverflowPadding: 0
    property real safeBottomPadding: 0

    readonly property bool loaded: group.id !== undefined && String(group.id).length > 0
    readonly property color accent: loaded ? Appearance.color(group) : "#80b208"

    spacing: 12

    Component.onCompleted: reload()
    onGroupIdChanged: reload()

    Connections {
        target: appStateManager
        function onWordsChanged() { root.reload() }
        function onGroupsChanged() { root.reload() }
    }

    function reload() {
        if (!groupId || groupId.length === 0)
            return
        var available = appStateManager.availableGroups()
        groups = available
        group = ({})
        for (var i = 0; i < available.length; ++i) {
            if (available[i].id === groupId) {
                group = available[i]
                break
            }
        }
        words = loaded ? appStateManager.loadWords("newest", groupId) : []
        errorMessage = appStateManager.lastError || (loaded ? "" : "Group not found.")
    }

    function destinations() {
        return groups.filter(function(candidate) { return candidate.id !== groupId })
    }

    function requestRemove(word) {
        actionWord = word
        removeSheet.open()
    }

    function confirmRemove() {
        var removedId = actionWord.id || ""
        if (!appStateManager.removeWordFromGroup(removedId, groupId)) {
            errorMessage = appStateManager.lastError || "Could not remove the word from this group."
            return
        }
        removeSheet.close()
        undoWordId = removedId
        undoTimer.restart()
        reload()
    }

    function undoRemove() {
        if (!undoWordId)
            return
        if (!appStateManager.addWordToGroup(undoWordId, groupId)) {
            errorMessage = appStateManager.lastError || "Could not restore the group membership."
            return
        }
        undoWordId = ""
        undoTimer.stop()
        reload()
    }

    function requestMove(word) {
        actionWord = word
        moveDestinationId = ""
        moveSheet.open()
    }

    function confirmMove() {
        if (!moveDestinationId)
            return
        if (!appStateManager.moveWordToGroup(actionWord.id || "", groupId, moveDestinationId)) {
            errorMessage = appStateManager.lastError || "Could not move the word."
            return
        }
        moveSheet.close()
        reload()
    }

    function articleColor(article) {
        if (article === "der") return "#1726b5"
        if (article === "die") return "#ca0594"
        if (article === "das") return "#35a969"
        return "#eeeeee"
    }

    function displayPartOfSpeech(value) {
        if (!value) return ""
        return value.charAt(0).toUpperCase() + value.slice(1)
    }

    Timer {
        id: undoTimer
        interval: 6000
        onTriggered: root.undoWordId = ""
    }

    Item {
        id: header
        Layout.fillWidth: true
        Layout.preferredHeight: 54

        Item {
            id: headerShape
            objectName: "groupDetailsHeaderShape"
            x: -root.horizontalOverflowPadding
            width: header.width + (2 * root.horizontalOverflowPadding)
            height: header.height + 8
            clip: true

            Rectangle {
                anchors.fill: parent
                color: root.accent
            }

            Rectangle {
                x: -height / 2
                y: 0
                width: headerShape.width * 0.57
                height: headerShape.height + 28
                radius: height / 2
                color: "#f6f6f6"
            }

            Rectangle {
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.bottom: parent.bottom
                height: 14
                color: "#f6f6f6"
            }
        }

        ToolButton {
            objectName: "groupDetailsBack"
            anchors.left: parent.left
            anchors.verticalCenter: parent.verticalCenter
            width: 48
            height: 48
            text: "‹"
            font.pixelSize: 34
            Accessible.name: "Back to groups"
            onClicked: appStateManager.goGroupsPage()
            background: Item {}
        }

        Button {
            id: pendingAddWord
            objectName: "groupDetailsAddWord"
            anchors.right: parent.right
            anchors.top: parent.top
            width: 98
            height: 42
            visible: root.loaded
            enabled: root.loaded
            text: "+"
            Accessible.name: "Add word to " + (root.group.name || "group")
            onClicked: appStateManager.goAddWordForGroup(root.groupId)
            contentItem: Text {
                text: pendingAddWord.text
                color: "#222222"
                horizontalAlignment: Text.AlignHCenter
                verticalAlignment: Text.AlignVCenter
                font.pixelSize: 24
            }
            background: Rectangle { radius: 21; color: "#f7f7f7" }
        }
    }

    RowLayout {
        visible: root.loaded
        Layout.fillWidth: true
        spacing: 12

        Rectangle {
            Layout.preferredWidth: 56
            Layout.preferredHeight: 56
            radius: 28
            color: root.accent
            Text {
                anchors.centerIn: parent
                text: Appearance.glyph(root.group.icon_key)
                color: "white"
                font.pixelSize: 28
            }
        }
        ColumnLayout {
            Layout.fillWidth: true
            spacing: 3
            Text {
                objectName: "groupDetailsTitle"
                Layout.fillWidth: true
                text: root.group.name || ""
                color: "#484848"
                font.pixelSize: 32
                font.weight: Font.ExtraBold
                elide: Text.ElideRight
            }
            Text {
                objectName: "groupDetailsCount"
                text: root.words.length + (root.words.length === 1 ? " saved word" : " saved words")
                color: "#888888"
                font.pixelSize: 15
            }
        }
    }

    Text {
        visible: root.errorMessage.length > 0
        Layout.fillWidth: true
        text: root.errorMessage
        color: "#dc3545"
        wrapMode: Text.WordWrap
    }

    ColumnLayout {
        objectName: "emptyGroupDetails"
        visible: root.loaded && root.words.length === 0
        Layout.fillWidth: true
        Layout.topMargin: 38
        spacing: 16

        Rectangle {
            Layout.alignment: Qt.AlignHCenter
            Layout.preferredWidth: 136
            Layout.preferredHeight: 136
            radius: 24
            color: "#dddddd"
            Text { anchors.centerIn: parent; text: "◇"; color: "#f7f7f7"; font.pixelSize: 70 }
        }
        Text {
            Layout.fillWidth: true
            text: "No words yet"
            horizontalAlignment: Text.AlignHCenter
            color: "#484848"
            font.pixelSize: 22
            font.weight: Font.Bold
        }
        Text {
            Layout.fillWidth: true
            text: "Add your first German word to start building your vocabulary."
            horizontalAlignment: Text.AlignHCenter
            wrapMode: Text.WordWrap
            color: "#888888"
            font.pixelSize: 15
        }
        Button {
            objectName: "emptyGroupAddWord"
            Layout.alignment: Qt.AlignHCenter
            Layout.preferredWidth: 170
            Layout.preferredHeight: 48
            text: "Add Word  +"
            enabled: root.loaded
            Accessible.name: "Add first word to " + (root.group.name || "group")
            onClicked: appStateManager.goAddWordForGroup(root.groupId)
            contentItem: Text {
                text: parent.text
                color: "white"
                horizontalAlignment: Text.AlignHCenter
                verticalAlignment: Text.AlignVCenter
            }
            background: Rectangle { radius: 24; color: "#929292" }
        }
    }

    ColumnLayout {
        id: wordCards
        objectName: "groupWords"
        property DLSwipeWordCard activeSwipeRow: null
        visible: root.loaded && root.words.length > 0
        Layout.fillWidth: true
        spacing: 9

        Repeater {
            model: root.words
            onItemRemoved: (index, item) => item.resetSwipe()

            DLSwipeWordCard {
                id: wordRow
                required property var modelData
                objectName: "groupWord_" + modelData.id
                Layout.fillWidth: true
                Layout.preferredHeight: 72
                cornerRadius: 22
                actionWidth: 116
                swipeList: wordCards

                onClicked: appStateManager.openWordDetails(modelData.id)

                actions: Row {
                    Button {
                        objectName: "moveWord_" + wordRow.modelData.id
                        width: wordRow.actionWidth / 2
                        height: parent.height
                        leftInset: -wordRow.cornerRadius
                        text: "⇥"
                        Accessible.name: "Move " + wordRow.modelData.german_word + " to another group"
                        onClicked: {
                            wordRow.settleSwipe(false)
                            root.requestMove(wordRow.modelData)
                        }
                        contentItem: Text { text: parent.text; color: "#666666"; font.pixelSize: 24; horizontalAlignment: Text.AlignHCenter; verticalAlignment: Text.AlignVCenter }
                        background: Rectangle { color: "#e7e7e7" }
                    }
                    Button {
                        objectName: "removeWord_" + wordRow.modelData.id
                        width: wordRow.actionWidth / 2
                        height: parent.height
                        text: "⌫"
                        Accessible.name: "Remove " + wordRow.modelData.german_word + " from group"
                        onClicked: {
                            wordRow.settleSwipe(false)
                            root.requestRemove(wordRow.modelData)
                        }
                        contentItem: Text { text: parent.text; color: "white"; font.pixelSize: 24; horizontalAlignment: Text.AlignHCenter; verticalAlignment: Text.AlignVCenter }
                        background: Rectangle {
                            color: "#dc3545"
                            topRightRadius: wordRow.cornerRadius
                            bottomRightRadius: wordRow.cornerRadius
                        }
                    }
                }

                contentItem: Rectangle {
                    radius: wordRow.cornerRadius
                    color: "white"

                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: 16
                        anchors.rightMargin: 16
                        spacing: 8

                        ColumnLayout {
                            Layout.fillWidth: true
                            spacing: 2
                            RowLayout {
                                spacing: 6
                                Rectangle {
                                    visible: (wordRow.modelData.article || "").length > 0
                                    Layout.preferredWidth: visible ? 40 : 0
                                    Layout.preferredHeight: 20
                                    radius: 10
                                    color: root.articleColor(wordRow.modelData.article || "")
                                    Text { anchors.centerIn: parent; text: wordRow.modelData.article || ""; color: "white"; font.pixelSize: 11; font.weight: Font.Bold }
                                }
                                Text {
                                    Layout.fillWidth: true
                                    text: wordRow.modelData.german_word || ""
                                    color: "#484848"
                                    font.pixelSize: 16
                                    font.weight: Font.Bold
                                    elide: Text.ElideRight
                                }
                            }
                            Text {
                                Layout.fillWidth: true
                                text: wordRow.modelData.native_translation || ""
                                color: "#8a8a8a"
                                font.pixelSize: 12
                                elide: Text.ElideRight
                            }
                        }
                        Rectangle {
                            visible: (wordRow.modelData.part_of_speech || "").length > 0
                            Layout.preferredWidth: Math.max(58, partLabel.implicitWidth + 18)
                            Layout.preferredHeight: 26
                            radius: 13
                            color: "#f1f1f1"
                            Text {
                                id: partLabel
                                anchors.centerIn: parent
                                text: root.displayPartOfSpeech(wordRow.modelData.part_of_speech || "")
                                color: "#888888"
                                font.pixelSize: 11
                            }
                        }
                    }
                }
            }
        }
    }

    Item { Layout.fillHeight: true; Layout.minimumHeight: 12 }

    Rectangle {
        objectName: "groupUndoToast"
        visible: root.undoWordId.length > 0
        Layout.fillWidth: true
        Layout.preferredHeight: 58
        Layout.bottomMargin: root.safeBottomPadding
        radius: 24
        color: "#dedede"

        RowLayout {
            anchors.fill: parent
            anchors.leftMargin: 18
            anchors.rightMargin: 10
            Text { text: "⌫"; font.pixelSize: 22; color: "#222222" }
            Text { Layout.fillWidth: true; text: "Word removed from group."; color: "#484848"; font.pixelSize: 14 }
            Button {
                objectName: "undoGroupRemoval"
                text: "UNDO"
                onClicked: root.undoRemove()
                contentItem: Text { text: parent.text; color: "#5b56ff"; font.pixelSize: 11; horizontalAlignment: Text.AlignHCenter; verticalAlignment: Text.AlignVCenter }
                background: Item {}
            }
            ToolButton { text: "×"; onClicked: root.undoWordId = ""; background: Item {} }
        }
    }

    Popup {
        id: removeSheet
        objectName: "removeFromGroupSheet"
        parent: Overlay.overlay
        modal: true
        focus: true
        width: Math.min(640, parent ? parent.width : 360)
        x: parent ? (parent.width - width) / 2 : 0
        y: parent ? parent.height - height : 0
        padding: 24
        bottomPadding: 24 + root.safeBottomPadding
        closePolicy: Popup.CloseOnEscape
        Overlay.modal: Rectangle { color: Qt.rgba(0, 0, 0, 0.35) }
        background: Rectangle { radius: 30; color: "#f8f8f8" }
        contentItem: ColumnLayout {
            spacing: 16
            Rectangle { Layout.alignment: Qt.AlignHCenter; Layout.preferredWidth: 12; Layout.preferredHeight: 12; radius: 6; color: "#dddddd" }
            Text { Layout.fillWidth: true; text: "Remove from group?"; horizontalAlignment: Text.AlignHCenter; color: "#484848"; font.pixelSize: 22; font.weight: Font.Bold }
            Text { Layout.fillWidth: true; text: "Remove this word from " + (root.group.name || "this group") + "? The word and its other group memberships will be kept."; horizontalAlignment: Text.AlignHCenter; wrapMode: Text.WordWrap; color: "#888888"; font.pixelSize: 15 }
            RowLayout {
                Layout.fillWidth: true
                spacing: 10
                Button { Layout.fillWidth: true; Layout.preferredHeight: 48; text: "Cancel"; onClicked: removeSheet.close(); background: Rectangle { radius: 24; color: "transparent"; border.color: "#888888" } }
                Button {
                    objectName: "confirmGroupRemoval"
                    Layout.fillWidth: true
                    Layout.preferredHeight: 48
                    text: "Remove"
                    onClicked: root.confirmRemove()
                    contentItem: Text {
                        text: parent.text
                        color: "white"
                        horizontalAlignment: Text.AlignHCenter
                        verticalAlignment: Text.AlignVCenter
                    }
                    background: Rectangle { radius: 24; color: "#dc3545" }
                }
            }
        }
    }

    Popup {
        id: moveSheet
        objectName: "moveToGroupSheet"
        parent: Overlay.overlay
        modal: true
        focus: true
        width: Math.min(640, parent ? parent.width : 360)
        x: parent ? (parent.width - width) / 2 : 0
        y: parent ? parent.height - height : 0
        padding: 24
        bottomPadding: 24 + root.safeBottomPadding
        closePolicy: Popup.CloseOnEscape
        Overlay.modal: Rectangle { color: Qt.rgba(0, 0, 0, 0.35) }
        background: Rectangle { radius: 30; color: "#f8f8f8" }
        contentItem: ColumnLayout {
            spacing: 14
            Rectangle { Layout.alignment: Qt.AlignHCenter; Layout.preferredWidth: 12; Layout.preferredHeight: 12; radius: 6; color: "#dddddd" }
            Text { Layout.fillWidth: true; text: "Move to group"; horizontalAlignment: Text.AlignHCenter; color: "#484848"; font.pixelSize: 18; font.weight: Font.Bold }
            Flickable {
                Layout.fillWidth: true
                Layout.preferredHeight: Math.min(root.destinations().length * 64, 264)
                clip: true
                contentWidth: width
                contentHeight: destinationColumn.implicitHeight
                boundsBehavior: Flickable.StopAtBounds

                Column {
                    id: destinationColumn
                    width: parent.width
                    spacing: 8

                    Repeater {
                        model: root.destinations()
                        delegate: Button {
                            id: destination
                            required property var modelData
                            objectName: "moveDestination_" + modelData.id
                            width: destinationColumn.width
                            height: 56
                            onClicked: root.moveDestinationId = modelData.id
                            contentItem: RowLayout {
                                spacing: 12
                                Rectangle {
                                    Layout.preferredWidth: 24; Layout.preferredHeight: 24; radius: 12
                                    color: root.moveDestinationId === destination.modelData.id ? "#cccccc" : "#dddddd"
                                    Text { anchors.centerIn: parent; visible: root.moveDestinationId === destination.modelData.id; text: "✓"; color: "white" }
                                }
                                Text { text: Appearance.glyph(destination.modelData.icon_key); font.pixelSize: 24 }
                                Text { Layout.fillWidth: true; text: destination.modelData.name; color: "#222222"; font.pixelSize: 16; elide: Text.ElideRight }
                                Text { text: Number(destination.modelData.word_count || 0) + " words"; color: "#999999"; font.pixelSize: 11 }
                            }
                            background: Rectangle { radius: 15; color: "white" }
                        }
                    }
                }
            }
            Text { visible: root.destinations().length === 0; Layout.fillWidth: true; text: "Create another group before moving this word."; horizontalAlignment: Text.AlignHCenter; wrapMode: Text.WordWrap; color: "#888888" }
            RowLayout {
                Layout.fillWidth: true
                spacing: 10
                Button { Layout.fillWidth: true; Layout.preferredHeight: 48; text: "Cancel"; onClicked: moveSheet.close(); background: Rectangle { radius: 24; color: "transparent"; border.color: "#888888" } }
                Button {
                    id: moveButton
                    objectName: "confirmMoveToGroup"
                    Layout.fillWidth: true
                    Layout.preferredHeight: 48
                    text: "Move"
                    enabled: root.moveDestinationId.length > 0
                    onClicked: root.confirmMove()
                    contentItem: Text { text: moveButton.text; color: "white"; horizontalAlignment: Text.AlignHCenter; verticalAlignment: Text.AlignVCenter }
                    background: Rectangle { radius: 24; color: moveButton.enabled ? "#8f8f8f" : "#cccccc" }
                }
            }
        }
    }
}
