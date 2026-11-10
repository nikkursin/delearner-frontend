import QtQuick
import QtQuick.Layouts
import "../Components"

DLAppPage {
    id: root
    property alias editMode: editor.editMode
    property alias wordId: editor.wordId
    property alias initialGroupId: editor.initialGroupId
    title: ""
    showHeader: false
    activeTab: "add"
    pageBackground: "#f6f6f6"
    pagePadding: Math.max(20, (width - 640) / 2)

    DLWordEditor {
        id: editor
        Layout.fillWidth: true
        safeAreaBottom: root.safeAreaBottom
    }
}
