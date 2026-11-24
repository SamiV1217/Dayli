import Foundation

/// Identifies an iOS calendar in a way that's the same on the person's iPhone and iPad.
///
/// EventKit's `calendarIdentifier` differs between devices and can change
/// after a full calendar sync, so it can't be what a synced notebook stores.
/// The account name plus the calendar name is stable across devices. If the
/// person renames a calendar, it simply shows again until hidden again.
public struct CalendarKey: Hashable, Sendable {
    public let rawValue: String

    /// - Parameters:
    ///   - sourceTitle: `EKCalendar.source.title`, e.g. "iCloud" or a Gmail address.
    ///   - calendarTitle: `EKCalendar.title`, e.g. "Work".
    public init(sourceTitle: String, calendarTitle: String) {
        rawValue = "\(sourceTitle)\u{1F}\(calendarTitle)"
    }
}
