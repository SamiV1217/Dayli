import Foundation

/// How one tracker looks on one month Trackers page, where that differs from
/// the tracker itself. Anything left nil or blank follows the tracker.
public struct TrackerLook: Codable, Equatable, Sendable {
    /// Exactly three hex colors, lightest level first; nil follows the tracker.
    public var levelColorHexes: [String]?
    /// Key text for levels 1...3. A blank entry follows the tracker's.
    public var labels: [String] = ["", "", ""]

    public init(levelColorHexes: [String]? = nil, labels: [String] = ["", "", ""]) {
        self.levelColorHexes = levelColorHexes
        self.labels = (labels + ["", "", ""]).prefix(3).map { $0.trimmingCharacters(in: .whitespaces) }
    }

    /// True when it changes nothing, so it need not be stored.
    public var followsTracker: Bool { levelColorHexes == nil && labels.allSatisfy(\.isEmpty) }
}

/// Settings saved in a month Trackers page's `payload`: each tracker's own
/// colors and key on this page, apart from the tracker and from other months.
public struct TrackersPageSettings: Codable, Equatable, Sendable {
    /// Keyed by the tracker's ID string.
    public var looks: [String: TrackerLook] = [:]

    public init(looks: [String: TrackerLook] = [:]) {
        self.looks = looks
    }

    public func look(for tracker: Tracker) -> TrackerLook {
        looks[tracker.id.uuidString] ?? TrackerLook()
    }

    /// Stores `look`, or forgets it when it matches the tracker.
    public mutating func setLook(_ look: TrackerLook, for tracker: Tracker) {
        looks[tracker.id.uuidString] = look.followsTracker ? nil : look
    }

    /// The three level colors to draw on this page.
    public func colorHexes(for tracker: Tracker) -> [String] {
        let custom = look(for: tracker).levelColorHexes
        return custom?.count == 3 ? custom! : tracker.levelColorHexes
    }

    /// The key text for `level` (1...3) on this page.
    public func keyLabel(for level: Int, tracker: Tracker) -> String {
        let labels = look(for: tracker).labels
        if (1...3).contains(level), labels.indices.contains(level - 1), !labels[level - 1].isEmpty {
            return labels[level - 1]
        }
        return tracker.keyLabel(for: level)
    }
}

extension DayliSchemaV1.Page {
    public var trackersSettings: TrackersPageSettings {
        decodePayload(TrackersPageSettings.self) ?? TrackersPageSettings()
    }
}
