pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Controls.impl
import QtQuick.Layouts

Item {
    id: root

    property string activeTab: ""
    property real bottomInset: 0
    property real leftInset: 0
    property real rightInset: 0

    readonly property real shelfTop: 26
    readonly property real centerButtonDiameter: 58
    readonly property real navigationBodyHeight: centerButtonDiameter
    readonly property real centerClearance: centerButtonDiameter + 36
    readonly property real availableWidth: Math.max(0, width - Math.max(0, leftInset) - Math.max(0, rightInset))
    readonly property real navigationContentWidth: Math.min(availableWidth, 720)
    readonly property real navigationContentLeft: Math.max(0, leftInset) + (availableWidth - navigationContentWidth) / 2
    readonly property real sideRegionWidth: Math.max(0, (navigationContentWidth - centerClearance) / 2)

    readonly property color shelfColor: "#ffffff"
    readonly property color selectedColor: "#18181b"
    readonly property color unselectedColor: "#8b8b91"

    signal destinationRequested(string destination)

    implicitHeight: shelfTop + navigationBodyHeight + Math.max(0, bottomInset)

    Canvas {
        id: shelf

        anchors.fill: parent
        antialiasing: true

        onPaint: {
            var context = getContext("2d")
            var center = width / 2
            var notchHalfWidth = Math.min(64, width * 0.2)
            var notchBottom = root.shelfTop + 43

            context.reset()
            context.beginPath()
            context.moveTo(0, root.shelfTop)
            context.lineTo(center - notchHalfWidth, root.shelfTop)
            context.bezierCurveTo(center - 42, root.shelfTop,
                                  center - 43, notchBottom,
                                  center, notchBottom)
            context.bezierCurveTo(center + 43, notchBottom,
                                  center + 42, root.shelfTop,
                                  center + notchHalfWidth, root.shelfTop)
            context.lineTo(width, root.shelfTop)
            context.lineTo(width, height)
            context.lineTo(0, height)
            context.closePath()
            context.fillStyle = root.shelfColor
            context.fill()
        }

        onWidthChanged: requestPaint()
        onHeightChanged: requestPaint()
    }

    component NavigationItem: Item {
        id: navigationItem

        required property string destination
        required property string label
        required property url iconSource

        readonly property bool selected: root.activeTab === destination

        objectName: "navigation-" + destination

        Accessible.role: Accessible.Button
        Accessible.name: label
        Accessible.onPressAction: root.destinationRequested(navigationItem.destination)

        Layout.fillWidth: true
        Layout.fillHeight: true

        Column {
            anchors.centerIn: parent
            width: parent.width
            spacing: 2

            IconImage {
                anchors.horizontalCenter: parent.horizontalCenter
                source: navigationItem.iconSource
                width: 23
                height: 23
                color: navigationItem.selected ? root.selectedColor : root.unselectedColor
            }

            Text {
                objectName: "navigation-" + navigationItem.destination + "-label"
                width: parent.width
                text: navigationItem.label
                color: navigationItem.selected ? root.selectedColor : root.unselectedColor
                font.pixelSize: 11
                font.weight: navigationItem.selected ? Font.DemiBold : Font.Normal
                horizontalAlignment: Text.AlignHCenter
                elide: Text.ElideRight
            }
        }

        MouseArea {
            anchors.fill: parent
            onClicked: root.destinationRequested(navigationItem.destination)
        }
    }

    Item {
        id: navigationContent

        x: root.navigationContentLeft
        width: root.navigationContentWidth
        height: parent.height

        RowLayout {
            anchors {
                right: parent.horizontalCenter
                bottom: parent.bottom
                rightMargin: root.centerClearance / 2
                bottomMargin: root.bottomInset
            }
            width: root.sideRegionWidth
            height: root.navigationBodyHeight
            spacing: 0

            NavigationItem {
                destination: "home"
                label: "Home"
                iconSource: Qt.resolvedUrl("../../assets/icons/home_icon.svg")
            }

            NavigationItem {
                destination: "quiz"
                label: "Quiz"
                iconSource: Qt.resolvedUrl("../../assets/icons/quiz_icon.svg")
            }
        }

        RowLayout {
            anchors {
                left: parent.horizontalCenter
                bottom: parent.bottom
                leftMargin: root.centerClearance / 2
                bottomMargin: root.bottomInset
            }
            width: root.sideRegionWidth
            height: root.navigationBodyHeight
            spacing: 0

            NavigationItem {
                destination: "words"
                label: "Words"
                iconSource: Qt.resolvedUrl("../../assets/icons/words_list_icon.svg")
            }

            NavigationItem {
                destination: "groups"
                label: "Groups"
                iconSource: Qt.resolvedUrl("../../assets/icons/groups_icon.svg")
            }
        }

        Rectangle {
            id: addButton

            objectName: "navigation-add"

            anchors {
                horizontalCenter: parent.horizontalCenter
                top: parent.top
                topMargin: 2
            }
            width: root.centerButtonDiameter
            height: root.centerButtonDiameter
            radius: width / 2
            color: addMouseArea.pressed ? "#303036" : root.selectedColor

            Accessible.role: Accessible.Button
            Accessible.name: "Add Word"
            Accessible.onPressAction: root.destinationRequested("add")

            Rectangle {
                anchors.centerIn: parent
                width: 24
                height: 2
                radius: 1
                color: "#ffffff"
            }

            Rectangle {
                anchors.centerIn: parent
                width: 2
                height: 24
                radius: 1
                color: "#ffffff"
            }

            MouseArea {
                id: addMouseArea

                anchors.fill: parent
                onClicked: root.destinationRequested("add")
            }
        }
    }
}
