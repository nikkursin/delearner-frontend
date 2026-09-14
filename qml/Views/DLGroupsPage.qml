import QtQuick
import QtQuick.Layouts
import "../Components"

DLAppPage {
    id: root
    title: ""
    showHeader: false
    activeTab: "groups"
    pageBackground: "#f6f6f6"
    pagePadding: Math.max(20, (width - 640) / 2)

    DLGroupsList {
        Layout.fillWidth: true
        safeBottomPadding: root.safeAreaBottom
    }
}
