pragma ComponentBehavior: Bound

import QtQuick

Item {
    id: root

    property int streakCount: 0
    property real availableWidth: width

    readonly property int visibleCapacity: 14
    readonly property int visibleStreakCount: Math.min(Math.max(0, streakCount), visibleCapacity)
    readonly property bool hasOverflow: streakCount > visibleCapacity
    readonly property int rowCount: visibleStreakCount <= 0
                                    ? 0
                                    : Math.ceil(visibleStreakCount / 7)
    readonly property int tailCount: rowCount > 0 && !hasOverflow ? 1 : 0
    readonly property int faceCount: rowCount > 0 ? 1 : 0
    readonly property real dogHeight: 53
    readonly property real tailWidth: 30
    readonly property real faceWidth: 36
    readonly property real rowSpacing: 6
    readonly property real minimumMiddleWidth: 4

    objectName: "streakDog"
    implicitHeight: rowCount > 0 ? rowCount * dogHeight + (rowCount - 1) * rowSpacing : 0

    Repeater {
        model: root.rowCount

        delegate: Item {
            id: dogRow

            required property int index
            readonly property int daySpan: Math.min(
                                                7,
                                                Math.max(0, root.visibleStreakCount - (index * 7)))
            readonly property bool hasTail: index === 0 && root.tailCount === 1
            readonly property bool hasFace: index === root.rowCount - 1
            readonly property real capWidth: (hasTail ? root.tailWidth : 0)
                                                     + (hasFace ? root.faceWidth : 0)
            readonly property real minimumWidth: capWidth + root.minimumMiddleWidth
            readonly property real targetWidth: Math.min(
                                                    root.availableWidth,
                                                    minimumWidth
                                                    + Math.max(0, daySpan - 1)
                                                    * Math.max(0, root.availableWidth - minimumWidth) / 6)

            objectName: "streakDogRow" + index
            x: 0
            y: index * (root.dogHeight + root.rowSpacing)
            width: targetWidth
            height: root.dogHeight

            Behavior on width {
                NumberAnimation { duration: 140; easing.type: Easing.OutCubic }
            }

            Row {
                anchors.fill: parent
                spacing: 0

                Image {
                    objectName: "streakDogTail" + dogRow.index
                    visible: dogRow.hasTail
                    width: visible ? root.tailWidth : 0
                    height: root.dogHeight
                    source: Qt.resolvedUrl("../../assets/images/streak_dog_tail.png")
                    fillMode: Image.PreserveAspectFit
                    smooth: true
                    mipmap: true
                }

                Image {
                    objectName: "streakDogMiddle" + dogRow.index
                    width: Math.max(root.minimumMiddleWidth,
                                    dogRow.width - dogRow.capWidth)
                    height: root.dogHeight
                    source: Qt.resolvedUrl("../../assets/images/streak_dog_middle_component.png")
                    fillMode: Image.TileHorizontally
                    smooth: true
                }

                Image {
                    objectName: "streakDogFace" + dogRow.index
                    visible: dogRow.hasFace
                    width: visible ? root.faceWidth : 0
                    height: root.dogHeight
                    source: Qt.resolvedUrl("../../assets/images/streak_dog_face.png")
                    fillMode: Image.PreserveAspectFit
                    smooth: true
                    mipmap: true
                }
            }
        }
    }
}
