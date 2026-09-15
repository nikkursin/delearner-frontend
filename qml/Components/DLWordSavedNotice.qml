import QtQuick
import QtQuick.Controls
import QtQuick.Layouts

Popup {
    id: root
    property real safeBottomPadding: 0
    x: (parent.width - width) / 2
    y: parent.height - height - safeBottomPadding - 20
    width: Math.min(parent.width - 40, 640)
    padding: 12
    closePolicy: Popup.NoAutoClose
    background: Rectangle { radius: 28; color: "#d8d8d8" }
    contentItem: RowLayout {
        Rectangle {
            implicitWidth: 20
            implicitHeight: 20
            radius: 10
            color: "transparent"
            border.color: "#222222"
            border.width: 2
            Text { anchors.centerIn: parent; text: "✓"; font.pixelSize: 13 }
        }
        Text { text: "Changes saved."; Layout.fillWidth: true; color: "#444444"; font.pixelSize: 16 }
        Button {
            objectName: "dismissSavedNotice"
            text: "×"
            flat: true
            Accessible.name: "Dismiss notification"
            onClicked: root.close()
        }
    }
    onOpened: noticeTimer.restart()
    onClosed: noticeTimer.stop()
    Timer { id: noticeTimer; interval: 4000; onTriggered: root.close() }
}
