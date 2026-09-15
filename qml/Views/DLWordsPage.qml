import QtQuick
import QtQuick.Layouts
import "../Components"

DLAppPage {
    id: root

    title: ""
    showHeader: false
    activeTab: "words"
    pageBackground: "#f6f6f6"
    pagePadding: Math.max(20, (width - 640) / 2)

    DLWordsList {
        Layout.fillWidth: true
        manager: appStateManager
        safeBottomPadding: root.safeAreaBottom
    }
}
