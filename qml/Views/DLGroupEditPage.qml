import QtQuick
import QtQuick.Layouts
import "../Components"

DLAppPage {
    id: root
    property alias groupId: editor.groupId
    title: ""
    showHeader: false
    activeTab: "groups"
    pageBackground: "#f6f6f6"
    pageBottomPadding: 20
    pagePadding: Math.max(20, (width - 640) / 2)

    DLGroupEditor {
        id: editor
        Layout.fillWidth: true
    }
}
