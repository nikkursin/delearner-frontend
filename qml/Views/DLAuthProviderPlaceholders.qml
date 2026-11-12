import QtQuick
import QtQuick.Controls
import QtQuick.Layouts

ColumnLayout {
    id: root

    property color mutedColor: "#6b7280"
    spacing: 10

    RowLayout {
        Layout.fillWidth: true
        spacing: 12

        Rectangle { Layout.fillWidth: true; height: 1; color: "#d1d5db" }
        Text {
            text: "or continue with"
            color: root.mutedColor
            font.pixelSize: 13
            Accessible.name: text
            Accessible.role: Accessible.StaticText
        }
        Rectangle { Layout.fillWidth: true; height: 1; color: "#d1d5db" }
    }

    Button {
        objectName: "authAppleProvider"
        Layout.fillWidth: true
        Layout.minimumHeight: 48
        text: "Continue with Apple — Coming soon"
        enabled: false
        focusPolicy: Qt.NoFocus
        Accessible.name: "Continue with Apple, unavailable, coming soon"
        Accessible.description: "Apple sign in is not available yet."
    }

    Button {
        objectName: "authGoogleProvider"
        Layout.fillWidth: true
        Layout.minimumHeight: 48
        text: "Continue with Google — Coming soon"
        enabled: false
        focusPolicy: Qt.NoFocus
        Accessible.name: "Continue with Google, unavailable, coming soon"
        Accessible.description: "Google sign in is not available yet."
    }
}
