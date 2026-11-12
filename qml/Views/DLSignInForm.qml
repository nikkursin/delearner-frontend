import QtQuick
import QtQuick.Controls
import QtQuick.Layouts

ColumnLayout {
    id: root

    property var manager
    property bool recoveryMode: false
    property color accentColor: "#3478f6"
    property color textColor: "#111827"
    property color mutedColor: "#6b7280"
    property color errorColor: "#b91c1c"
    property bool emailTouched: false
    property bool passwordTouched: false
    readonly property bool busy: manager && manager.authBusy
    readonly property string emailValidationError: {
        if (!emailTouched || !manager)
            return ""
        var errors = manager.registrationValidationErrors("Valid name", emailField.text,
                                                          "Password1", "Password1")
        return String(errors.email || "")
    }
    readonly property string passwordValidationError: passwordTouched && passwordField.text.length === 0
                                                      ? "Enter your password." : ""

    signal createAccountRequested()
    signal focusedItemChanged(var item)

    spacing: 14

    Component.onCompleted: {
        if (recoveryMode && manager)
            emailField.text = manager.accountEmail || ""
    }
    onRecoveryModeChanged: {
        if (recoveryMode && manager)
            emailField.text = manager.accountEmail || ""
    }

    function submit() {
        if (busy)
            return
        emailTouched = true
        passwordTouched = true
        if (emailValidationError.length > 0) {
            emailField.forceActiveFocus()
            return
        }
        if (passwordValidationError.length > 0) {
            passwordField.forceActiveFocus()
            return
        }
        manager.signIn(emailField.text, passwordField.text)
    }

    TextField {
        id: emailField
        objectName: "authEmail"
        Layout.fillWidth: true
        Layout.minimumHeight: 48
        placeholderText: "Email"
        inputMethodHints: Qt.ImhEmailCharactersOnly | Qt.ImhNoAutoUppercase
        enabled: !root.busy && !root.recoveryMode
        activeFocusOnTab: true
        KeyNavigation.tab: passwordField
        Accessible.name: "Email"
        Accessible.description: root.emailValidationError
        onActiveFocusChanged: {
            if (activeFocus)
                root.focusedItemChanged(emailField)
            else
                root.emailTouched = true
        }
        onAccepted: passwordField.forceActiveFocus()
    }

    Text {
        objectName: "authEmailError"
        Layout.fillWidth: true
        visible: text.length > 0
        text: root.emailValidationError
        color: root.errorColor
        font.pixelSize: 12
        wrapMode: Text.WordWrap
        Accessible.name: visible ? "Email error: " + text : ""
        Accessible.role: Accessible.AlertMessage
    }

    TextField {
        id: passwordField
        objectName: "authPassword"
        Layout.fillWidth: true
        Layout.minimumHeight: 48
        placeholderText: "Password"
        echoMode: TextInput.Password
        enabled: !root.busy
        activeFocusOnTab: true
        KeyNavigation.tab: signInButton
        Accessible.name: "Password"
        Accessible.description: root.passwordValidationError
        onActiveFocusChanged: {
            if (activeFocus)
                root.focusedItemChanged(passwordField)
            else
                root.passwordTouched = true
        }
        onAccepted: root.submit()
    }

    Text {
        objectName: "authPasswordError"
        Layout.fillWidth: true
        visible: text.length > 0
        text: root.passwordValidationError
        color: root.errorColor
        font.pixelSize: 12
        wrapMode: Text.WordWrap
        Accessible.name: visible ? "Password error: " + text : ""
        Accessible.role: Accessible.AlertMessage
    }

    Button {
        id: signInButton
        objectName: "authSignIn"
        Layout.fillWidth: true
        Layout.minimumHeight: 48
        text: root.busy ? "Signing in…" : (root.recoveryMode ? "Sign in again" : "Sign in")
        enabled: !root.busy
        activeFocusOnTab: true
        Accessible.name: text
        onClicked: root.submit()
    }

    Button {
        objectName: "authCreateAccount"
        Layout.fillWidth: true
        Layout.minimumHeight: 48
        text: "Create account"
        flat: true
        visible: !root.recoveryMode
        enabled: visible && !root.busy
        activeFocusOnTab: visible
        Accessible.name: "Create account"
        Accessible.description: "Open the create account page."
        onClicked: root.createAccountRequested()
    }

    DLAuthProviderPlaceholders {
        objectName: "authProviderPlaceholders"
        Layout.fillWidth: true
        Layout.topMargin: 10
        mutedColor: root.mutedColor
    }
}
