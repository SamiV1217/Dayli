import Foundation
import SwiftData

extension DayliSchemaV1 {
    /// One mood in a notebook's palette (2 to 8 of them, editable in Edit moods).
    /// Palettes are per notebook.
    @Model
    public final class Mood: SyncableRecord {
        public var id: UUID = UUID()
        public var createdAt: Date = Date()
        public var updatedAt: Date = Date()
        public var deletedAt: Date?

        @Attribute(.allowsCloudEncryption) public var name: String = ""
        public var colorHex: String = "#F5B83C"
        public var order: Int = 0

        public var notebook: Notebook?

        public init(name: String, colorHex: String, order: Int, notebook: Notebook?) {
            self.name = name
            self.colorHex = colorHex
            self.order = order
            self.notebook = notebook
        }
    }

    /// The mood logged for one day, plus the shape the person colored in.
    ///
    /// Trends read `moodID`, never the drawing's pixels. When a mood's color
    /// changes, `MoodRecolor` repaints the strokes drawn in the old color.
    @Model
    public final class MoodEntry: SyncableRecord {
        public var id: UUID = UUID()
        public var createdAt: Date = Date()
        public var updatedAt: Date = Date()
        public var deletedAt: Date?

        @Attribute(.allowsCloudEncryption) public var dayRaw: String = ""
        /// Refers to `Mood.id`. A UUID rather than a relationship so a
        /// soft-deleted mood still resolves for old entries.
        public var moodID: UUID?
        public var drawingID: UUID?
        public var thumbnailID: UUID?
        @Attribute(.allowsCloudEncryption) public var note: String = ""

        public var notebook: Notebook?

        public init(day: DayKey, moodID: UUID?, notebook: Notebook?) {
            self.dayRaw = day.rawValue
            self.moodID = moodID
            self.notebook = notebook
        }

        public var day: DayKey? { DayKey(rawValue: dayRaw) }
    }
}
