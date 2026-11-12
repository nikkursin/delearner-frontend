import QtQuick
import QtQuick.Controls
import QtQuick.Layouts

Page {
    id: root

    property real safeAreaTop: 0
    property real safeAreaBottom: 0
    property real safeAreaLeft: 0
    property real safeAreaRight: 0
    property string authRoute: "signIn"

    readonly property bool recoveryMode: appStateManager
                                         && appStateManager.authState === "reauthentication_required"
    readonly property real horizontalMargin: 24
    readonly property real availableFormWidth: Math.max(
                                                   0,
                                                   width - safeAreaLeft - safeAreaRight
                                                   - horizontalMargin * 2)
    readonly property real formWidth: Math.min(480, availableFormWidth)
    readonly property color bg: "#f6f7fb"
    readonly property color textMain: "#111827"
    readonly property color textMuted: "#6b7280"
    readonly property color errorText: "#b91c1c"
    readonly property color blue: "#3478f6"

    onRecoveryModeChanged: {
        if (recoveryMode)
            authRoute = "signIn"
    }

    background: Rectangle { color: root.bg }

    function revealItem(item) {
        if (!item || !item.activeFocus)
            return
        var point = item.mapToItem(authScroll.contentItem, 0, 0)
        var top = point.y - 12
        var bottom = point.y + item.height + 12
        if (top < authScroll.contentY)
            authScroll.contentY = Math.max(0, top)
        else if (bottom > authScroll.contentY + authScroll.height)
            authScroll.contentY = Math.min(authScroll.contentHeight - authScroll.height,
                                           bottom - authScroll.height)
    }

    Flickable {
        id: authScroll
        objectName: "authScroll"
        anchors.fill: parent
        clip: true
        boundsBehavior: Flickable.StopAtBounds
        contentWidth: width
        contentHeight: Math.max(height,
                                contentColumn.y + contentColumn.height
                                + root.safeAreaBottom + root.horizontalMargin)

        ScrollIndicator.vertical: ScrollIndicator {}

        ColumnLayout {
            id: contentColumn
            objectName: "authForm"
            width: root.formWidth
            x: Math.round((authScroll.width - width) / 2)
            y: Math.max(root.safeAreaTop + root.horizontalMargin,
                        Math.round((authScroll.height - implicitHeight) / 2))
            spacing: 14

            Text {
                objectName: "authHeading"
                Layout.fillWidth: true
                text: root.recoveryMode
                      ? "Sign in again"
                      : (root.authRoute === "createAccount" ? "Create account" : "Sign in")
                color: root.textMain
                font.pixelSize: 28
                font.weight: Font.Bold
                wrapMode: Text.WordWrap
                Accessible.name: text
                Accessible.role: Accessible.Heading
            }

            Text {
                objectName: "authGuidance"
                Layout.fillWidth: true
                text: root.recoveryMode
                      ? "Your sign-in expired. Your changes are saved on this device. Sign in again to sync."
                      : (root.authRoute === "createAccount"
                         ? "Create your free account to keep your vocabulary available across your devices."
                         : "An account and internet connection are required for your first sign-in. After that, your vocabulary is available offline.")
                color: root.textMuted
                font.pixelSize: 14
                lineHeight: 1.25
                wrapMode: Text.WordWrap
                Accessible.name: text
                Accessible.role: Accessible.StaticText
            }

            Loader {
                id: formLoader
                objectName: "authFormLoader"
                Layout.fillWidth: true
                Layout.preferredHeight: item ? item.implicitHeight : 0
                sourceComponent: root.authRoute === "createAccount" && !root.recoveryMode
                                 ? createAccountForm : signInForm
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
                Accessible.name: visible ? "Authentication error: " + text : ""
                Accessible.role: Accessible.AlertMessage
            }
        }
    }

    Component {
        id: signInForm

        DLSignInForm {
            width: formLoader.width
            manager: appStateManager
            recoveryMode: root.recoveryMode
            accentColor: root.blue
            textColor: root.textMain
            mutedColor: root.textMuted
            errorColor: root.errorText
            onCreateAccountRequested: root.authRoute = "createAccount"
            onFocusedItemChanged: item => root.revealItem(item)
        }
    }

    Component {
        id: createAccountForm

        DLCreateAccountForm {
            width: formLoader.width
            manager: appStateManager
            accentColor: root.blue
            textColor: root.textMain
            mutedColor: root.textMuted
            errorColor: root.errorText
            onSignInRequested: root.authRoute = "signIn"
            onFocusedItemChanged: item => root.revealItem(item)
        }
    }
}
