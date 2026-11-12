pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import "../Components"

DLAppPage {
    id: root

    title: ""
    showHeader: false
    activeTab: "home"
    pagePadding: width < 390 ? 16 : 20
    pageTopPadding: 14
    pageBottomPadding: 18
    pageBackground: "#f4f5f7"

    property int totalWords: 0
    property int totalGroups: 0
    property double databaseBytes: -1
    property string statusMessage: ""
    property bool statusIsError: false

    readonly property real profileMaxWidth: 760
    readonly property bool reauthenticationRequired: appStateManager.authState === "reauthentication_required"
    readonly property string accountLabel: appStateManager.accountDisplayName
                                                   && appStateManager.accountDisplayName.trim().length > 0
                                               ? appStateManager.accountDisplayName.trim()
                                               : (appStateManager.accountEmail
                                                  && appStateManager.accountEmail.trim().length > 0
                                                  ? appStateManager.accountEmail.trim()
                                                  : "Signed-in account")
    readonly property color green: "#25875a"
    readonly property color greenSoft: "#e9f6ef"
    readonly property color amber: "#a86612"
    readonly property color amberSoft: "#fff3d8"
    readonly property color red: "#c93645"
    readonly property color redSoft: "#fff0f1"
    readonly property color fieldBg: "#f6f7f9"

    Component.onCompleted: reloadStats()

    Connections {
        target: appStateManager

        function onWordsChanged() {
            root.reloadStats()
        }
    }

    function reloadStats() {
        var stats = appStateManager.databaseStats()
        totalWords = Number(stats.word_count || 0)
        totalGroups = Number(stats.group_count || 0)
        databaseBytes = Number(stats.db_size_bytes === undefined ? -1 : stats.db_size_bytes)
        showErrorFromManager()
    }

    function showErrorFromManager() {
        if (appStateManager.lastError && appStateManager.lastError.length > 0) {
            showStatus(appStateManager.lastError, true)
        }
    }

    function showStatus(message, isError) {
        statusMessage = message
        statusIsError = isError
        statusTimer.restart()
    }

    function formatDatabaseSize(bytes) {
        if (bytes < 0) {
            return "Not available"
        }

        if (bytes < 1024) {
            return bytes + " B"
        }

        if (bytes < 1024 * 1024) {
            return (bytes / 1024).toFixed(1) + " KB"
        }

        return (bytes / (1024 * 1024)).toFixed(1) + " MB"
    }

    function accountInitials(label) {
        var localPart = (label || "").split("@")[0]
        var pieces = localPart.split(/[._\-\s]+/).filter(function(piece) {
            return piece.length > 0
        })

        if (pieces.length === 0) {
            return "DE"
        }

        if (pieces.length === 1) {
            return pieces[0].slice(0, Math.min(2, pieces[0].length)).toUpperCase()
        }

        return String(pieces[0].charAt(0) + pieces[pieces.length - 1].charAt(0)).toUpperCase()
    }

    Timer {
        id: statusTimer

        interval: 4200
        repeat: false

        onTriggered: root.statusMessage = ""
    }

    DLCustomPopup {
        id: deleteAllDialog
        objectName: "deleteAllConfirmation"

        titleText: "Delete all data?"
        messageText: "This permanently deletes all saved vocabulary and groups. This action cannot be undone."
        primaryText: "Delete"
        secondaryText: "Cancel"
        destructive: true
        cardBg: root.cardBg
        fieldBg: root.fieldBg
        textMain: root.textMain
        textMuted: root.textMuted
        line: root.line
        primaryColor: root.blue
        destructiveColor: root.red

        onPrimaryClicked: {
            if (appStateManager.deleteAllData()) {
                root.reloadStats()
                root.showStatus("All vocabulary and groups deleted.", false)
            } else {
                root.showStatus(appStateManager.lastError || "Delete failed.", true)
            }
            deleteAllDialog.close()
        }
    }

    DLCustomPopup {
        id: signOutDialog
        objectName: "signOutConfirmation"

        titleText: "Sign out?"
        messageText: "This removes this account and its cached data from this device. It does not delete your account or data on other devices."
        primaryText: "Sign out"
        secondaryText: "Cancel"
        destructive: true
        cardBg: root.cardBg
        fieldBg: root.fieldBg
        textMain: root.textMain
        textMuted: root.textMuted
        line: root.line
        primaryColor: root.blue
        destructiveColor: root.red

        onPrimaryClicked: {
            signOutDialog.close()
            if (!appStateManager.signOut()) {
                root.showStatus(appStateManager.lastError || "Could not sign out safely.", true)
            }
        }
    }

    Item {
        id: accountHeader
        objectName: "profileAccountHeader"

        Layout.fillWidth: true
        Layout.maximumWidth: root.profileMaxWidth
        Layout.alignment: Qt.AlignHCenter
        Layout.preferredHeight: root.width < 390 ? 190 : 210
        Layout.bottomMargin: 16

        AbstractButton {
            id: backAction
            objectName: "profileBackAction"
            anchors {
                left: parent.left
                top: parent.top
                topMargin: 4
            }
            width: 44
            height: 44
            focusPolicy: Qt.TabFocus
            Accessible.role: Accessible.Button
            Accessible.name: "Back to Home"
            onClicked: appStateManager.goHomePage()

            background: Rectangle {
                radius: 15
                color: backAction.down ? "#e3e5e9" : root.cardBg
                border.color: backAction.activeFocus ? root.blue : root.line
                border.width: 1
            }

            contentItem: Text {
                text: "‹"
                color: root.textMain
                font.pixelSize: 31
                font.weight: Font.Medium
                horizontalAlignment: Text.AlignHCenter
                verticalAlignment: Text.AlignVCenter
            }
        }

        ColumnLayout {
            anchors.centerIn: parent
            width: Math.min(parent.width - 96, 440)
            spacing: 5

            Rectangle {
                Layout.alignment: Qt.AlignHCenter
                Layout.preferredWidth: root.width < 390 ? 82 : 94
                Layout.preferredHeight: width
                radius: width / 2
                color: "#202124"
                border.color: "#ffffff"
                border.width: 4

                Text {
                    anchors.centerIn: parent
                    text: root.accountInitials(root.accountLabel)
                    color: "white"
                    font.pixelSize: parent.width < 90 ? 25 : 29
                    font.weight: Font.ExtraBold
                }
            }

            Text {
                objectName: "profileHeading"
                Layout.fillWidth: true
                text: "Profile"
                color: root.textMain
                font.pixelSize: root.width < 390 ? 25 : 28
                font.weight: Font.ExtraBold
                horizontalAlignment: Text.AlignHCenter
                elide: Text.ElideRight
                Accessible.role: Accessible.Heading
                Accessible.name: text
            }

            Text {
                objectName: "profileAccountLabel"
                Layout.fillWidth: true
                text: root.accountLabel
                textFormat: Text.PlainText
                color: root.textMuted
                font.pixelSize: 14
                horizontalAlignment: Text.AlignHCenter
                elide: Text.ElideMiddle
            }

            Text {
                objectName: "profileAccountState"
                Layout.fillWidth: true
                text: root.reauthenticationRequired ? "Sign-in required" : "Signed in"
                color: root.reauthenticationRequired ? root.amber : root.green
                font.pixelSize: 13
                font.weight: Font.Bold
                horizontalAlignment: Text.AlignHCenter
                elide: Text.ElideRight
            }
        }
    }

    Rectangle {
        objectName: "profileTransientStatus"
        visible: root.statusMessage.length > 0
        Layout.fillWidth: true
        Layout.maximumWidth: root.profileMaxWidth
        Layout.alignment: Qt.AlignHCenter
        Layout.bottomMargin: visible ? 16 : 0
        implicitHeight: statusLabel.implicitHeight + 26
        radius: 14
        color: root.statusIsError ? root.redSoft : root.greenSoft
        border.color: root.statusIsError ? root.red : root.green
        border.width: 1

        Text {
            id: statusLabel

            anchors {
                left: parent.left
                right: parent.right
                verticalCenter: parent.verticalCenter
                leftMargin: 15
                rightMargin: 15
            }
            text: root.statusMessage
            textFormat: Text.PlainText
            color: root.statusIsError ? root.red : root.green
            font.pixelSize: 14
            font.weight: Font.DemiBold
            wrapMode: Text.WordWrap
        }
    }

    ProfileSectionCard {
        objectName: "profileReferenceSection"
        title: "Account & app"
        subtitle: "More profile features are planned"

        ProfileActionRow {
            objectName: "profilePlaceholder_accountInfo"
            label: "Account Info"
            value: "Account details are not available yet"
            iconText: "ID"
            actionText: "Coming soon"
            enabled: false
        }

        ProfileActionRow {
            objectName: "profilePlaceholder_sounds"
            label: "Sounds"
            value: "Sound preferences are not available yet"
            iconText: "♪"
            actionText: "Coming soon"
            enabled: false
        }

        ProfileActionRow {
            objectName: "profilePlaceholder_notifications"
            label: "Notifications"
            value: "Notification preferences are not available yet"
            iconText: "!"
            actionText: "Coming soon"
            enabled: false
        }

        ProfileActionRow {
            objectName: "profilePlaceholder_aboutUs"
            label: "About Us"
            value: "Product information is not available yet"
            iconText: "i"
            actionText: "Coming soon"
            enabled: false
        }

        ProfileActionRow {
            objectName: "profilePlaceholder_shareWithFriends"
            label: "Share with Friends"
            value: "Sharing is not available yet"
            iconText: "↗"
            actionText: "Coming soon"
            enabled: false
        }

        ProfileActionRow {
            objectName: "profilePlaceholder_helpSupport"
            label: "Help & Support"
            value: "Support tools are not available yet"
            iconText: "?"
            actionText: "Coming soon"
            enabled: false
        }
    }

    ProfileSectionCard {
        objectName: "profileStatisticsSection"
        title: "Your vocabulary"
        subtitle: "A quick view of the learning data stored on this device"

        RowLayout {
            Layout.fillWidth: true
            spacing: 10

            StatTile {
                objectName: "profileWordsStat"
                label: "Words"
                value: root.totalWords.toString()
                accentColor: root.blue
            }

            StatTile {
                objectName: "profileGroupsStat"
                label: "Groups"
                value: root.totalGroups.toString()
                accentColor: root.green
            }
        }

        ProfileInfoRow {
            objectName: "profileDatabaseSize"
            label: "Local database"
            value: root.formatDatabaseSize(root.databaseBytes)
            iconText: "DB"
        }
    }

    ProfileSectionCard {
        objectName: "profileSynchronizationSection"
        title: "Synchronization"
        subtitle: "Keep your saved learning data available across your devices"

        Rectangle {
            objectName: "profileSyncHealth"
            Layout.fillWidth: true
            implicitHeight: syncHealth.implicitHeight + 28
            radius: 16
            color: root.fieldBg

            DLSyncStatus {
                id: syncHealth

                anchors {
                    left: parent.left
                    right: parent.right
                    verticalCenter: parent.verticalCenter
                    leftMargin: 14
                    rightMargin: 14
                }
                status: appStateManager.syncStatus
                error: appStateManager.syncError
                busy: appStateManager.syncBusy
            }
        }

        Text {
            objectName: "reauthenticationMessage"
            visible: root.reauthenticationRequired
            Layout.fillWidth: true
            text: "Your sign-in expired. Your changes are saved on this device. Sign in again to sync."
            color: root.amber
            font.pixelSize: 14
            font.weight: Font.DemiBold
            lineHeight: 1.2
            wrapMode: Text.WordWrap
        }

        ProfileActionRow {
            objectName: "signInAgainAction"
            visible: root.reauthenticationRequired
            label: "Sign in again"
            value: "Resume sync for this account"
            iconText: "IN"
            actionText: "Continue"
            enabled: !appStateManager.authBusy
            onClicked: appStateManager.beginReauthentication()
        }

        ProfileActionRow {
            objectName: "manualSyncAction"
            label: "Manual sync"
            value: appStateManager.syncBusy ? "Synchronization is in progress" : "Run a sync now"
            iconText: "SY"
            actionText: appStateManager.syncBusy ? "Syncing" : "Sync"
            enabled: !appStateManager.syncBusy
            onClicked: appStateManager.requestManualSync()
        }
    }

    ProfileSectionCard {
        objectName: "profileAccountSection"
        title: "Account"
        subtitle: "Manage this account on the current device"

        ProfileActionRow {
            objectName: "signOutAction"
            label: "Sign out"
            value: "Remove this account and its cached data from this device"
            iconText: "OUT"
            actionText: "Sign out"
            destructive: true
            enabled: !appStateManager.authBusy && !appStateManager.syncBusy
            onClicked: signOutDialog.open()
        }
    }

    ProfileSectionCard {
        objectName: "profileDataSection"
        title: "Data"
        subtitle: "Destructive actions affect vocabulary stored on this device"
        danger: true
        Layout.bottomMargin: 6

        ProfileActionRow {
            objectName: "deleteAllAction"
            label: "Delete all vocabulary/groups"
            value: "Permanently remove all saved words and groups"
            iconText: "!"
            actionText: "Delete"
            destructive: true
            onClicked: deleteAllDialog.open()
        }
    }

    component ProfileSectionCard: Rectangle {
        id: sectionCard

        required property string title
        property string subtitle: ""
        property bool danger: false
        default property alias content: sectionContent.data

        Layout.fillWidth: true
        Layout.maximumWidth: root.profileMaxWidth
        Layout.alignment: Qt.AlignHCenter
        Layout.bottomMargin: 16
        radius: 22
        color: root.cardBg
        border.color: danger ? root.redSoft : root.line
        border.width: 1
        implicitHeight: sectionLayout.implicitHeight + 34

        ColumnLayout {
            id: sectionLayout

            anchors {
                left: parent.left
                right: parent.right
                top: parent.top
                leftMargin: root.width < 390 ? 14 : 18
                rightMargin: root.width < 390 ? 14 : 18
                topMargin: 17
            }
            spacing: 12

            Text {
                Layout.fillWidth: true
                text: sectionCard.title
                color: sectionCard.danger ? root.red : root.textMain
                font.pixelSize: 18
                font.weight: Font.ExtraBold
                elide: Text.ElideRight
            }

            Text {
                visible: sectionCard.subtitle.length > 0
                Layout.fillWidth: true
                text: sectionCard.subtitle
                color: root.textMuted
                font.pixelSize: 13
                lineHeight: 1.2
                wrapMode: Text.WordWrap
            }

            ColumnLayout {
                id: sectionContent

                Layout.fillWidth: true
                spacing: 10
            }
        }
    }

    component StatTile: Rectangle {
        id: statTile

        required property string label
        required property string value
        property color accentColor: root.blue

        Layout.fillWidth: true
        Layout.preferredHeight: 92
        radius: 16
        color: root.fieldBg

        Column {
            anchors.centerIn: parent
            width: parent.width - 20
            spacing: 5

            Text {
                width: parent.width
                text: statTile.value
                textFormat: Text.PlainText
                color: statTile.accentColor
                font.pixelSize: 27
                font.weight: Font.ExtraBold
                horizontalAlignment: Text.AlignHCenter
                elide: Text.ElideRight
            }

            Text {
                width: parent.width
                text: statTile.label
                color: root.textMuted
                font.pixelSize: 13
                font.weight: Font.DemiBold
                horizontalAlignment: Text.AlignHCenter
                elide: Text.ElideRight
            }
        }
    }

    component ProfileInfoRow: Rectangle {
        id: infoRow

        required property string label
        property string value: ""
        property string iconText: ""

        Layout.fillWidth: true
        Layout.preferredHeight: 68
        radius: 16
        color: root.fieldBg

        RowLayout {
            anchors {
                fill: parent
                leftMargin: 14
                rightMargin: 14
            }
            spacing: 12

            ProfileIcon {
                text: infoRow.iconText
            }

            Text {
                Layout.fillWidth: true
                text: infoRow.label
                color: root.textMain
                font.pixelSize: 15
                font.weight: Font.Bold
                elide: Text.ElideRight
            }

            Text {
                text: infoRow.value
                textFormat: Text.PlainText
                color: root.textMuted
                font.pixelSize: 14
                font.weight: Font.DemiBold
                elide: Text.ElideRight
            }
        }
    }

    component ProfileActionRow: AbstractButton {
        id: actionRow

        required property string label
        property string value: ""
        property string iconText: ""
        property string actionText: ""
        property bool destructive: false

        Layout.fillWidth: true
        implicitHeight: value.length > 0 ? 78 : 66
        leftPadding: 14
        rightPadding: 14
        topPadding: 8
        bottomPadding: 8
        hoverEnabled: true
        focusPolicy: Qt.TabFocus
        opacity: enabled ? 1 : 0.72

        Accessible.role: Accessible.Button
        Accessible.name: label
        Accessible.description: value

        background: Rectangle {
            radius: 16
            color: actionRow.down
                   ? (actionRow.destructive ? "#f9dfe2" : "#e8eef8")
                   : (actionRow.hovered ? "#f0f2f6" : root.fieldBg)
            border.color: actionRow.activeFocus ? root.blue : "transparent"
            border.width: actionRow.activeFocus ? 2 : 0
        }

        contentItem: RowLayout {
            spacing: 12

            ProfileIcon {
                text: actionRow.iconText
                foreground: actionRow.destructive ? root.red : root.blue
                backgroundColor: actionRow.destructive ? root.redSoft : "#e8f0fc"
            }

            ColumnLayout {
                Layout.fillWidth: true
                spacing: 3

                Text {
                    Layout.fillWidth: true
                    text: actionRow.label
                    color: actionRow.destructive ? root.red : root.textMain
                    font.pixelSize: 15
                    font.weight: Font.Bold
                    elide: Text.ElideRight
                }

                Text {
                    visible: actionRow.value.length > 0
                    Layout.fillWidth: true
                    text: actionRow.value
                    color: root.textMuted
                    font.pixelSize: 12
                    elide: Text.ElideRight
                }
            }

            Text {
                visible: actionRow.actionText.length > 0 && actionRow.width >= 300
                text: actionRow.actionText
                color: actionRow.destructive ? root.red : root.blue
                font.pixelSize: 13
                font.weight: Font.Bold
                elide: Text.ElideRight
            }

            Text {
                text: "›"
                color: actionRow.destructive ? root.red : root.textMuted
                font.pixelSize: 24
                font.weight: Font.DemiBold
            }
        }
    }

    component ProfileIcon: Rectangle {
        id: profileIcon

        required property string text
        property color foreground: root.blue
        property color backgroundColor: "#e8f0fc"

        Layout.preferredWidth: 40
        Layout.preferredHeight: 40
        radius: 12
        color: profileIcon.backgroundColor

        Text {
            anchors.centerIn: parent
            text: profileIcon.text
            color: profileIcon.foreground
            font.pixelSize: profileIcon.text.length > 1 ? 10 : 17
            font.weight: Font.ExtraBold
        }
    }
}
