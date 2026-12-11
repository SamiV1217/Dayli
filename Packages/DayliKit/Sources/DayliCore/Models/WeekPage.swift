import Foundation

/// Settings saved in a Week page's `payload`.
///
/// Each Week page shows one chosen week (a month can hold several Week
/// pages). Calendar events are read from EventKit and never stored; only the
/// person's ticks are.
public struct WeekPageSettings: Codable, Equatable, Sendable {
    /// The first day (Monday) of the week this page shows. Nil only on a page
    /// made before weeks were chosen; it then shows the month's opening week.
    public var weekStart: DayKey?
    /// `WeekPageSettings.eventKey` values of ticked events.
    public var doneEventKeys: [String] = []

    public init(weekStart: DayKey? = nil, doneEventKeys: [String] = []) {
        self.weekStart = weekStart
        self.doneEventKeys = doneEventKeys
    }

    /// The week shown on a page in `month`.
    public func resolvedWeekStart(in month: MonthKey) -> DayKey {
        weekStart ?? month.weekStarts()[0]
    }

    /// Identifies one occurrence of an event the same way on every device.
    /// `externalID` is `EKCalendarItem.calendarItemExternalIdentifier`, which
    /// (unlike EventKit's local IDs) is shared across devices; a repeating
    /// event shares it between occurrences, so the day tells them apart.
    /// Without one, the title and start time stand in.
    public static func eventKey(day: DayKey, externalID: String?, title: String, startMinute: Int) -> String {
        if let externalID, !externalID.isEmpty {
            return "\(day.rawValue)|\(externalID)"
        }
        return "\(day.rawValue)|\(startMinute)|\(title)"
    }

    public func isDone(_ key: String) -> Bool {
        doneEventKeys.contains(key)
    }

    public mutating func setDone(_ key: String, _ done: Bool) {
        var keys = Set(doneEventKeys)
        if done { keys.insert(key) } else { keys.remove(key) }
        doneEventKeys = keys.sorted()
    }
}

extension DayliSchemaV1.Page {
    public var weekSettings: WeekPageSettings {
        decodePayload(WeekPageSettings.self) ?? WeekPageSettings()
    }

    /// The week a Week page shows; nil for other kinds.
    public var weekStart: DayKey? {
        guard kind == .week, let month else { return nil }
        return weekSettings.resolvedWeekStart(in: month)
    }
}
