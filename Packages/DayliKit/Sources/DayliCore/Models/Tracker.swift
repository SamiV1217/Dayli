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
        /// What each level means to the person ("Walked", "Ran"). Empty means
        /// the key falls back to "Level n".
        @Attribute(.allowsCloudEncryption) public var level1Label: String = ""
        @Attribute(.allowsCloudEncryption) public var level2Label: String = ""
        @Attribute(.allowsCloudEncryption) public var level3Label: String = ""
        /// A `TrackerBannerStyle` raw value. Empty (or one this version doesn't
        /// know) means the default swallowtail ribbon.
        public var bannerStyleRaw: String = ""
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
        /// Nil for a day on the tracker's year grid. A day logged on a month's
        /// Trackers page carries that page's ID, so the two stay separate.
        public var pageID: UUID?

        public var tracker: Tracker?

        public init(day: DayKey, level: Int, tracker: Tracker?, pageID: UUID? = nil) {
            self.dayRaw = day.rawValue
            self.level = min(max(level, 1), 3)
            self.tracker = tracker
            self.pageID = pageID
        }

        public var day: DayKey? { DayKey(rawValue: dayRaw) }
    }
}

/// A named set of three level colors, lightest first. Every color comes with
/// a name, so a tracker's look is never just a color.
public struct TrackerPalette: Identifiable, Hashable, Sendable {
    public let name: String
    public let hexes: [String]
    public var id: String { name }

    public static let all: [TrackerPalette] = [
        TrackerPalette(name: "Teal", hexes: ["#DCEFEA", "#5FB8A8", "#1B6B61"]),
        TrackerPalette(name: "Orange", hexes: ["#FCE0C8", "#F7A866", "#B4501A"]),
        TrackerPalette(name: "Pink", hexes: ["#F8DCE3", "#E58BA3", "#A83A5A"]),
        TrackerPalette(name: "Blue", hexes: ["#D6E6F5", "#6FA3D6", "#245A8F"]),
        TrackerPalette(name: "Purple", hexes: ["#E4DAF5", "#A98BD9", "#5A3C99"]),
        TrackerPalette(name: "Green", hexes: ["#E0EFC8", "#9CC96B", "#4E7D2B"]),
    ]

    public static func named(for hexes: [String]) -> TrackerPalette? {
        all.first { $0.hexes == hexes }
    }
}

/// How a tracker's title banner looks: a ready-made shape in the tracker's
/// color, or one the person drew. The drawing lives in the asset store under
/// `AssetIDs.trackerBannerDrawingID(forTracker:)`.
public enum TrackerBannerStyle: String, CaseIterable, Identifiable, Sendable {
    case swallowtail, flag, scroll, tape, underline, drawn

    public var id: String { rawValue }

    public var title: String {
        switch self {
        case .swallowtail: "Swallowtail"
        case .flag: "Flag"
        case .scroll: "Scroll"
        case .tape: "Tape"
        case .underline: "Underline"
        case .drawn: "Drawn by you"
        }
    }

    /// The ready-made choices, in the order they're offered.
    public static let templates: [TrackerBannerStyle] = [.swallowtail, .flag, .scroll, .tape, .underline]
}

public enum TrackerLevel {
    public static let range = 0...3

    /// One tap moves a day to the next level: none, 1, 2, 3, then none again.
    public static func next(after level: Int) -> Int {
        (min(max(level, 0), 3) + 1) % 4
    }
}

extension Tracker {
    public var bannerStyle: TrackerBannerStyle {
        get { TrackerBannerStyle(rawValue: bannerStyleRaw) ?? .swallowtail }
        set { bannerStyleRaw = newValue.rawValue }
    }

    /// Live entries for the year grid (`page` nil) or for one month page.
    private func liveEntries(onPage page: UUID?) -> [TrackerEntry] {
        (entries ?? []).filter { $0.deletedAt == nil && $0.pageID == page }
    }

    /// 0 when nothing is logged for the day. `page` is a month Trackers
    /// page's ID, or nil for the year grid.
    public func level(on day: DayKey, page: UUID? = nil) -> Int {
        liveEntries(onPage: page)
            .filter { $0.dayRaw == day.rawValue }
            .max { ($0.updatedAt, $0.id.uuidString) < ($1.updatedAt, $1.id.uuidString) }?
            .level ?? 0
    }

    /// Logs a day at `level` (0 clears it). Cleared days become tombstones, as
    /// everywhere else, so the clear syncs.
    @MainActor
    public func setLevel(_ level: Int, on day: DayKey, page: UUID? = nil, in context: ModelContext) {
        let existing = liveEntries(onPage: page).filter { $0.dayRaw == day.rawValue }
        if level <= 0 {
            existing.forEach { $0.markDeleted() }
        } else if let entry = existing.first {
            entry.level = min(level, 3)
            entry.touch()
        } else {
            context.insert(TrackerEntry(day: day, level: level, tracker: self, pageID: page))
        }
    }

    /// The key's text for level 1...3: the person's own words, else "Level n".
    public func keyLabel(for level: Int) -> String {
        let custom: String
        switch level {
        case 1: custom = level1Label
        case 2: custom = level2Label
        case 3: custom = level3Label
        default: return ""
        }
        let trimmed = custom.trimmingCharacters(in: .whitespaces)
        return trimmed.isEmpty ? "Level \(level)" : trimmed
    }

    /// Sets the labels for levels 1...3 together; blanks are kept blank.
    public func setKeyLabels(_ labels: [String]) {
        let padded = (labels + ["", "", ""]).prefix(3).map { $0.trimmingCharacters(in: .whitespaces) }
        level1Label = padded[0]
        level2Label = padded[1]
        level3Label = padded[2]
    }

    public func daysLogged(inMonth month: MonthKey, page: UUID? = nil) -> Int {
        Set(liveEntries(onPage: page).filter { $0.dayRaw.hasPrefix(month.rawValue) }.map(\.dayRaw)).count
    }

    public func daysLogged(inYear year: Int) -> Int {
        Set(liveEntries(onPage: nil).filter { $0.dayRaw.hasPrefix("\(year)-") }.map(\.dayRaw)).count
    }
}
