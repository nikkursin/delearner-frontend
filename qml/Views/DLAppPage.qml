pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import "../Components"

Page {
    id: root

    default property alias pageContent: contentColumn.data

    property string activeTab: ""
    property bool showHeader: title.length > 0
    property bool showBottomNavigation: true
    property int pagePadding: 20
    property int pageTopPadding: 18
    property int pageBottomPadding: 6
    property color pageBackground: root.bg
    property var safeAreaInsetsOverride: null

    readonly property real safeAreaTop: root.safeAreaInset("top")
    readonly property real safeAreaBottom: root.safeAreaInset("bottom")
    readonly property real safeAreaLeft: root.safeAreaInset("left")
    readonly property real safeAreaRight: root.safeAreaInset("right")

    readonly property color bg: "#f6f7fb"
    readonly property color cardBg: "#ffffff"
    readonly property color textMain: "#111827"
    readonly property color textMuted: "#6b7280"
    readonly property color line: "#e5e7eb"
    readonly property color blue: "#337fe6"

    background: Rectangle {
        color: root.pageBackground
    }

    function safeAreaInset(edge) {
        if (root.safeAreaInsetsOverride
                && root.safeAreaInsetsOverride[edge] !== undefined
                && root.safeAreaInsetsOverride[edge] !== null) {
            var inset = Number(root.safeAreaInsetsOverride[edge]);
            return isNaN(inset) ? 0 : Math.max(0, inset);
        }

        var platformInset = Number(DLSafeArea[edge]);
        return isNaN(platformInset) ? 0 : Math.max(0, platformInset);
    }

    ColumnLayout {
        anchors.fill: parent
        spacing: 0

        Item {
            visible: root.showHeader
            Layout.fillWidth: true
            Layout.preferredHeight: visible ? root.safeAreaTop + 72 : 0

            Text {
                anchors {
                    left: parent.left
                    right: parent.right
                    bottom: parent.bottom
                    leftMargin: root.pagePadding
                    rightMargin: root.pagePadding
                    bottomMargin: 14
                }
                text: root.title
                color: root.textMain
                font.pixelSize: 28
                font.weight: Font.ExtraBold
                elide: Text.ElideRight
            }
        }

        Flickable {
            id: flickable
            objectName: "pageFlickable"
            Layout.fillWidth: true
            Layout.fillHeight: true
            clip: true
            contentWidth: width
            contentHeight: contentColumn.y + contentColumn.implicitHeight + root.pageBottomPadding
            boundsBehavior: Flickable.StopAtBounds

            ScrollBar.vertical: ScrollBar {
                policy: ScrollBar.AsNeeded
            }

            ColumnLayout {
                id: contentColumn
                width: flickable.width
                spacing: 0
                anchors {
                    left: parent.left
                    right: parent.right
                    leftMargin: root.pagePadding + root.safeAreaLeft
                    rightMargin: root.pagePadding + root.safeAreaRight
                    top: parent.top
                    topMargin: root.showHeader ? root.pageTopPadding : root.safeAreaTop + root.pageTopPadding
                }
            }
        }

        DLBottomNavigation {
            id: bottomNavigation
            objectName: "bottomNavigation"

            Layout.fillWidth: true
            visible: root.showBottomNavigation
            Layout.preferredHeight: visible ? implicitHeight : 0
            activeTab: root.activeTab
            bottomInset: root.safeAreaBottom
            leftInset: root.safeAreaLeft
            rightInset: root.safeAreaRight

            onDestinationRequested: destination => {
                if (destination === "home") {
                    appStateManager.goHomePage();
                } else if (destination === "words") {
                    appStateManager.goWordsPage();
                } else if (destination === "groups") {
                    appStateManager.goGroupsPage();
                } else if (destination === "add") {
                    appStateManager.goAddEditWordPage();
                } else if (destination === "quiz") {
                    appStateManager.goQuizHomePage();
                }
            }
        }
    }
}
