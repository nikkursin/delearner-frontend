pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts

Popup {
    id: root
    property var groups: []
    property var draftIds: []
    property real safeBottomPadding: 0
    signal applied(var ids)
    parent: Overlay.overlay
    width: Math.min(640, parent ? parent.width : 640)
    height: Math.min(parent ? parent.height : 600, contentColumn.implicitHeight + 40 + safeBottomPadding)
    x: parent ? (parent.width - width) / 2 : 0
    y: parent ? parent.height - height : 0
    modal: true
    focus: true
    padding: 20
    bottomPadding: 20 + safeBottomPadding
    closePolicy: Popup.CloseOnEscape | Popup.CloseOnPressOutside
    background: Rectangle { color: "#f6f6f6"; radius: 28 }

    function openSelection(ids) {
        draftIds = Array.from(ids)
        open()
    }
    function toggle(id) {
        if (draftIds.indexOf(id) >= 0)
            draftIds = draftIds.filter(value => value !== id)
        else if (draftIds.length < 4)
            draftIds = draftIds.concat([id])
    }
    function applySelection() {
        applied(draftIds.slice())
        close()
    }
    contentItem: ColumnLayout {
        id: contentColumn
        spacing: 12
        Rectangle { Layout.alignment: Qt.AlignHCenter; width: 10; height: 10; radius: 5; color: "#dddddd" }
        Label { Layout.alignment: Qt.AlignHCenter; text: "Select groups"; font.bold: true }
        Label { Layout.alignment: Qt.AlignHCenter; text: root.draftIds.length + " of 4 selected"; color: "#888888" }
        ListView {
            Layout.fillWidth: true
            Layout.fillHeight: true
            Layout.preferredHeight: Math.min(360, contentHeight)
            implicitHeight: Math.min(360, contentHeight)
            clip: true
            spacing: 8
            model: root.groups
            ScrollBar.vertical: ScrollBar {}
            delegate: CheckDelegate {
                id: row
                required property var modelData
                width: ListView.view.width
                height: 52
                text: modelData.name
                checked: root.draftIds.indexOf(modelData.id) >= 0
                enabled: checked || root.draftIds.length < 4
                onClicked: root.toggle(modelData.id)
                contentItem: RowLayout {
                    spacing: 10
                    Label { text: row.checked ? "✓" : "○"; color: "#888888"; font.pixelSize: 22 }
                    Image { source: "../../assets/icons/groups_icon.svg"; sourceSize.width: 22; sourceSize.height: 22; Layout.preferredWidth: 22; Layout.preferredHeight: 22 }
                    Label { text: row.modelData.name; Layout.fillWidth: true; elide: Text.ElideRight }
                    Label { text: Number(row.modelData.word_count || 0) + " words"; color: "#888888"; font.pixelSize: 11 }
                }
                indicator: Item {}
                background: Rectangle { radius: 14; color: "white" }
            }
        }
        Label { visible: root.groups.length === 0; text: "No groups yet"; Layout.alignment: Qt.AlignHCenter }
        Button {
            objectName: "applyGroups"
            Layout.fillWidth: true
            Layout.preferredHeight: 52
            text: "Apply"
            onClicked: root.applySelection()
            contentItem: Label { text: "Apply"; color: "white"; horizontalAlignment: Text.AlignHCenter; verticalAlignment: Text.AlignVCenter }
            background: Rectangle { radius: 26; color: "#858585" }
        }
    }
}
