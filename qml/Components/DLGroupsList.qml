pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import "DLGroupAppearance.js" as Appearance

ColumnLayout {
    id: root
    property var groups: []
    property bool loading: true
    property bool loaded: false
    property string errorMessage: ""
    property string query: ""
    property real safeBottomPadding: 0
    property var actionGroup: ({})
    readonly property var filteredGroups: groups.filter(g => String(g.name).toLocaleLowerCase().indexOf(query.trim().toLocaleLowerCase()) >= 0)
    spacing: 12
    Component.onCompleted: reloadGroups()
    Connections {
        target: appStateManager
        function onGroupsChanged() { root.reloadGroups() }
    }
    function reloadGroups() {
        loading = true
        // Defer the synchronous local read so unresolved data has a loading state.
        loadTimer.restart()
    }
    Timer {
        id: loadTimer
        interval: 0
        onTriggered: {
            var result = appStateManager.availableGroups()
            root.errorMessage = appStateManager.lastError || ""
            root.loaded = root.errorMessage.length === 0
            if (root.loaded) root.groups = result
            root.loading = false
        }
    }
    function openActions(group) { actionGroup = group; actions.open() }
    RowLayout {
        visible: !root.loading
        Layout.fillWidth: true
        ColumnLayout {
            Layout.fillWidth: true
            Label { Layout.fillWidth: true; text: "Groups"; color: "#484848"; font.pixelSize: 32; font.bold: true }
            Label { Layout.fillWidth: true; text: root.loaded ? root.groups.length + (root.groups.length === 1 ? " group" : " groups") : ""; color: "#888888" }
        }
        Button {
            id: newGroup
            visible: root.loaded && root.groups.length > 0
            text: "New Group  +"
            implicitWidth: 144
            implicitHeight: 44
            onClicked: appStateManager.goGroupEditPage()
            contentItem: Label { text: newGroup.text; font.pixelSize: 14; color: "#111111"; horizontalAlignment: Text.AlignHCenter; verticalAlignment: Text.AlignVCenter }
            background: Rectangle { radius: 22; color: "#ebebeb" }
        }
    }
    TextField {
        objectName: "groupSearch"
        Layout.fillWidth: true; Layout.preferredHeight: 44
        visible: !root.loading && root.loaded && root.groups.length > 0
        placeholderText: "Search the group…"
        Accessible.name: "Search groups"
        leftPadding: 14
        selectByMouse: true
        onTextChanged: root.query = text
        background: Rectangle { radius: 14; color: "white" }
    }
    ColumnLayout {
        objectName: "groupsSkeleton"
        visible: root.loading
        Layout.fillWidth: true
        spacing: 12
        RowLayout {
            Layout.fillWidth: true
            Rectangle { implicitWidth: 90; implicitHeight: 28; radius: 4; color: "#e4e4e4" }
            Item { Layout.fillWidth: true }
            Rectangle { implicitWidth: 120; implicitHeight: 40; radius: 4; color: "#e4e4e4" }
        }
        Rectangle { Layout.fillWidth: true; implicitHeight: 40; radius: 20; color: "#eeeeee" }
        Repeater {
            model: 4
            Rectangle {
                Layout.fillWidth: true; implicitHeight: 96; radius: 24; color: "white"
                RowLayout {
                    anchors.fill: parent; anchors.margins: 18; spacing: 14
                    Rectangle { implicitWidth: 44; implicitHeight: 44; radius: 5; color: "#e4e4e4" }
                    ColumnLayout {
                        Layout.fillWidth: true
                        Rectangle { Layout.fillWidth: true; implicitHeight: 15; radius: 4; color: "#e4e4e4" }
                        Rectangle { Layout.fillWidth: true; implicitHeight: 12; radius: 4; color: "#e4e4e4" }
                    }
                }
            }
        }
    }
    ColumnLayout {
        visible: !root.loading && !root.loaded
        Layout.fillWidth: true
        Label { Layout.fillWidth: true; text: root.errorMessage; wrapMode: Text.WordWrap; color: "#dc3545" }
        Button { text: "Retry"; onClicked: root.reloadGroups() }
    }
    ColumnLayout {
        objectName: "groupsCards"
        visible: !root.loading && root.loaded
        Layout.fillWidth: true
        spacing: 10
        Repeater {
            model: root.filteredGroups
            Item {
                id: card
                required property var modelData
                objectName: "groupCard_" + modelData.id
                Layout.fillWidth: true; implicitHeight: 100
                DLGroupFolder { anchors.fill: parent; accent: Appearance.color(card.modelData) }
                MouseArea {
                    anchors.fill: parent
                    Accessible.name: "Open " + card.modelData.name
                    onClicked: appStateManager.goGroupDetailsPage(card.modelData.id)
                }
                RowLayout {
                    anchors.fill: parent; anchors.margins: 18; spacing: 20
                    Rectangle {
                        implicitWidth: 50; implicitHeight: 50; radius: 25; color: Appearance.color(card.modelData)
                        Label { anchors.centerIn: parent; text: Appearance.glyph(card.modelData.icon_key); color: "white"; font.pixelSize: 26 }
                    }
                    ColumnLayout {
                        Layout.fillWidth: true; Layout.topMargin: 20; spacing: 4
                        Label { Layout.fillWidth: true; text: card.modelData.name; font.pixelSize: 15; elide: Text.ElideRight; font.bold: true; color: "#111111" }
                        Label { text: Number(card.modelData.word_count || 0) + " words"; color: Appearance.color(card.modelData); font.pixelSize: 11 }
                    }
                    ToolButton {
                        z: 1
                        objectName: "groupActions_" + card.modelData.id
                        text: "⋮"; font.pixelSize: 26
                        Layout.preferredWidth: 40; Layout.topMargin: 20
                        background: Rectangle { radius: 20; color: parent.down ? "#dddddd" : "transparent" }
                        Accessible.name: "Manage " + card.modelData.name
                        onClicked: root.openActions(card.modelData)
                    }
                }
            }
        }
    }
    Label {
        objectName: "noMatchingGroups"
        visible: !root.loading && root.loaded && root.groups.length > 0 && root.filteredGroups.length === 0
        Layout.fillWidth: true; text: "No matching groups"; horizontalAlignment: Text.AlignHCenter; color: "#888888"
    }
    ColumnLayout {
        objectName: "emptyGroups"
        visible: !root.loading && root.loaded && root.groups.length === 0
        Layout.fillWidth: true; Layout.topMargin: 64; spacing: 20
        Rectangle {
            Layout.alignment: Qt.AlignHCenter
            implicitWidth: 136; implicitHeight: 136; radius: 22; color: "#dddddd"
            Label { anchors.centerIn: parent; text: "▱"; font.pixelSize: 72; color: "#f6f6f6" }
        }
        Label { Layout.fillWidth: true; text: "No groups yet"; font.pixelSize: 22; font.bold: true; color: "#484848"; horizontalAlignment: Text.AlignHCenter }
        Label { Layout.fillWidth: true; text: "Create your first group to organize vocabulary by topic, trip, course, or goal."; wrapMode: Text.WordWrap; horizontalAlignment: Text.AlignHCenter; color: "#888888" }
        Button {
            id: emptyAdd
            Layout.alignment: Qt.AlignHCenter; implicitHeight: 48; implicitWidth: 150
            text: "Add Group  +"
            onClicked: appStateManager.goGroupEditPage()
            contentItem: Label { text: emptyAdd.text; color: "white"; horizontalAlignment: Text.AlignHCenter; verticalAlignment: Text.AlignVCenter }
            background: Rectangle { radius: 24; color: "#858585" }
        }
    }
    Popup {
        id: actions
        objectName: "groupActionsSheet"
        parent: Overlay.overlay
        width: Math.min(640, parent ? parent.width : 360)
        x: parent ? (parent.width - width) / 2 : 0
        y: parent ? parent.height - height : 0
        modal: true; focus: true; padding: 22; bottomPadding: 22 + root.safeBottomPadding
        background: Rectangle { radius: 28; color: "#f6f6f6" }
        contentItem: ColumnLayout {
            spacing: 12
            Rectangle { Layout.alignment: Qt.AlignHCenter; implicitWidth: 10; implicitHeight: 10; radius: 5; color: "#dddddd" }
            RowLayout {
                Layout.fillWidth: true; spacing: 18; Layout.bottomMargin: 10
                Rectangle {
                    implicitWidth: 50; implicitHeight: 50; radius: 25; color: Appearance.color(root.actionGroup)
                    Label { anchors.centerIn: parent; text: Appearance.glyph(root.actionGroup.icon_key); color: "white"; font.pixelSize: 26 }
                }
                ColumnLayout {
                    Layout.fillWidth: true
                    Label { Layout.fillWidth: true; text: root.actionGroup.name || ""; elide: Text.ElideRight; font.bold: true }
                    Label { text: Number(root.actionGroup.word_count || 0) + " words"; color: Appearance.color(root.actionGroup); font.pixelSize: 11 }
                }
            }
            Button {
                objectName: "pendingAddWord"
                Layout.fillWidth: true; implicitHeight: 48
                text: "+  Add word"
                enabled: String(root.actionGroup.id || "").length > 0
                onClicked: {
                    var groupId = root.actionGroup.id
                    actions.close()
                    appStateManager.goAddWordForGroup(groupId)
                }
                background: Rectangle { radius: 14; color: "white" }
            }
            Button {
                objectName: "editGroupAction"
                Layout.fillWidth: true; implicitHeight: 48
                text: "Edit  ›"
                onClicked: { actions.close(); appStateManager.goGroupEditPage(root.actionGroup.id) }
                background: Rectangle { radius: 14; color: "white" }
            }
        }
    }
}
