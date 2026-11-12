import QtQuick
import QtQuick.Controls
import QtQuick.Layouts

ColumnLayout {
    id: root

    property var manager
    property color accentColor: "#3478f6"
    property color textColor: "#111827"
    property color mutedColor: "#6b7280"
    property color errorColor: "#b91c1c"
    property bool nameTouched: false
    property bool emailTouched: false
    property bool passwordTouched: false
    property bool repeatTouched: false
    readonly property bool busy: manager && manager.authBusy
    readonly property var validationErrors: manager
                                                    ? manager.registrationValidationErrors(
                                                          nameField.text,
                                                          emailField.text,
                                                          passwordField.text,
                                                          repeatPasswordField.text)
                                                    : ({})
    readonly property string backendErrorCode: manager ? String(manager.authErrorCode || "") : ""
    readonly property string nameError: backendErrorCode === "invalid_display_name"
                                                ? String(manager.lastError || "")
                                                : (nameTouched ? String(validationErrors.displayName || "") : "")
    readonly property string emailError: backendErrorCode === "invalid_email"
                                                 ? String(manager.lastError || "")
                                                 : (emailTouched ? String(validationErrors.email || "") : "")
    readonly property string passwordError: backendErrorCode === "weak_password"
                                                    ? String(manager.lastError || "")
                                                    : (passwordTouched ? String(validationErrors.password || "") : "")
    readonly property string repeatError: repeatTouched
                                                  ? String(validationErrors.repeatPassword || "") : ""

    signal signInRequested()
    signal focusedItemChanged(var item)

    spacing: 8

    function submit() {
        if (busy)
            return
        nameTouched = true
        emailTouched = true
        passwordTouched = true
        repeatTouched = true
        var errors = manager.registrationValidationErrors(nameField.text, emailField.text,
                                                          passwordField.text, repeatPasswordField.text)
        if (errors.displayName) {
            nameField.forceActiveFocus()
            return
        }
        if (errors.email) {
            emailField.forceActiveFocus()
            return
        }
        if (errors.password) {
            passwordField.forceActiveFocus()
            return
        }
        if (errors.repeatPassword) {
            repeatPasswordField.forceActiveFocus()
            return
        }
        manager.registerAccount(nameField.text, emailField.text, passwordField.text)
    }

    TextField {
        id: nameField
        objectName: "authCreateName"
        Layout.fillWidth: true
        Layout.minimumHeight: 48
        placeholderText: "Name"
        enabled: !root.busy
        activeFocusOnTab: true
        KeyNavigation.tab: emailField
        Accessible.name: "Name"
        Accessible.description: root.nameError
        onActiveFocusChanged: {
            if (activeFocus)
                root.focusedItemChanged(nameField)
            else
                root.nameTouched = true
        }
        onAccepted: emailField.forceActiveFocus()
    }

    Text {
        objectName: "authCreateNameError"
        Layout.fillWidth: true
        visible: text.length > 0
        text: root.nameError
        color: root.errorColor
        font.pixelSize: 12
        wrapMode: Text.WordWrap
        Accessible.name: visible ? "Name error: " + text : ""
        Accessible.role: Accessible.AlertMessage
    }

    TextField {
        id: emailField
        objectName: "authCreateEmail"
        Layout.fillWidth: true
        Layout.minimumHeight: 48
        placeholderText: "Email"
        inputMethodHints: Qt.ImhEmailCharactersOnly | Qt.ImhNoAutoUppercase
        enabled: !root.busy
        activeFocusOnTab: true
        KeyNavigation.tab: passwordField
        Accessible.name: "Email"
        Accessible.description: root.emailError
        onActiveFocusChanged: {
            if (activeFocus)
                root.focusedItemChanged(emailField)
            else
                root.emailTouched = true
        }
        onAccepted: passwordField.forceActiveFocus()
    }

    Text {
        objectName: "authCreateEmailError"
        Layout.fillWidth: true
        visible: text.length > 0
        text: root.emailError
        color: root.errorColor
        font.pixelSize: 12
        wrapMode: Text.WordWrap
        Accessible.name: visible ? "Email error: " + text : ""
        Accessible.role: Accessible.AlertMessage
    }

    TextField {
        id: passwordField
        objectName: "authCreatePassword"
        Layout.fillWidth: true
        Layout.minimumHeight: 48
        placeholderText: "Password"
        echoMode: TextInput.Password
        enabled: !root.busy
        activeFocusOnTab: true
        KeyNavigation.tab: repeatPasswordField
        Accessible.name: "Password"
        Accessible.description: root.passwordError
        onActiveFocusChanged: {
            if (activeFocus)
                root.focusedItemChanged(passwordField)
            else
                root.passwordTouched = true
        }
        onAccepted: repeatPasswordField.forceActiveFocus()
    }

    Text {
        objectName: "authCreatePasswordError"
        Layout.fillWidth: true
        visible: text.length > 0
        text: root.passwordError
        color: root.errorColor
        font.pixelSize: 12
        wrapMode: Text.WordWrap
        Accessible.name: visible ? "Password error: " + text : ""
        Accessible.role: Accessible.AlertMessage
    }

    TextField {
        id: repeatPasswordField
        objectName: "authCreateRepeatPassword"
        Layout.fillWidth: true
        Layout.minimumHeight: 48
        placeholderText: "Repeat password"
        echoMode: TextInput.Password
        enabled: !root.busy
        activeFocusOnTab: true
        KeyNavigation.tab: createAccountButton
        Accessible.name: "Repeat password"
        Accessible.description: root.repeatError
        onActiveFocusChanged: {
            if (activeFocus)
                root.focusedItemChanged(repeatPasswordField)
            else
                root.repeatTouched = true
        }
        onAccepted: root.submit()
    }

    Text {
        objectName: "authCreateRepeatPasswordError"
        Layout.fillWidth: true
        visible: text.length > 0
        text: root.repeatError
        color: root.errorColor
        font.pixelSize: 12
        wrapMode: Text.WordWrap
        Accessible.name: visible ? "Repeat password error: " + text : ""
        Accessible.role: Accessible.AlertMessage
    }

    Button {
        id: createAccountButton
        objectName: "authCreateSubmit"
        Layout.fillWidth: true
        Layout.minimumHeight: 48
        Layout.topMargin: 8
        text: root.busy ? "Creating account…" : "Create account"
        enabled: !root.busy
        activeFocusOnTab: true
        Accessible.name: text
        onClicked: root.submit()
    }

    Button {
        objectName: "authBackToSignIn"
        Layout.fillWidth: true
        Layout.minimumHeight: 48
        text: "Back to Sign in"
        flat: true
        enabled: !root.busy
        activeFocusOnTab: true
        Accessible.name: "Back to Sign in"
        onClicked: root.signInRequested()
    }

    DLAuthProviderPlaceholders {
        objectName: "authProviderPlaceholders"
        Layout.fillWidth: true
        Layout.topMargin: 16
        mutedColor: root.mutedColor
    }
}
