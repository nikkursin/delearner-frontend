import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import "../Components"

DLAppPage {
    id: root
    title: ""
    showHeader: false
    activeTab: "words"
    pageBackground: "#f6f6f6"
    pagePadding: Math.max(20, (width - 640) / 2)
    property string errorMessage: ""

    function reload() {
        details.groups = appStateManager.availableGroups()
        var word = appStateManager.wordById(appStateManager.selectedWordId)
        details.word = word || ({})
        errorMessage = word && word.id ? "" : (appStateManager.lastError || "Unable to load this word.")
    }
    Component.onCompleted: {
        reload()
        if (appStateManager.takeWordSavedNotification()) savedNotice.open()
    }
    Connections {
        target: appStateManager
        function onWordsChanged() { root.reload() }
        function onGroupsChanged() { root.reload() }
    }
    Text {
        visible: root.errorMessage.length > 0
        text: root.errorMessage
        Layout.fillWidth: true
        wrapMode: Text.Wrap
        color: "#dc3545"
    }
    DLWordDetailsContent {
        id: details
        Layout.fillWidth: true
        onBackRequested: appStateManager.goWordsPage()
        onEditRequested: appStateManager.openEditWord(word.id)
    }
    DLWordSavedNotice {
        id: savedNotice
        parent: Overlay.overlay
        safeBottomPadding: root.safeAreaBottom
    }
}
