// TODO: Remove after testing
pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Controls
import QtQuick.Layouts

Rectangle {
    id: root

    property int realStreakValue: 0
    property int previewValue: realStreakValue
    signal previewValueRequested(int value)

    objectName: "streakPreviewControl"
    implicitHeight: previewLayout.implicitHeight + 18
    radius: 12
    color: "#fff4ee"
    border.color: "#ffd4c2"

    ColumnLayout {
        id: previewLayout

        anchors {
            fill: parent
            margins: 9
        }
        spacing: 5

        Text {
            objectName: "streakPreviewLabel"
            Layout.fillWidth: true
            text: root.previewValue === root.realStreakValue
                  ? "Preview: " + root.previewValue + " days (matches real streak)"
                  : "Preview: " + root.previewValue + " days (real: " + root.realStreakValue + ")"
            color: "#7a351a"
            font.pixelSize: 11
            font.weight: Font.DemiBold
        }

        Slider {
            id: previewSlider

            objectName: "streakPreviewSlider"
            Layout.fillWidth: true
            from: 0
            to: 30
            stepSize: 1
            snapMode: Slider.SnapAlways
            value: root.previewValue
            focusPolicy: Qt.TabFocus
            Accessible.role: Accessible.Slider
            Accessible.name: "Preview streak length"
            Accessible.description: "Developer-only visual preview. Real streak is "
                                    + root.realStreakValue + " days."
            onValueChanged: root.previewValueRequested(Math.round(value))
        }
    }
}
