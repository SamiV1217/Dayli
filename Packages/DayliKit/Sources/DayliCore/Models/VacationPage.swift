import Foundation
import SwiftData

/// Settings saved in a Vacation page's `payload`.
///
/// A trip has a place and a run of days. Each day shows its calendar events
/// (read from EventKit, never stored; only ticks are) and any number of
/// entries to write or draw. The trip journal and the notes are `JournalEntry` rows of kind
/// `.vacation`, tied to the page by `pageID`.
public struct VacationPageSettings: Codable, Equatable, Sendable {
    public var place: String = ""
    public var start: DayKey?
    public var end: DayKey?
    /// `WeekPageSettings.eventKey` values of ticked events.
    public var doneEventKeys: [String] = []

    /// The longest trip a page lays out day by day.
    public static let maxDays = 60

    public init(place: String = "", start: DayKey? = nil, end: DayKey? = nil, doneEventKeys: [String] = []) {
        self.place = place
        self.start = start
        self.end = end
        self.doneEventKeys = doneEventKeys
    }

    /// Every day from `start` to `end`, at most `maxDays`. Empty until both
    /// dates are set; a trip that ends before it starts is one day.
    public var days: [DayKey] {
        guard let start, let end else { return [] }
        var days = [start]
        while let last = days.last, last < end, days.count < Self.maxDays {
            days.append(last.adding(days: 1))
        }
        return days
    }

    public var isPlanned: Bool { start != nil && end != nil }

    public func isDone(_ key: String) -> Bool { doneEventKeys.contains(key) }

    public mutating func setDone(_ key: String, _ done: Bool) {
        var keys = Set(doneEventKeys)
        if done { keys.insert(key) } else { keys.remove(key) }
        doneEventKeys = keys.sorted()
    }
}

extension DayliSchemaV1.Page {
    public var vacationSettings: VacationPageSettings {
        decodePayload(VacationPageSettings.self) ?? VacationPageSettings()
    }
}

extension DayliSchemaV1.Notebook {
    /// The trip's free writing: one per Vacation page, latest edit wins.
    public func tripJournal(on pageID: UUID) -> JournalEntry? {
        (journalEntries ?? [])
            .filter { $0.deletedAt == nil && $0.kind == .vacation && $0.pageID == pageID && $0.dayRaw == nil }
            .max { ($0.updatedAt, $0.id.uuidString) < ($1.updatedAt, $1.id.uuidString) }
    }

    /// The entries on one day of a trip, oldest first. A day can hold any
    /// number. Scoped to the page, so they never show up on a Week page that
    /// covers the same day.
    public func tripDayNotes(for day: DayKey, on pageID: UUID) -> [JournalEntry] {
        (journalEntries ?? [])
            .filter { $0.deletedAt == nil && $0.kind == .vacation && $0.pageID == pageID && $0.dayRaw == day.rawValue }
            .sorted { ($0.createdAt, $0.id.uuidString) < ($1.createdAt, $1.id.uuidString) }
    }
}
