import Foundation

public extension DayKey {
    /// 1 = Sunday … 7 = Saturday, as in `Calendar`'s `.weekday`.
    var weekday: Int {
        Self.gregorian.component(.weekday, from: date(calendar: Self.gregorian))
    }

    /// The first day of the week this day is in. `firstWeekday` uses
    /// `Calendar` numbering; 2 (Monday) matches the Week design.
    func startOfWeek(firstWeekday: Int = 2) -> DayKey {
        adding(days: -((weekday - firstWeekday + 7) % 7))
    }

    /// The seven days of the week that starts on this day.
    var weekDays: [DayKey] {
        (0..<7).map { adding(days: $0) }
    }
}

public extension MonthKey {
    /// The first day of every week that has at least one day in this month,
    /// in order. A month spans four to six weeks.
    func weekStarts(firstWeekday: Int = 2) -> [DayKey] {
        let last = firstDay.adding(days: numberOfDays - 1)
        var starts: [DayKey] = []
        var start = firstDay.startOfWeek(firstWeekday: firstWeekday)
        while start <= last {
            starts.append(start)
            start = start.adding(days: 7)
        }
        return starts
    }

    /// The week a month's Week page opens on: the one holding `today` when
    /// today is in this month, otherwise the month's first week.
    func initialWeekStart(today: DayKey, firstWeekday: Int = 2) -> DayKey {
        today.monthKey == self ? today.startOfWeek(firstWeekday: firstWeekday) : weekStarts(firstWeekday: firstWeekday)[0]
    }
}
