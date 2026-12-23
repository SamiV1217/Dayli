import Foundation
import SwiftData

extension DayliSchemaV1 {
    /// A journal, usually one per year. Owns its pages, its color palette
    /// (accent, paper, moods, trackers) and everything logged in it.
    @Model
    public final class Notebook: SyncableRecord {
        public var id: UUID = UUID()
        public var createdAt: Date = Date()
        public var updatedAt: Date = Date()
        public var deletedAt: Date?

        @Attribute(.allowsCloudEncryption) public var title: String = ""
        public var year: Int = 2026
        /// Cover accent color. Per notebook.
        public var accentHex: String = "#F58A3C"
        /// Page paper color. Per notebook.
        public var paperHex: String = "#FFFCF4"
        /// Archived PKDrawing for a hand-drawn cover, stored by `AssetStore`.
        public var coverDrawingID: UUID?
        public var order: Int = 0
        /// Month colors the person picked, as twelve "#RRGGBB" strings,
        /// January first, "" where none was picked. Empty until the first pick.
        public var monthColorHexes: [String] = []
        /// Calendars hidden from this notebook's Schedule pages, as
        /// `CalendarKey` strings. Hiding here never changes iOS Calendar.
        @Attribute(.allowsCloudEncryption) public var hiddenCalendarKeys: [String] = []

        @Relationship(deleteRule: .cascade, inverse: \Page.notebook)
        public var pages: [Page]? = []
        @Relationship(deleteRule: .cascade, inverse: \Mood.notebook)
        public var moods: [Mood]? = []
        @Relationship(deleteRule: .cascade, inverse: \MoodEntry.notebook)
        public var moodEntries: [MoodEntry]? = []
        @Relationship(deleteRule: .cascade, inverse: \Tracker.notebook)
        public var trackers: [Tracker]? = []
        @Relationship(deleteRule: .cascade, inverse: \CycleDay.notebook)
        public var cycleDays: [CycleDay]? = []
        @Relationship(deleteRule: .cascade, inverse: \Workout.notebook)
        public var workouts: [Workout]? = []
        @Relationship(deleteRule: .cascade, inverse: \FinanceItem.notebook)
        public var financeItems: [FinanceItem]? = []
        @Relationship(deleteRule: .cascade, inverse: \BestOfItem.notebook)
        public var bestOfItems: [BestOfItem]? = []
        @Relationship(deleteRule: .cascade, inverse: \GoalItem.notebook)
        public var goalItems: [GoalItem]? = []
        @Relationship(deleteRule: .cascade, inverse: \JournalEntry.notebook)
        public var journalEntries: [JournalEntry]? = []

        public init(title: String, year: Int, accentHex: String = "#F58A3C", paperHex: String = "#FFFCF4", order: Int = 0) {
            self.title = title
            self.year = year
            self.accentHex = accentHex
            self.paperHex = paperHex
            self.order = order
        }

        /// Live (not soft-deleted) pages for `month`, in display order.
        public func pages(for month: MonthKey) -> [Page] {
            (pages ?? [])
                .filter { $0.deletedAt == nil && $0.monthRaw == month.rawValue }
                .sorted { $0.order < $1.order }
        }

        /// The color picked for `month`, or nil if it still has its default.
        public func pickedColorHex(for month: MonthKey) -> String? {
            let index = month.month - 1
            guard monthColorHexes.indices.contains(index), !monthColorHexes[index].isEmpty else { return nil }
            return monthColorHexes[index]
        }

        /// The color `month` is shown in.
        public func colorHex(for month: MonthKey) -> String {
            pickedColorHex(for: month) ?? MonthColors.defaultHex(forMonth: month.month)
        }

        /// Picks a color for `month`; nil goes back to the default.
        public func setColorHex(_ hex: String?, for month: MonthKey) {
            guard hex != pickedColorHex(for: month) else { return }
            var colors = monthColorHexes.count == 12 ? monthColorHexes : Array(repeating: "", count: 12)
            colors[month.month - 1] = hex ?? ""
            monthColorHexes = colors
            touch()
        }

        public func isCalendarHidden(_ key: CalendarKey) -> Bool {
            hiddenCalendarKeys.contains(key.rawValue)
        }

        public func setCalendar(_ key: CalendarKey, hidden: Bool) {
            var keys = Set(hiddenCalendarKeys)
            if hidden { keys.insert(key.rawValue) } else { keys.remove(key.rawValue) }
            hiddenCalendarKeys = keys.sorted()
            touch()
        }

        /// The month's Thoughts writing, if any. Keyed by month rather than
        /// page id, so it survives `DuplicateResolver` keeping the other
        /// device's copy of the page.
        public func thoughtsEntry(for month: MonthKey) -> JournalEntry? {
            monthEntry(.thoughts, for: month)
        }

        /// The month's gratitude list, in order: one entry per line. A line is
        /// its own record, so two devices adding lines never overwrite each
        /// other (no duplicates to resolve).
        public func gratitudeItems(for month: MonthKey) -> [JournalEntry] {
            (journalEntries ?? [])
                .filter { $0.deletedAt == nil && $0.kind == .gratitude && $0.monthRaw == month.rawValue }
                .sorted { ($0.order, $0.createdAt, $0.id.uuidString) < ($1.order, $1.createdAt, $1.id.uuidString) }
        }

        private func monthEntry(_ kind: JournalKind, for month: MonthKey) -> JournalEntry? {
            (journalEntries ?? [])
                .filter { $0.deletedAt == nil && $0.kind == kind && $0.monthRaw == month.rawValue }
                .max { ($0.updatedAt, $0.id.uuidString) < ($1.updatedAt, $1.id.uuidString) }
        }

        /// The goals on a Goals page, in order, undone first kept in place
        /// (done goals stay where the person put them).
        public func goals(on pageID: UUID) -> [GoalItem] {
            (goalItems ?? [])
                .filter { $0.deletedAt == nil && $0.pageID == pageID }
                .sorted { ($0.order, $0.createdAt, $0.id.uuidString) < ($1.order, $1.createdAt, $1.id.uuidString) }
        }

        /// This notebook's live trackers, in display order.
        public var activeTrackers: [Tracker] {
            (trackers ?? []).filter { $0.deletedAt == nil }.sorted { ($0.order, $0.createdAt) < ($1.order, $1.createdAt) }
        }

        /// The Year goals page's goals, in order.
        public var yearGoals: [GoalItem] {
            (goalItems ?? [])
                .filter { $0.deletedAt == nil && $0.isYearGoal }
                .sorted { ($0.order, $0.createdAt, $0.id.uuidString) < ($1.order, $1.createdAt, $1.id.uuidString) }
        }

        /// The note written or drawn on a day of a Week page, if any. One per
        /// day, like moods; `DuplicateResolver` keeps the latest.
        public func dayNote(for day: DayKey) -> JournalEntry? {
            (journalEntries ?? [])
                .filter { $0.deletedAt == nil && $0.kind == .note && $0.dayRaw == day.rawValue }
                .max { ($0.updatedAt, $0.id.uuidString) < ($1.updatedAt, $1.id.uuidString) }
        }

        /// This notebook's live mood palette, in display order.
        public var activeMoods: [Mood] {
            (moods ?? []).filter { $0.deletedAt == nil }.sorted { $0.order < $1.order }
        }

        /// Every mood ever in this palette, including soft-deleted ones, so
        /// old entries still resolve.
        public func mood(withID id: UUID?) -> Mood? {
            guard let id else { return nil }
            return (moods ?? []).first { $0.id == id }
        }
    }
}
