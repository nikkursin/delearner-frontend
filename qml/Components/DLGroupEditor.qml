pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import "DLGroupAppearance.js" as Appearance

ColumnLayout {
    id: root
    property string groupId: ""
    readonly property bool editMode: groupId.length > 0
    property string selectedColor: "#80b208"
    property string selectedIcon: "notebook"
    property string errorMessage: ""
    property bool loaded: false
    spacing: 12
    Component.onCompleted: loadGroup()
    function loadGroup() {
        if (editMode) {
            var groups = appStateManager.availableGroups()
            if (appStateManager.lastError) { errorMessage = appStateManager.lastError; return }
            var group = groups.find(g => g.id === groupId)
            if (!group) { errorMessage = "This group is no longer available."; return }
            nameField.text = group.name
            selectedColor = group.color_hex
            selectedIcon = group.icon_key || "default"
        }
        loaded = true
    }
    function saveGroup() {
        if (!loaded) return
        if (!nameField.text.trim()) { errorMessage = "Group name is required."; return }
        var success = editMode
            ? appStateManager.updateGroup(groupId, nameField.text.trim(), selectedColor, selectedIcon)
            : appStateManager.createGroup(nameField.text.trim(), selectedColor, selectedIcon).length > 0
        if (!success) { errorMessage = appStateManager.lastError || "Unable to save this group."; return }
        appStateManager.goGroupsPage()
    }
    function deleteGroup() {
        if (!appStateManager.deleteGroup(groupId)) {
            errorMessage = appStateManager.lastError || "Unable to delete this group."
            return
        }
        deleteDialog.close()
        appStateManager.goGroupsPage()
    }
    Item {
        Layout.fillWidth: true
        Layout.preferredHeight: 64
        DLGroupFolder {
            x: -12; width: root.width + 24; height: root.height + 12
            accent: root.selectedColor
            z: -1
        }
        ToolButton { background: Item {} text: "←"; font.pixelSize: 26; Accessible.name: "Back to groups"; onClicked: appStateManager.goGroupsPage() }
    }
    RowLayout {
        Layout.fillWidth: true
        Rectangle {
            visible: root.editMode
            implicitWidth: 56; implicitHeight: 56; radius: 28; color: root.selectedColor
            Label { anchors.centerIn: parent; text: Appearance.glyph(root.selectedIcon); color: "white"; font.pixelSize: 28 }
        }
        TextField {
            id: nameField
            objectName: "groupName"
            Layout.fillWidth: true
            enabled: root.loaded
            placeholderText: "Group name"
            font.pixelSize: 30; font.bold: true; color: "#484848"
            selectByMouse: true
            Accessible.name: "Group name"
            background: Item {}
            onAccepted: root.saveGroup()
        }
    }
    Label { objectName: "groupError"; Layout.fillWidth: true; visible: text.length > 0; text: root.errorMessage; color: "#dc3545"; wrapMode: Text.WordWrap }
    Label { text: "Color"; color: "#888888"; font.pixelSize: 12 }
    Rectangle {
        Layout.fillWidth: true
        implicitHeight: colorFlow.implicitHeight + 24
        radius: 18; color: "white"
        Flow {
            id: colorFlow
            anchors { left: parent.left; right: parent.right; top: parent.top; margins: 12 }
            spacing: 5
            Repeater {
                model: Appearance.colors
                delegate: Button {
                    id: swatch
                    required property string modelData
                    width: Math.max(28, (colorFlow.width - 30) / 7); height: width
                    enabled: root.loaded
                    Accessible.name: "Color " + modelData
                    onClicked: root.selectedColor = modelData
                    contentItem: Item {}
                    background: Rectangle {
                        radius: width / 2; color: swatch.modelData
                        Rectangle { anchors.fill: parent; anchors.margins: 5; radius: width / 2; color: "transparent"; border.width: 3; border.color: "white"; visible: root.selectedColor.toLowerCase() === swatch.modelData }
                    }
                }
            }
        }
    }
    Label { text: "Logo"; color: "#888888"; font.pixelSize: 12 }
    Rectangle {
        Layout.fillWidth: true
        implicitHeight: iconFlow.implicitHeight + 24
        radius: 18; color: "white"
        Flow {
            id: iconFlow
            anchors { left: parent.left; right: parent.right; top: parent.top; margins: 12 }
            spacing: 6
            Repeater {
                model: Appearance.icons
                delegate: Button {
                    id: iconButton
                    required property var modelData
                    objectName: "icon_" + modelData.key
                    width: 38; height: 38
                    enabled: root.loaded
                    Accessible.name: modelData.label
                    onClicked: root.selectedIcon = modelData.key
                    contentItem: Label { text: iconButton.modelData.glyph; font.pixelSize: 22; color: root.selectedIcon === iconButton.modelData.key ? "white" : "black"; horizontalAlignment: Text.AlignHCenter; verticalAlignment: Text.AlignVCenter }
                    background: Rectangle { radius: 19; color: root.selectedIcon === iconButton.modelData.key ? "#111111" : "#f6f6f6" }
                }
            }
        }
    }
    Button {
        id: saveButton
        objectName: "saveGroup"
        Layout.fillWidth: true; Layout.preferredHeight: 54; Layout.topMargin: 20
        enabled: root.loaded && nameField.text.trim().length > 0
        text: root.editMode ? "Save Changes" : "Save"
        onClicked: root.saveGroup()
        contentItem: Label { text: saveButton.text; color: "white"; horizontalAlignment: Text.AlignHCenter; verticalAlignment: Text.AlignVCenter }
        background: Rectangle { radius: 27; color: saveButton.enabled ? "#858585" : "#dddddd" }
    }
    Button {
        id: deleteButton
        objectName: "deleteGroup"
        visible: root.editMode
        enabled: root.loaded
        Layout.fillWidth: true; Layout.preferredHeight: 54
        text: "Delete Group"
        onClicked: deleteDialog.open()
        contentItem: Label { text: deleteButton.text; color: "#ff3045"; horizontalAlignment: Text.AlignHCenter; verticalAlignment: Text.AlignVCenter }
        background: Rectangle { radius: 27; color: "transparent"; border.width: 2; border.color: "#ff3045" }
    }
    DLCustomPopup {
        id: deleteDialog
        objectName: "deleteGroupDialog"
        titleText: "Delete group?"
        messageText: "Delete this group? Your words and their other group memberships will be kept."
        primaryText: "Delete"; destructive: true
        onPrimaryClicked: root.deleteGroup()
        customContent: Label { Layout.fillWidth: true; text: root.errorMessage; visible: text.length > 0; color: "#dc3545"; wrapMode: Text.WordWrap }
    }
}
