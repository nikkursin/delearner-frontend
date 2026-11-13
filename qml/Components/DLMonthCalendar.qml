pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts

Item {
    id: root

    property string todayIso: ""
    property var completedDates: []
    property var calendarLocale: Qt.locale()
    property int firstDayOfWeek: calendarLocale.firstDayOfWeek

    readonly property var dateParts: todayIso.split("-")
    readonly property int calendarYear: dateParts.length === 3 ? Number(dateParts[0]) : 0
    readonly property int calendarMonth: dateParts.length === 3 ? Number(dateParts[1]) : 0
    readonly property int daysInMonth: calendarYear > 0 && calendarMonth > 0
                                       ? new Date(calendarYear, calendarMonth, 0).getDate()
                                       : 0
    readonly property int leadingBlankCount: firstDateOffset()
    readonly property var weekdayLabels: buildWeekdayLabels()
    readonly property var calendarCells: buildCalendarCells()

    objectName: "monthCalendar"
    implicitHeight: calendarLayout.implicitHeight

    function padded(value) {
        return value < 10 ? "0" + value : String(value)
    }

    function isoDate(day) {
        return calendarYear + "-" + padded(calendarMonth) + "-" + padded(day)
    }

    function dateForDay(day) {
        return new Date(calendarYear, calendarMonth - 1, day, 12, 0, 0, 0)
    }

    function firstDateOffset() {
        if (calendarYear <= 0 || calendarMonth <= 0)
            return 0
        var jsWeekday = new Date(calendarYear, calendarMonth - 1, 1, 12, 0, 0, 0).getDay()
        var qtWeekday = jsWeekday === 0 ? 7 : jsWeekday
        return (qtWeekday - firstDayOfWeek + 7) % 7
    }

    function buildWeekdayLabels() {
        var labels = []
        var monday = new Date(2024, 0, 1, 12, 0, 0, 0)
        for (var index = 0; index < 7; ++index) {
            var weekday = ((firstDayOfWeek - 1 + index) % 7)
            var date = new Date(monday.getFullYear(), monday.getMonth(), monday.getDate() + weekday, 12, 0, 0, 0)
            labels.push(date.toLocaleDateString(calendarLocale, "ddd"))
        }
        return labels
    }

    function stateForDay(day) {
        var iso = isoDate(day)
        var isToday = iso === todayIso
        var isCompleted = completedDates.indexOf(iso) >= 0
        if (isToday && isCompleted)
            return "today-completed"
        if (isToday)
            return "today-incomplete"
        if (isCompleted)
            return "completed"
        return iso < todayIso ? "past-missed" : "future"
    }

    function buildCalendarCells() {
        var cells = []
        var totalUsedCells = leadingBlankCount + daysInMonth
        var totalCells = totalUsedCells > 0 ? Math.ceil(totalUsedCells / 7) * 7 : 0
        for (var index = 0; index < totalCells; ++index) {
            var day = index - leadingBlankCount + 1
            cells.push(day >= 1 && day <= daysInMonth
                       ? ({ day: day, state: stateForDay(day), iso: isoDate(day) })
                       : ({ day: 0, state: "blank", iso: "" }))
        }
        return cells
    }

    function stateDescription(state) {
        if (state === "today-completed")
            return "today, learning day completed"
        if (state === "today-incomplete")
            return "today, not yet completed"
        if (state === "completed")
            return "learning day completed"
        if (state === "past-missed")
            return "past day without completion"
        return "future day"
    }

    function accessibleName(day, state) {
        return dateForDay(day).toLocaleDateString(calendarLocale, Locale.LongFormat)
                + ", " + stateDescription(state)
    }

    ColumnLayout {
        id: calendarLayout

        anchors {
            left: parent.left
            right: parent.right
            top: parent.top
        }
        spacing: 3

        Text {
            objectName: "monthCalendarHeading"
            Layout.fillWidth: true
            Layout.preferredHeight: 22
            text: root.calendarYear > 0
                  ? root.dateForDay(1).toLocaleDateString(root.calendarLocale, "MMMM yyyy")
                  : ""
            color: "#3f3f3f"
            font.pixelSize: 14
            font.weight: Font.DemiBold
            horizontalAlignment: Text.AlignHCenter
            verticalAlignment: Text.AlignVCenter
            Accessible.role: Accessible.Heading
            Accessible.name: text
        }

        GridLayout {
            Layout.fillWidth: true
            columns: 7
            columnSpacing: 2
            rowSpacing: 1

            Repeater {
                model: root.weekdayLabels

                delegate: Text {
                    required property string modelData
                    Layout.fillWidth: true
                    Layout.preferredHeight: 18
                    text: modelData
                    color: "#8a8a8a"
                    font.pixelSize: 10
                    font.weight: Font.DemiBold
                    horizontalAlignment: Text.AlignHCenter
                    verticalAlignment: Text.AlignVCenter
                }
            }

            Repeater {
                model: root.calendarCells

                delegate: Rectangle {
                    id: dayCell

                    required property var modelData
                    readonly property string dayState: modelData.state

                    objectName: modelData.day > 0 ? "monthCalendarDay" + modelData.day : "monthCalendarBlank"
                    Layout.fillWidth: true
                    Layout.preferredHeight: 26
                    radius: 8
                    visible: modelData.day > 0
                    color: dayState === "today-completed" ? "#ff5a19"
                           : dayState === "completed" ? "#1d1d1d"
                           : dayState === "today-incomplete" ? "#fff2ec"
                           : dayState === "past-missed" ? "#f0f0f0"
                           : "transparent"
                    border.width: dayState === "today-incomplete" ? 1 : 0
                    border.color: "#ff5a19"
                    Accessible.name: modelData.day > 0
                                     ? root.accessibleName(modelData.day, dayState)
                                     : ""
                    Accessible.ignored: modelData.day === 0

                    Text {
                        anchors.centerIn: parent
                        text: dayCell.modelData.day > 0 ? String(dayCell.modelData.day) : ""
                        color: dayCell.dayState === "today-completed"
                               || dayCell.dayState === "completed" ? "#ffffff"
                               : dayCell.dayState === "future" ? "#aaaaaa"
                               : "#555555"
                        font.pixelSize: 12
                        font.weight: dayCell.dayState === "today-completed"
                                     || dayCell.dayState === "today-incomplete"
                                     ? Font.Bold : Font.Normal
                    }
                }
            }
        }
    }
}
