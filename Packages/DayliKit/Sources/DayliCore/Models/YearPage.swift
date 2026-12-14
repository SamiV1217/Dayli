/// The pages that follow a whole year. Every notebook has all of them, so
/// they aren't stored as `Page` records: there is nothing to create, sync or
/// deduplicate.
public enum YearPageKind: String, CaseIterable, Sendable {
    case birthdays, goals, trackers

    public var title: String {
        switch self {
        case .goals: "Year goals"
        case .birthdays: "Birthdays"
        case .trackers: "Trackers"
        }
    }
}
