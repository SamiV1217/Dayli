import Foundation

/// A calendar day as the person experienced it, independent of time zone.
///
/// Day-based entries (moods, trackers, workouts, cycle days) are keyed by
/// `DayKey`, never by a `Date`. A mood logged on "2026-11-23" in Lisbon stays
/// on the 23rd when the device later moves to New York.
///
/// Stored in SwiftData as its `rawValue` ("yyyy-MM-dd"), which sorts correctly
/// as a plain string.
public struct DayKey: Hashable, Comparable, Codable, Sendable, Identifiable, CustomStringConvertible {
    public let year: Int
    public let month: Int
    public let day: Int

    /// Creates a key, returning nil for dates that don't exist (e.g. Feb 30).
    public init?(year: Int, month: Int, day: Int) {
        var components = DateComponents()
        components.year = year
        components.month = month
        components.day = day
        guard components.isValidDate(in: Self.gregorian) else { return nil }
        self.year = year
        self.month = month
        self.day = day
    }

    /// The day `date` falls on in `calendar`'s time zone.
    public init(_ date: Date, calendar: Calendar = .current) {
        let c = calendar.dateComponents([.year, .month, .day], from: date)
        self.year = c.year!
        self.month = c.month!
        self.day = c.day!
    }

    /// Parses "yyyy-MM-dd".
    public init?(rawValue: String) {
        let parts = rawValue.split(separator: "-", omittingEmptySubsequences: false)
        guard parts.count == 3,
              parts[0].count == 4, parts[1].count == 2, parts[2].count == 2,
              let y = Int(parts[0]), let m = Int(parts[1]), let d = Int(parts[2])
        else { return nil }
        self.init(year: y, month: m, day: d)
    }

    public static func today(calendar: Calendar = .current) -> DayKey {
        DayKey(Date(), calendar: calendar)
    }

    public var rawValue: String {
        String(format: "%04d-%02d-%02d", year, month, day)
    }

    public var description: String { rawValue }
    public var id: String { rawValue }

    public var monthKey: MonthKey { MonthKey(validYear: year, month: month) }

    /// Noon on this day in `calendar`'s time zone. Noon avoids DST edge cases
    /// when the result is used for display or EventKit queries.
    public func date(calendar: Calendar = .current) -> Date {
        var c = DateComponents()
        c.year = year
        c.month = month
        c.day = day
        c.hour = 12
        return calendar.date(from: c)!
    }

    /// 0 for Monday through 6 for Sunday, matching the order of the weekday
    /// colors on Week and Gratitude pages.
    public var weekdayIndex: Int {
        let weekday = Self.gregorian.component(.weekday, from: date(calendar: Self.gregorian)) // 1 = Sunday
        return (weekday + 5) % 7
    }

    public func adding(days: Int) -> DayKey {
        let shifted = Self.gregorian.date(byAdding: .day, value: days, to: date(calendar: Self.gregorian))!
        return DayKey(shifted, calendar: Self.gregorian)
    }

    public static func < (lhs: DayKey, rhs: DayKey) -> Bool {
        (lhs.year, lhs.month, lhs.day) < (rhs.year, rhs.month, rhs.day)
    }

    // Encode as the raw string so payloads and the future API stay readable.
    public init(from decoder: Decoder) throws {
        let container = try decoder.singleValueContainer()
        let raw = try container.decode(String.self)
        guard let key = DayKey(rawValue: raw) else {
            throw DecodingError.dataCorruptedError(in: container, debugDescription: "Invalid day key \(raw)")
        }
        self = key
    }

    public func encode(to encoder: Encoder) throws {
        var container = encoder.singleValueContainer()
        try container.encode(rawValue)
    }

    static let gregorian: Calendar = {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = TimeZone(identifier: "UTC")!
        return c
    }()
}
