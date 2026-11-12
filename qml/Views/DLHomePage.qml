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
    pagePadding: width < 390 ? 16 : 22
    pageTopPadding: 14
    pageBottomPadding: 24
    pageBackground: "#f4f4f4"

    property var streakState: ({
        currentStreak: 0,
        completedDates: [],
        completedToday: false,
        today: ""
    })
    property var recentDays: []
    property bool homeManualSyncActive: false

    readonly property int canonicalCurrentStreak: Math.max(0, Number(streakState.currentStreak || 0))
    // TODO: Remove after testing
    property bool streakPreviewEnabled: false
    // TODO: Remove after testing
    property int previewStreak: canonicalCurrentStreak
    readonly property int currentStreak: streakPreviewEnabled
                                         ? previewStreak
                                         : canonicalCurrentStreak
    readonly property bool completedToday: streakState.completedToday === true
    readonly property real contentMaxWidth: 760
    readonly property string accountLabel: appStateManager.accountDisplayName
                                                   && appStateManager.accountDisplayName.trim().length > 0
                                               ? appStateManager.accountDisplayName.trim()
                                               : (appStateManager.accountEmail
                                                  && appStateManager.accountEmail.trim().length > 0
                                                  ? appStateManager.accountEmail.trim()
                                                  : "Signed-in account")

    Component.onCompleted: reloadStreak()
    Component.onDestruction: homeManualSyncActive = false

    Connections {
        target: appStateManager

        function onQuizStateChanged() { root.reloadStreak() }
        function onSyncStatusChanged() {
            root.reloadStreak()
            if (root.homeManualSyncActive && !appStateManager.syncBusy)
                root.homeManualSyncActive = false
        }
        function onAuthStateChanged() { root.reloadStreak() }
    }

    function reloadStreak() {
        var state = appStateManager.learningStreakState(32) || ({})
        streakState = state
        // TODO: Remove after testing
        previewStreak = Math.max(0, Number(state.currentStreak || 0))
        recentDays = buildRecentDays(state)
    }

    function buildRecentDays(state) {
        var today = String(state.today || "")
        var parts = today.split("-")
        if (parts.length !== 3)
            return []

        var anchor = new Date(Date.UTC(Number(parts[0]), Number(parts[1]) - 1, Number(parts[2])))
        if (isNaN(anchor.getTime()))
            return []

        var completed = ({})
        var dates = state.completedDates || []
        for (var index = 0; index < dates.length; ++index)
            completed[String(dates[index])] = true

        var result = []
        for (var offset = 6; offset >= 0; --offset) {
            var date = new Date(anchor.getTime())
            date.setUTCDate(anchor.getUTCDate() - offset)
            var iso = date.toISOString().slice(0, 10)
            result.push({
                iso: iso,
                day: date.getUTCDate(),
                completed: completed[iso] === true,
                today: offset === 0
            })
        }
        return result
    }

    function greetingName() {
        var localPart = root.accountLabel.split("@")[0]
        if (!localPart || root.accountLabel === "Signed-in account")
            return "there"
        var words = localPart.replace(/[._\-]+/g, " ").trim()
        if (!words.length)
            return "there"
        return words.charAt(0).toUpperCase() + words.slice(1)
    }

    function accountInitials() {
        var name = greetingName()
        if (name === "there")
            return "DE"
        var words = name.split(/\s+/)
        return words.length > 1
                ? (words[0].charAt(0) + words[words.length - 1].charAt(0)).toUpperCase()
                : words[0].slice(0, Math.min(2, words[0].length)).toUpperCase()
    }

    function storageStatusText() {
        if (appStateManager.syncBusy)
            return "Your learning days are available offline while synchronization finishes."
        if (appStateManager.syncError && appStateManager.syncError.length > 0)
            return "Your learning days are safe on this device. Synchronization will retry when a connection is available."
        return "Learning days are stored on this device and synchronized across your account."
    }

    function requestHomeManualSync() {
        var accepted = appStateManager.requestManualSync()
        homeManualSyncActive = accepted === true && appStateManager.syncBusy
    }

    Item {
        Layout.fillWidth: true
        Layout.maximumWidth: root.contentMaxWidth
        Layout.alignment: Qt.AlignHCenter
        Layout.preferredHeight: 76

        RowLayout {
            anchors.fill: parent
            spacing: 12

            Rectangle {
                id: profileAffordance

                objectName: "homeProfileAffordance"
                Layout.preferredWidth: 48
                Layout.preferredHeight: 48
                radius: width / 2
                color: profileMouse.pressed ? "#252525" : "#161616"

                Accessible.role: Accessible.Button
                Accessible.name: "Open Profile for " + root.accountLabel
                Accessible.onPressAction: appStateManager.goSettingsPage()

                Text {
                    anchors.centerIn: parent
                    text: root.accountInitials()
                    color: "#ffffff"
                    font.pixelSize: 15
                    font.weight: Font.Bold
                }

                MouseArea {
                    id: profileMouse
                    anchors.fill: parent
                    onClicked: appStateManager.goSettingsPage()
                }
            }

            Text {
                objectName: "homeGreeting"
                Layout.fillWidth: true
                text: "Hi, " + root.greetingName()
                color: "#171717"
                font.pixelSize: root.width < 390 ? 19 : 21
                font.weight: Font.Bold
                elide: Text.ElideRight
                Accessible.role: Accessible.Heading
                Accessible.name: text
            }

            AbstractButton {
                id: syncAction

                objectName: "homeSyncAction"
                Layout.preferredWidth: 48
                Layout.preferredHeight: 48
                focusPolicy: Qt.TabFocus
                enabled: !appStateManager.syncBusy
                Accessible.role: Accessible.Button
                Accessible.name: appStateManager.syncError
                                 && appStateManager.syncError.length > 0
                                 ? "Retry synchronization"
                                 : "Synchronize now"
                Accessible.description: appStateManager.syncError
                                        && appStateManager.syncError.length > 0
                                        ? appStateManager.syncError
                                          + " Your learning data remains on this device."
                                        : appStateManager.syncStatus
                onClicked: root.requestHomeManualSync()

                background: Rectangle {
                    objectName: "homeSyncBackground"
                    radius: 16
                    color: syncAction.down ? "#e3e3e3" : "transparent"
                    border.color: syncAction.activeFocus ? "#ff5a19" : "transparent"
                    border.width: syncAction.activeFocus ? 1 : 0
                    opacity: syncAction.enabled ? 1 : 0.62
                }

                contentItem: Item {
                    Image {
                        id: syncIcon

                        objectName: "homeSyncIcon"
                        anchors.centerIn: parent
                        width: 24
                        height: 24
                        source: appStateManager.syncError
                                && appStateManager.syncError.length > 0
                                ? Qt.resolvedUrl("../../assets/icons/sync-refresh-error.svg")
                                : Qt.resolvedUrl("../../assets/icons/sync-refresh-idle.svg")
                        fillMode: Image.PreserveAspectFit
                        sourceSize.width: 24
                        sourceSize.height: 24
                        opacity: syncAction.enabled ? 1 : 0.55
                        transformOrigin: Item.Center

                        RotationAnimator on rotation {
                            objectName: "homeSyncRotation"
                            from: 0
                            to: 360
                            duration: 900
                            loops: Animation.Infinite
                            running: root.homeManualSyncActive
                                     && appStateManager.syncBusy
                            onStopped: syncIcon.rotation = 0
                        }
                    }
                }
            }
        }
    }

    Rectangle {
        id: streakCard

        objectName: "homeStreakCard"
        Layout.fillWidth: true
        Layout.maximumWidth: root.contentMaxWidth
        Layout.alignment: Qt.AlignHCenter
        Layout.topMargin: 8
        implicitHeight: streakContent.implicitHeight + 38
        radius: 24
        color: "#ffffff"

        ColumnLayout {
            id: streakContent

            anchors {
                left: parent.left
                right: parent.right
                top: parent.top
                margins: root.width < 390 ? 17 : 22
            }
            spacing: 7

            Text {
                objectName: "homeStreakEyebrow"
                Layout.fillWidth: true
                text: root.currentStreak === 0
                      ? "READY WHEN YOU ARE"
                      : (root.completedToday ? "NICE WORK TODAY" : "KEEP SHOWING UP")
                color: "#ff5a19"
                font.pixelSize: 11
                font.weight: Font.ExtraBold
                font.letterSpacing: 0.8
            }

            Text {
                objectName: "homeStreakCount"
                Layout.fillWidth: true
                text: root.currentStreak + " day streak"
                color: "#777777"
                font.pixelSize: root.width < 390 ? 31 : 36
                font.weight: Font.Medium
                elide: Text.ElideRight
                Accessible.role: Accessible.Heading
                Accessible.name: text
            }

            Text {
                objectName: "homeStreakSupport"
                Layout.fillWidth: true
                text: root.currentStreak === 0
                      ? "Finish a quiz with at least one answer to begin."
                      : (root.completedToday
                         ? "Today's learning day is complete."
                         : "Finish a quiz today to keep your streak.")
                color: "#8a8a8a"
                font.pixelSize: 13
                wrapMode: Text.WordWrap
            }

            // TODO: Remove after testing
            Loader {
                id: streakPreviewLoader

                objectName: "homeStreakPreviewLoader"
                Layout.fillWidth: true
                active: root.streakPreviewEnabled
                visible: active
                sourceComponent: DLStreakPreview {
                    realStreakValue: root.canonicalCurrentStreak
                    previewValue: root.previewStreak
                    onPreviewValueRequested: value => root.previewStreak = value
                }
            }

            Item {
                Layout.fillWidth: true
                Layout.preferredHeight: root.currentStreak > 0 ? streakDog.implicitHeight : 42
                Layout.topMargin: 11

                Rectangle {
                    visible: root.currentStreak === 0
                    anchors {
                        left: parent.left
                        right: parent.right
                        verticalCenter: parent.verticalCenter
                    }
                    height: 4
                    radius: 2
                    color: "#ececec"
                }

                DLStreakDog {
                    id: streakDog
                    anchors {
                        left: parent.left
                        right: parent.right
                        top: parent.top
                    }
                    streakCount: root.currentStreak
                    availableWidth: width
                }
            }

            RowLayout {
                objectName: "homeRecentDates"
                Layout.fillWidth: true
                Layout.topMargin: 4
                spacing: 4

                Repeater {
                    model: root.recentDays

                    delegate: ColumnLayout {
                        id: dateCell

                        required property var modelData
                        Layout.fillWidth: true
                        spacing: 5

                        Text {
                            objectName: "homeDateLabel_" + dateCell.modelData.iso
                            Layout.fillWidth: true
                            text: String(dateCell.modelData.day)
                            color: dateCell.modelData.today ? "#ff5a19" : "#666666"
                            font.pixelSize: 11
                            font.weight: dateCell.modelData.today ? Font.Bold : Font.Normal
                            horizontalAlignment: Text.AlignHCenter
                        }

                        Rectangle {
                            objectName: "homeDateState_" + dateCell.modelData.iso
                            Layout.alignment: Qt.AlignHCenter
                            Layout.preferredWidth: 27
                            Layout.preferredHeight: 27
                            radius: width / 2
                            color: dateCell.modelData.completed ? "#1d1d1d" : "#f2f2f2"
                            border.width: dateCell.modelData.today && !dateCell.modelData.completed ? 2 : 0
                            border.color: "#ff5a19"
                            Accessible.name: dateCell.modelData.iso
                                             + (dateCell.modelData.completed
                                                ? ", learning day complete"
                                                : (dateCell.modelData.today ? ", today, not yet complete" : ", not complete"))

                            Text {
                                anchors.centerIn: parent
                                text: dateCell.modelData.completed ? "✓" : ""
                                color: "#ffffff"
                                font.pixelSize: 15
                                font.weight: Font.Bold
                            }
                        }
                    }
                }
            }

            Text {
                objectName: "homeStreakAction"
                Layout.fillWidth: true
                Layout.topMargin: 5
                text: root.currentStreak === 0
                      ? "Your first completed learning day will appear here."
                      : (root.completedToday
                         ? "Come back tomorrow to continue your streak."
                         : "Complete today's quiz to reach day " + (root.currentStreak + 1) + ".")
                color: "#777777"
                font.pixelSize: 12
                wrapMode: Text.WordWrap
            }
        }
    }

    Text {
        objectName: "homeStorageStatus"
        Layout.fillWidth: true
        Layout.maximumWidth: root.contentMaxWidth
        Layout.alignment: Qt.AlignHCenter
        Layout.topMargin: 14
        text: root.storageStatusText()
        color: "#767676"
        font.pixelSize: 12
        lineHeight: 1.2
        wrapMode: Text.WordWrap
        horizontalAlignment: Text.AlignHCenter
    }
}
