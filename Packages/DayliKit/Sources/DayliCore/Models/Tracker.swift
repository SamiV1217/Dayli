import Foundation
import SwiftData

extension DayliSchemaV1 {
    /// A habit tracker ("Water", "Reading") with three level colors.
    /// Trends are computed from entries, never stored.
    @Model
    public final class Tracker: SyncableRecord {
        public var id: UUID = UUID()
        public var createdAt: Date = Date()
        public var updatedAt: Date = Date()
        public var deletedAt: Date?

        @Attribute(.allowsCloudEncryption) public var name: String = ""
        /// Exactly three hex colors, lightest level first.
        public var levelColorHexes: [String] = ["#DCEFEA", "#5FB8A8", "#1B6B61"]
        public var order: Int = 0

        public var notebook: Notebook?

        @Relationship(deleteRule: .cascade, inverse: \TrackerEntry.tracker)
        public var entries: [TrackerEntry]? = []

        public init(name: String, levelColorHexes: [String], order: Int, notebook: Notebook?) {
            self.name = name
            self.levelColorHexes = levelColorHexes
            self.order = order
            self.notebook = notebook
        }
    }

    @Model
    public final class TrackerEntry: SyncableRecord {
        public var id: UUID = UUID()
        public var createdAt: Date = Date()
        public var updatedAt: Date = Date()
        public var deletedAt: Date?

        public var dayRaw: String = ""
        /// 1...3, matching `Tracker.levelColorHexes`. No entry means level 0.
        public var level: Int = 1

        public var tracker: Tracker?

        public init(day: DayKey, level: Int, tracker: Tracker?) {
            self.dayRaw = day.rawValue
            self.level = min(max(level, 1), 3)
            self.tracker = tracker
        }

        public var day: DayKey? { DayKey(rawValue: dayRaw) }
    }
}
