import Foundation
import SwiftData

/// The kinds of page a month can hold. Stored as a raw string so a page type
/// added in a newer app version doesn't break an older one (it shows as
/// unsupported instead).
public enum PageKind: String, Codable, CaseIterable, Sendable {
    case cover
    case mood
    case thoughts
    case week
    case workouts
    case schedule
    case trackers
    case cycle
    case finances
    case goals
    // Optional pages from "Add page".
    case vacation
    case gratitude
    case bestOf

    /// Pages every new month starts with, in order, per the sitemap.
    public static let defaultMonthPages: [PageKind] = [.cover, .mood, .thoughts, .week, .workouts, .schedule]

    /// Pages offered under "Add page".
    public static let optionalPages: [PageKind] = [.vacation, .gratitude, .bestOf, .finances, .trackers, .cycle, .goals]

    public var title: String {
        switch self {
        case .cover: "Cover"
        case .mood: "Mood"
        case .thoughts: "Thoughts"
        case .week: "Week"
        case .workouts: "Workouts"
        case .schedule: "Schedule"
        case .trackers: "Trackers"
        case .cycle: "Cycle"
        case .finances: "Finances"
        case .goals: "Goals"
        case .vacation: "Vacation"
        case .gratitude: "Gratitude"
        case .bestOf: "Best of"
        }
    }
}

extension DayliSchemaV1 {
    /// One page in a month of a notebook.
    ///
    /// Page-level settings (a cover's theme, a vacation's place and dates) go
    /// in `payload` as Codable JSON, so new page kinds don't need a schema
    /// migration. Entries logged on a page (moods, workouts...) are their own
    /// models keyed by day or month.
    @Model
    public final class Page: SyncableRecord {
        public var id: UUID = UUID()
        public var createdAt: Date = Date()
        public var updatedAt: Date = Date()
        public var deletedAt: Date?

        public var monthRaw: String = ""
        public var kindRaw: String = PageKind.cover.rawValue
        public var order: Int = 0
        @Attribute(.allowsCloudEncryption) public var payload: Data?

        public var notebook: Notebook?

        public init(kind: PageKind, month: MonthKey, order: Int, notebook: Notebook?) {
            self.kindRaw = kind.rawValue
            self.monthRaw = month.rawValue
            self.order = order
            self.notebook = notebook
        }

        /// Nil when the page was created by a newer app version.
        public var kind: PageKind? { PageKind(rawValue: kindRaw) }

        public var month: MonthKey? { MonthKey(rawValue: monthRaw) }

        public func decodePayload<T: Decodable>(_ type: T.Type) -> T? {
            guard let payload else { return nil }
            return try? JSONDecoder().decode(type, from: payload)
        }

        public func setPayload<T: Encodable>(_ value: T) throws {
            payload = try JSONEncoder().encode(value)
            touch()
        }
    }
}
