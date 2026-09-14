import QtQuick
import QtQuick.Controls
import QtQuick.Controls.Basic as Basic
import QtQuick.Layouts

Page {
    id: root

    property real safeAreaTop: 0
    property real safeAreaBottom: 0
    property string errorMessage: ""
    property int stage: 0
    readonly property bool loading: splash.running
    signal finished()

    background: Rectangle { color: "#f6f6f6" }

    // A short presentation-only splash; authentication and sync never wait on a timer.
    Timer {
        id: splash
        interval: 750
        running: true
    }

    Item {
        anchors.centerIn: parent
        width: Math.min(240, root.width * 0.65)
        height: width
        visible: root.loading

        Repeater {
            model: 3
            Rectangle {
                required property int index
                anchors.centerIn: parent
                width: parent.width - index * 24
                height: width
                radius: width / 2
                color: "transparent"
                border.color: "#dedede"
            }
        }
        Rectangle {
            anchors.centerIn: parent
            width: 76
            height: 76
            radius: 20
            color: "#858585"
            Text {
                anchors.centerIn: parent
                text: "DE"
                color: "white"
                font.pixelSize: 32
                font.bold: true
            }
        }
    }

    Flickable {
        id: scroll
        objectName: "onboardingScroll"
        anchors.fill: parent
        anchors.topMargin: root.safeAreaTop
        anchors.bottomMargin: root.safeAreaBottom
        visible: !root.loading
        clip: true
        contentWidth: width
        contentHeight: Math.max(height, stages.implicitHeight + 40)
        boundsBehavior: Flickable.StopAtBounds
        ScrollBar.vertical: ScrollBar {}

        ColumnLayout {
            id: stages
            width: Math.max(0, Math.min(480, scroll.width - 48))
            height: scroll.contentHeight - 40
            anchors.horizontalCenter: parent.horizontalCenter
            y: 20
            spacing: 0

            Basic.Button {
                objectName: "skipButton"
                Layout.alignment: Qt.AlignRight
                Layout.preferredHeight: 44
                Layout.minimumWidth: 72
                opacity: root.stage < 2 ? 1 : 0
                enabled: root.stage < 2
                text: qsTr("Skip")
                Accessible.name: text
                onClicked: root.finished()
                contentItem: Text {
                    text: parent.text
                    color: "white"
                    font.pixelSize: 14
                    horizontalAlignment: Text.AlignHCenter
                    verticalAlignment: Text.AlignVCenter
                }
                background: Rectangle {
                    color: "#858585"
                    radius: height / 2
                }
            }

            Item { Layout.fillHeight: true; Layout.minimumHeight: 40 }

            // Replace this neutral illustration slot when approved assets arrive.
            Rectangle {
                objectName: "illustrationPlaceholder"
                Layout.alignment: Qt.AlignHCenter
                Layout.preferredWidth: Math.min(160, stages.width)
                Layout.preferredHeight: width
                radius: 24
                color: "#d8d8d8"
                Text {
                    anchors.centerIn: parent
                    width: parent.width - 24
                    text: qsTr("Illustration")
                    wrapMode: Text.WordWrap
                    horizontalAlignment: Text.AlignHCenter
                    color: "#777777"
                    font.pixelSize: 16
                }
            }

            Item { Layout.fillHeight: true; Layout.minimumHeight: 56 }

            Text {
                Layout.fillWidth: true
                text: qsTr("You’re all set!")
                color: "#484848"
                font.pixelSize: 28
                font.weight: Font.DemiBold
                horizontalAlignment: Text.AlignHCenter
                wrapMode: Text.WordWrap
            }
            Text {
                Layout.fillWidth: true
                Layout.topMargin: 12
                text: qsTr("Let’s dive in and explore what’s waiting for you.")
                color: "#858585"
                font.pixelSize: 15
                horizontalAlignment: Text.AlignHCenter
                wrapMode: Text.WordWrap
            }
            Row {
                Layout.alignment: Qt.AlignHCenter
                Layout.topMargin: 32
                spacing: 4
                Accessible.role: Accessible.StaticText
                Accessible.name: qsTr("Step %1 of 3").arg(root.stage + 1)
                Repeater {
                    model: 3
                    Rectangle {
                        required property int index
                        width: root.stage === index ? 22 : 10
                        height: 7
                        radius: 4
                        color: root.stage === index ? "#858585" : "#d8d8d8"
                    }
                }
            }
            Text {
                Layout.fillWidth: true
                Layout.topMargin: visible ? 12 : 0
                visible: text.length > 0
                text: root.errorMessage
                color: "#b91c1c"
                wrapMode: Text.WordWrap
            }
            Basic.Button {
                objectName: "continueButton"
                Layout.fillWidth: true
                Layout.topMargin: 28
                Layout.preferredHeight: 56
                text: root.stage < 2 ? qsTr("Continue") : qsTr("Get started")
                onClicked: {
                    if (root.stage < 2)
                        root.stage++
                    else
                        root.finished()
                }
                contentItem: Text {
                    text: parent.text + (root.stage === 2 ? "  →" : "")
                    color: "white"
                    font.pixelSize: 16
                    horizontalAlignment: Text.AlignHCenter
                    verticalAlignment: Text.AlignVCenter
                }
                background: Rectangle {
                    radius: height / 2
                    color: "#858585"
                }
            }
        }
    }
}
