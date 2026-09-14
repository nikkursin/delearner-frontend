import QtQuick
import QtQuick.Controls
import QtQuick.Layouts

ColumnLayout {
    id: root
    required property string status
    required property string error
    required property bool busy
    spacing: 8

    RowLayout {
        Layout.fillWidth: true
        BusyIndicator {
            objectName: "syncActivity"
            visible: root.busy
            running: root.busy
            Layout.preferredWidth: 24
            Layout.preferredHeight: 24
        }
        Text {
            objectName: "syncStatusText"
            Layout.fillWidth: true
            text: root.status
            textFormat: Text.PlainText
            color: "#6b7280"
            font.pixelSize: 14
            wrapMode: Text.WordWrap
        }
    }
    Text {
        objectName: "syncErrorText"
        Layout.fillWidth: true
        visible: text.length > 0
        text: root.error
        textFormat: Text.PlainText
        color: "#dc3545"
        font.pixelSize: 14
        wrapMode: Text.WordWrap
    }
}
