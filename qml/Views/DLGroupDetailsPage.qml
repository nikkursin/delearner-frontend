import QtQuick
import QtQuick.Layouts
import "../Components"

DLAppPage {
    id: root

    property alias groupId: details.groupId
    title: ""
    showHeader: false
    activeTab: "groups"
    pageBackground: "#f6f6f6"
    pagePadding: Math.max(20, (width - 640) / 2)

    DLGroupDetails {
        id: details
        Layout.fillWidth: true
        horizontalOverflowPadding: root.pagePadding
        safeBottomPadding: root.safeAreaBottom
    }
}
