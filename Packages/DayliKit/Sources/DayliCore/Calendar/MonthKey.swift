import Foundation

/// A calendar month ("yyyy-MM"). Month pages, finances and best-of lists are
/// keyed by month.
public struct MonthKey: Hashable, Comparable, Codable, Sendable, CustomStringConvertible {
    public let year: Int
    public let month: Int

    public init?(year: Int, month: Int) {
        guard (1...12).contains(month), (1...9999).contains(year) else { return nil }
        self.year = year
        self.month = month
    }

    init(validYear year: Int, month: Int) {
        self.year = year
        self.month = month
    }

    public init(_ date: Date, calendar: Calendar = .current) {
        let c = calendar.dateComponents([.year, .month], from: date)
        self.init(validYear: c.year!, month: c.month!)
    }

    /// Parses "yyyy-MM".
    public init?(rawValue: String) {
        let parts = rawValue.split(separator: "-", omittingEmptySubsequences: false)
        guard parts.count == 2, parts[0].count == 4, parts[1].count == 2,
              let y = Int(parts[0]), let m = Int(parts[1])
        else { return nil }
        self.init(year: y, month: m)
    }

    public var rawValue: String { String(format: "%04d-%02d", year, month) }
    public var description: String { rawValue }

    public var firstDay: DayKey { DayKey(year: year, month: month, day: 1)! }

    public var numberOfDays: Int {
        DayKey.gregorian.range(of: .day, in: .month, for: firstDay.date(calendar: DayKey.gregorian))!.count
    }

    public var days: [DayKey] {
        (1...numberOfDays).map { DayKey(year: year, month: month, day: $0)! }
    }

    public var next: MonthKey {
        month == 12 ? MonthKey(validYear: year + 1, month: 1) : MonthKey(validYear: year, month: month + 1)
    }

    public var previous: MonthKey {
        month == 1 ? MonthKey(validYear: year - 1, month: 12) : MonthKey(validYear: year, month: month - 1)
    }

    /// All twelve months of `year`.
    public static func months(of year: Int) -> [MonthKey] {
        (1...12).map { MonthKey(validYear: year, month: $0) }
    }

    /// Localized month name, e.g. "October".
    public func name(locale: Locale = .current) -> String {
        var calendar = Calendar(identifier: .gregorian)
        calendar.locale = locale
        return calendar.standaloneMonthSymbols[month - 1]
    }

    public static func < (lhs: MonthKey, rhs: MonthKey) -> Bool {
        (lhs.year, lhs.month) < (rhs.year, rhs.month)
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.singleValueContainer()
        let raw = try container.decode(String.self)
        guard let key = MonthKey(rawValue: raw) else {
            throw DecodingError.dataCorruptedError(in: container, debugDescription: "Invalid month key \(raw)")
        }
        self = key
    }

    public func encode(to encoder: Encoder) throws {
        var container = encoder.singleValueContainer()
        try container.encode(rawValue)
    }
}
