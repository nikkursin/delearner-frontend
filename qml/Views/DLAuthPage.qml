import QtQuick
import QtQuick.Controls
import QtQuick.Layouts

Page {
    id: root

    readonly property bool recoveryMode: appStateManager
                                         && appStateManager.authState === "reauthentication_required"

    readonly property color bg: "#f6f7fb"
    readonly property color textMain: "#111827"
    readonly property color textMuted: "#6b7280"
    readonly property color line: "#d1d5db"
    readonly property color blue: "#3478f6"
    readonly property color errorText: "#b91c1c"

    background: Rectangle { color: root.bg }

    Connections {
        target: appStateManager
        function onLastErrorChanged() {
            errorLabel.text = appStateManager ? appStateManager.lastError : ""
        }
    }

    ColumnLayout {
        anchors {
            left: parent.left
            right: parent.right
            verticalCenter: parent.verticalCenter
            margins: 24
        }
        spacing: 14

        Text {
            Layout.fillWidth: true
            text: root.recoveryMode ? "Sign in again" : "Sign in"
            color: root.textMain
            font.pixelSize: 28
            font.weight: Font.Bold
        }

        Text {
            objectName: "authGuidance"
            Layout.fillWidth: true
            text: root.recoveryMode
                  ? "Your sign-in expired. Your changes are saved on this device. Sign in again to sync."
                  : "An account and internet connection are required for your first sign-in. After that, your vocabulary is available offline."
            color: root.textMuted
            font.pixelSize: 14
            wrapMode: Text.WordWrap
        }

        TextField {
            id: emailField
            objectName: "authEmail"
            Layout.fillWidth: true
            placeholderText: "Email"
            text: root.recoveryMode && appStateManager ? appStateManager.accountEmail : ""
            inputMethodHints: Qt.ImhEmailCharactersOnly | Qt.ImhNoAutoUppercase
            enabled: !appStateManager || !appStateManager.authBusy
        }

        TextField {
            id: passwordField
            objectName: "authPassword"
            Layout.fillWidth: true
            placeholderText: "Password"
            echoMode: TextInput.Password
            enabled: !appStateManager || !appStateManager.authBusy
        }

        RowLayout {
            Layout.fillWidth: true
            spacing: 10

            Button {
                objectName: "authSignIn"
                Layout.fillWidth: true
                text: appStateManager && appStateManager.authBusy
                      ? "Signing in..."
                      : (root.recoveryMode ? "Sign in again" : "Sign in")
                enabled: !appStateManager || !appStateManager.authBusy
                onClicked: if (appStateManager) appStateManager.signIn(emailField.text, passwordField.text)
            }

            Button {
                objectName: "authCreateAccount"
                Layout.fillWidth: true
                text: "Create account"
                visible: !root.recoveryMode
                enabled: !appStateManager || !appStateManager.authBusy
                onClicked: if (appStateManager) appStateManager.registerAccount(emailField.text, passwordField.text)
            }
        }

        Text {
            id: errorLabel
            objectName: "authError"
            textFormat: Text.PlainText
            Layout.fillWidth: true
            text: appStateManager ? appStateManager.lastError : ""
            color: root.errorText
            font.pixelSize: 13
            wrapMode: Text.WordWrap
            visible: text.length > 0
        }
    }
}
