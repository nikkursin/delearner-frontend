import QtQuick
import QtQuick.Controls

Item {
    id: root

    required property real cornerRadius
    required property real actionWidth
    required property Item swipeList
    property alias contentItem: card.contentItem
    property alias actions: actionStrip.sourceComponent
    property real swipeOffset: 0
    property real dragStartOffset: 0
    property bool actionsOpen: false

    signal clicked()

    clip: true

    function settleSwipe(open) {
        actionsOpen = open
        settle.stop()
        settle.to = open ? -actionWidth : 0
        settle.start()
    }

    function resetSwipe() {
        settle.stop()
        actionsOpen = false
        swipeOffset = 0
        if (swipeList && swipeList.activeSwipeRow === root)
            swipeList.activeSwipeRow = null
    }

    function trackDrag(distance) {
        const offset = Math.max(-actionWidth, Math.min(0, dragStartOffset + distance))
        const previous = swipeList.activeSwipeRow
        if (offset < 0 && previous !== root) {
            if (previous)
                previous.resetSwipe()
            swipeList.activeSwipeRow = root
        }
        if (swipeList.activeSwipeRow === root)
            swipeOffset = offset
    }

    onVisibleChanged: if (!visible) resetSwipe()

    Loader {
        id: actionStrip
        anchors.right: parent.right
        width: root.actionWidth
        height: parent.height
        active: root.swipeOffset < 0
        visible: active
        enabled: active && root.actionsOpen && !drag.active
    }

    ItemDelegate {
        id: card
        x: root.swipeOffset
        width: root.width
        height: root.height
        padding: 0
        leftPadding: 0
        rightPadding: 0
        background: null
        onClicked: root.clicked()
    }

    DragHandler {
        id: drag
        target: null
        yAxis.enabled: false

        onActiveChanged: {
            if (active) {
                settle.stop()
                root.dragStartOffset = root.swipeOffset
                root.trackDrag(centroid.scenePosition.x - centroid.scenePressPosition.x)
            } else if (root.swipeList.activeSwipeRow === root) {
                root.settleSwipe(root.swipeOffset < -root.actionWidth / 2)
            }
        }

        onActiveTranslationChanged: if (active && root.visible) root.trackDrag(activeTranslation.x)

        onCanceled: root.resetSwipe()
    }

    NumberAnimation {
        id: settle
        target: root
        property: "swipeOffset"
        duration: 220
        // Recoil inside the swipe bounds so the strip stays behind the rounded card.
        easing.type: Easing.BezierSpline
        easing.bezierCurve: [
            0.17, 0.88, 0.28, 0.98, 0.55, 0.98,
            0.64, 0.98, 0.67, 0.87, 0.76, 0.87,
            0.84, 0.87, 0.91, 1, 1, 1
        ]
        onFinished: if (!root.actionsOpen) root.resetSwipe()
    }
}
