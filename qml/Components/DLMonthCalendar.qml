pragma ComponentBehavior: Bound

import QtQuick

Item {
    id: root

    property string todayIso: ""
    property var completedDates: []
    property int currentStreak: 0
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
    readonly property var currentStreakDates: buildCurrentStreakDates()
    readonly property string currentStreakStartIso: calculatedCurrentStreakStartIso()
    readonly property bool streakBeginsBeforeVisibleMonth: currentStreak > 0
                                                           && currentStreakStartIso.length > 0
                                                           && currentStreakStartIso < monthStartIso()
    readonly property var calendarCells: buildCalendarCells()
    readonly property int dayRowCount: calendarCells.length > 0
                                       ? calendarCells.length / 7 : 0
    readonly property var streakSegments: buildStreakSegments()
    readonly property int visibleStreakDateCount: currentStreakDates.length
    readonly property int tailCount: visibleStreakDateCount > 0
                                     && !streakBeginsBeforeVisibleMonth ? 1 : 0
    readonly property int faceCount: visibleStreakDateCount > 0 ? 1 : 0
    readonly property int connectorCount: Math.max(0, streakSegments.length - 1)
    readonly property real dayCircleDiameter: 30
    readonly property real dayRowHeight: dayCircleDiameter
    readonly property real trackThickness: 18
    readonly property real calendarGridWidth: Math.min(width, 420)
    readonly property real calendarColumnWidth: calendarGridWidth / 7
    readonly property real calendarGridHeight: dayRowCount * dayRowHeight

    objectName: "monthCalendar"
    implicitHeight: calendarLayout.implicitHeight

    function padded(value) {
        return value < 10 ? "0" + value : String(value)
    }

    function isoDate(day) {
        return calendarYear + "-" + padded(calendarMonth) + "-" + padded(day)
    }

    function isoForDate(date) {
        return date.getFullYear() + "-" + padded(date.getMonth() + 1)
                + "-" + padded(date.getDate())
    }

    function dateForIso(iso) {
        var parts = iso.split("-")
        return parts.length === 3
                ? new Date(Number(parts[0]), Number(parts[1]) - 1,
                           Number(parts[2]), 12, 0, 0, 0)
                : new Date(NaN)
    }

    function dateForDay(day) {
        return new Date(calendarYear, calendarMonth - 1, day, 12, 0, 0, 0)
    }

    function monthStartIso() {
        return calendarYear > 0 && calendarMonth > 0
                ? calendarYear + "-" + padded(calendarMonth) + "-01" : ""
    }

    function firstDateOffset() {
        if (calendarYear <= 0 || calendarMonth <= 0)
            return 0
        var jsWeekday = new Date(calendarYear, calendarMonth - 1, 1,
                                 12, 0, 0, 0).getDay()
        var qtWeekday = jsWeekday === 0 ? 7 : jsWeekday
        return (qtWeekday - firstDayOfWeek + 7) % 7
    }

    function buildWeekdayLabels() {
        var labels = []
        var monday = new Date(2024, 0, 1, 12, 0, 0, 0)
        for (var index = 0; index < 7; ++index) {
            var weekday = ((firstDayOfWeek - 1 + index) % 7)
            var date = new Date(monday.getFullYear(), monday.getMonth(),
                                monday.getDate() + weekday, 12, 0, 0, 0)
            labels.push(date.toLocaleDateString(calendarLocale, "ddd"))
        }
        return labels
    }

    function currentStreakEndDate() {
        if (currentStreak <= 0 || todayIso.length === 0)
            return new Date(NaN)
        var endDate = dateForIso(todayIso)
        if (completedDates.indexOf(todayIso) < 0)
            endDate.setDate(endDate.getDate() - 1)
        return endDate
    }

    function calculatedCurrentStreakStartIso() {
        var endDate = currentStreakEndDate()
        if (isNaN(endDate.getTime()))
            return ""
        endDate.setDate(endDate.getDate() - Math.max(0, currentStreak - 1))
        return isoForDate(endDate)
    }

    function buildCurrentStreakDates() {
        var dates = []
        var endDate = currentStreakEndDate()
        if (isNaN(endDate.getTime()))
            return dates
        var startDate = new Date(endDate.getTime())
        startDate.setDate(startDate.getDate() - Math.max(0, currentStreak - 1))
        for (var date = new Date(startDate.getTime());
             date.getTime() <= endDate.getTime();
             date.setDate(date.getDate() + 1)) {
            var iso = isoForDate(date)
            if (iso.slice(0, 7) === todayIso.slice(0, 7)
                    && completedDates.indexOf(iso) >= 0)
                dates.push(iso)
        }
        return dates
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
        var totalCells = totalUsedCells > 0
                ? Math.ceil(totalUsedCells / 7) * 7 : 0
        for (var index = 0; index < totalCells; ++index) {
            var day = index - leadingBlankCount + 1
            var iso = day >= 1 && day <= daysInMonth ? isoDate(day) : ""
            cells.push(day >= 1 && day <= daysInMonth
                       ? ({ day: day, state: stateForDay(day), iso: iso,
                            inCurrentStreak: currentStreakDates.indexOf(iso) >= 0,
                            row: Math.floor(index / 7), column: index % 7 })
                       : ({ day: 0, state: "blank", iso: "",
                            inCurrentStreak: false,
                            row: Math.floor(index / 7), column: index % 7 }))
        }
        return cells
    }

    function buildStreakSegments() {
        var segments = []
        for (var index = 0; index < calendarCells.length; ++index) {
            var cell = calendarCells[index]
            if (!cell.inCurrentStreak)
                continue
            var segment = segments.length > 0 ? segments[segments.length - 1] : null
            if (!segment || segment.row !== cell.row) {
                segment = ({ row: cell.row, startColumn: cell.column,
                             endColumn: cell.column, dayCount: 1 })
                segments.push(segment)
            } else {
                segment.endColumn = cell.column
                segment.dayCount += 1
            }
        }
        return segments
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

    Column {
        id: calendarLayout

        anchors {
            left: parent.left
            right: parent.right
            top: parent.top
        }
        spacing: 2

        Text {
            objectName: "monthCalendarHeading"
            width: parent.width
            height: 18
            text: root.calendarYear > 0
                  ? root.dateForDay(1).toLocaleDateString(root.calendarLocale,
                                                          "MMMM yyyy")
                  : ""
            color: "#3f3f3f"
            font.pixelSize: 14
            font.weight: Font.DemiBold
            horizontalAlignment: Text.AlignHCenter
            verticalAlignment: Text.AlignVCenter
            Accessible.role: Accessible.Heading
            Accessible.name: text
        }

        Row {
            width: root.calendarGridWidth
            height: 16
            anchors.horizontalCenter: parent.horizontalCenter

            Repeater {
                model: root.weekdayLabels

                delegate: Text {
                    required property string modelData
                    width: root.calendarColumnWidth
                    height: 16
                    text: modelData
                    color: "#8a8a8a"
                    font.pixelSize: 10
                    font.weight: Font.DemiBold
                    horizontalAlignment: Text.AlignHCenter
                    verticalAlignment: Text.AlignVCenter
                }
            }
        }

        Item {
            id: dateGrid

            objectName: "monthCalendarDateGrid"
            width: root.calendarGridWidth
            height: root.calendarGridHeight
            anchors.horizontalCenter: parent.horizontalCenter

            Repeater {
                model: root.streakSegments

                delegate: Rectangle {
                    id: trackSegment

                    required property int index
                    required property var modelData

                    objectName: "monthCalendarStreakSegment" + index
                    x: modelData.startColumn * root.calendarColumnWidth
                       + (root.calendarColumnWidth - root.dayCircleDiameter) / 2
                    y: modelData.row * root.dayRowHeight
                       + (root.dayRowHeight - root.trackThickness) / 2
                    width: (modelData.endColumn - modelData.startColumn)
                           * root.calendarColumnWidth + root.dayCircleDiameter
                    height: root.trackThickness
                    radius: height / 2
                    color: "#1d1d1d"
                    z: 0
                    Accessible.ignored: true
                }
            }

            Repeater {
                model: root.connectorCount

                delegate: Rectangle {
                    required property int index

                    readonly property var upperSegment: root.streakSegments[index]
                    readonly property real edgeCenter: index % 2 === 0
                                                       ? root.calendarGridWidth
                                                         - root.calendarColumnWidth / 2
                                                       : root.calendarColumnWidth / 2

                    objectName: "monthCalendarStreakConnector" + index
                    x: edgeCenter - root.trackThickness / 2
                    y: upperSegment.row * root.dayRowHeight
                       + root.dayRowHeight / 2
                    width: root.trackThickness
                    height: root.dayRowHeight
                    radius: width / 2
                    color: "#1d1d1d"
                    z: 0
                    Accessible.ignored: true
                }
            }

            Image {
                id: dogTail

                readonly property var firstCell: {
                    var matchingCell = root.calendarCells.find(function(cell) {
                        return cell.inCurrentStreak
                    })
                    return matchingCell || ({ row: 0, column: 0 })
                }

                objectName: "monthCalendarDogTail"
                visible: root.tailCount === 1
                width: 20
                height: 36
                x: visible ? Math.max(0,
                                      firstCell.column * root.calendarColumnWidth
                                      + root.calendarColumnWidth / 2
                                      - root.dayCircleDiameter / 2 - width + 7) : 0
                y: visible ? firstCell.row * root.dayRowHeight
                             + (root.dayRowHeight - height) / 2 : 0
                source: Qt.resolvedUrl("../../assets/images/streak_dog_tail.png")
                fillMode: Image.PreserveAspectFit
                smooth: true
                mipmap: true
                z: 1
                Accessible.ignored: true
            }

            Image {
                id: dogFace

                readonly property var lastCell: {
                    var matchingCell = root.calendarCells.slice().reverse().find(function(cell) {
                        return cell.inCurrentStreak
                    })
                    return matchingCell || ({ row: 0, column: 0 })
                }

                objectName: "monthCalendarDogFace"
                visible: root.faceCount === 1
                width: 24
                height: 36
                x: visible ? Math.min(root.calendarGridWidth - width,
                                      lastCell.column * root.calendarColumnWidth
                                      + root.calendarColumnWidth / 2
                                      + root.dayCircleDiameter / 2 - 7) : 0
                y: visible ? lastCell.row * root.dayRowHeight
                             + (root.dayRowHeight - height) / 2 : 0
                source: Qt.resolvedUrl("../../assets/images/streak_dog_face.png")
                fillMode: Image.PreserveAspectFit
                smooth: true
                mipmap: true
                z: 1
                Accessible.ignored: true
            }

            Repeater {
                model: root.calendarCells

                delegate: Item {
                    id: dayCell

                    required property var modelData
                    readonly property string dayState: modelData.state
                    readonly property bool inCurrentStreak: modelData.inCurrentStreak
                    readonly property real circleDiameter: root.dayCircleDiameter

                    objectName: modelData.day > 0
                                ? "monthCalendarDay" + modelData.day
                                : "monthCalendarBlank"
                    x: modelData.column * root.calendarColumnWidth
                    y: modelData.row * root.dayRowHeight
                    width: root.calendarColumnWidth
                    height: root.dayRowHeight
                    z: 2
                    Accessible.role: Accessible.StaticText
                    Accessible.name: modelData.day > 0
                                     ? root.accessibleName(modelData.day, dayState)
                                     : ""
                    Accessible.ignored: modelData.day === 0

                    Rectangle {
                        anchors.centerIn: parent
                        width: root.dayCircleDiameter
                        height: root.dayCircleDiameter
                        radius: width / 2
                        visible: dayCell.modelData.day > 0
                        color: dayCell.dayState === "today-completed" ? "#ff5a19"
                               : dayCell.dayState === "completed" ? "#1d1d1d"
                               : dayCell.dayState === "today-incomplete" ? "#fff2ec"
                               : dayCell.dayState === "past-missed" ? "#f0f0f0"
                               : "#ffffff"
                        border.width: dayCell.inCurrentStreak ? 2 : 1
                        border.color: dayCell.inCurrentStreak ? "#ffffff"
                                      : dayCell.dayState === "today-incomplete"
                                        ? "#ff5a19" : "#e4e4e4"

                        Text {
                            anchors.centerIn: parent
                            text: dayCell.modelData.day > 0
                                  ? String(dayCell.modelData.day) : ""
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
}
