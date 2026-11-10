pragma ComponentBehavior: Bound

import QtQuick

Item {
    id: root

    property int streakCount: 0
    property real availableWidth: width

    readonly property int visibleDaySpan: Math.max(0, Math.min(7, streakCount))
    readonly property int continuationDaySpan: streakCount > 7
                                                     ? Math.max(1, streakCount % 7 || 7)
                                                     : 0
    readonly property int rowCount: streakCount <= 0 ? 0 : (streakCount > 7 ? 2 : 1)
    readonly property real dogHeight: 53
    readonly property real tailWidth: 30
    readonly property real faceWidth: 36
    readonly property real rowSpacing: 6

    objectName: "streakDog"
    implicitHeight: rowCount > 0 ? rowCount * dogHeight + (rowCount - 1) * rowSpacing : 0

    Repeater {
        model: root.rowCount

        delegate: Item {
            id: dogRow

            required property int index
            readonly property int daySpan: index === 0
                                                    ? root.visibleDaySpan
                                                    : root.continuationDaySpan
            readonly property real minimumWidth: root.tailWidth + root.faceWidth + 4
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
                    width: root.tailWidth
                    height: root.dogHeight
                    source: Qt.resolvedUrl("../../assets/images/streak_dog_tail.png")
                    fillMode: Image.PreserveAspectFit
                    smooth: true
                    mipmap: true
                }

                Image {
                    objectName: "streakDogMiddle" + dogRow.index
                    width: Math.max(4, dogRow.width - root.tailWidth - root.faceWidth)
                    height: root.dogHeight
                    source: Qt.resolvedUrl("../../assets/images/streak_dog_middle_component.png")
                    fillMode: Image.TileHorizontally
                    smooth: true
                }

                Image {
                    objectName: "streakDogFace" + dogRow.index
                    width: root.faceWidth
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
