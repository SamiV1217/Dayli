import Foundation
import EventKit
import UIKit
import DayliCore

/// One calendar event as Dayli shows it. Read from EventKit each time and
/// never stored.
struct CalendarEvent: Identifiable, Hashable {
    let id: String
    let day: DayKey
    let title: String
    let start: Date
    let isAllDay: Bool
    /// The key a tick is saved under (`WeekPageSettings.eventKey`).
    let doneKey: String
}

/// Reads the person's iOS calendars for Week (and later Schedule) pages.
///
/// Dayli only reads: it never creates, edits or deletes events. Calendars a
/// notebook hides (`Notebook.hiddenCalendarKeys`) are left out.
@MainActor
final class CalendarEventSource: ObservableObject {
    enum Access: Equatable {
        case notAsked, granted, denied
    }

    @Published private(set) var access: Access
    /// Bumped when the calendar database changes, so pages reload.
    @Published private(set) var revision = 0

    private let store = EKEventStore()
    private var observer: NSObjectProtocol?

    init() {
        access = Self.currentAccess()
        observer = NotificationCenter.default.addObserver(
            forName: .EKEventStoreChanged, object: store, queue: .main
        ) { [weak self] _ in
            Task { @MainActor in self?.revision += 1 }
        }
    }

    deinit {
        if let observer { NotificationCenter.default.removeObserver(observer) }
    }

    private static func currentAccess() -> Access {
        switch EKEventStore.authorizationStatus(for: .event) {
        case .fullAccess: .granted
        case .notDetermined: .notAsked
        default: .denied // denied, restricted, or write-only (which can't read)
        }
    }

    func requestAccess() async {
        _ = try? await store.requestFullAccessToEvents()
        access = Self.currentAccess()
        revision += 1
    }

    /// Events on `days`, grouped by day, in start order (all-day first).
    func events(on days: [DayKey], hiding notebook: Notebook) -> [DayKey: [CalendarEvent]] {
        guard access == .granted, let first = days.min(), let last = days.max() else { return [:] }
        let calendar = Calendar.current
        let start = calendar.startOfDay(for: first.date(calendar: calendar))
        let end = calendar.date(byAdding: .day, value: 1, to: calendar.startOfDay(for: last.date(calendar: calendar)))!

        let visible = store.calendars(for: .event).filter { cal in
            !notebook.isCalendarHidden(CalendarKey(sourceTitle: cal.source.title, calendarTitle: cal.title))
        }
        guard !visible.isEmpty else { return [:] }

        let predicate = store.predicateForEvents(withStart: start, end: end, calendars: visible)
        var result: [DayKey: [CalendarEvent]] = [:]
        let wanted = Set(days)
        for event in store.events(matching: predicate) {
            // An event spanning several days shows on each of them.
            var day = DayKey(max(event.startDate, start), calendar: calendar)
            let lastDay = DayKey(event.endDate.addingTimeInterval(event.isAllDay ? -1 : 0), calendar: calendar)
            repeat {
                if wanted.contains(day) {
                    let minute = calendar.component(.hour, from: event.startDate) * 60 + calendar.component(.minute, from: event.startDate)
                    let title = event.title ?? ""
                    let key = WeekPageSettings.eventKey(
                        day: day, externalID: event.calendarItemExternalIdentifier, title: title, startMinute: minute
                    )
                    result[day, default: []].append(CalendarEvent(
                        id: "\(day.rawValue)|\(event.eventIdentifier ?? key)",
                        day: day,
                        title: title.isEmpty ? "Untitled event" : title,
                        start: event.startDate,
                        isAllDay: event.isAllDay,
                        doneKey: key
                    ))
                }
                day = day.adding(days: 1)
            } while day <= lastDay && day <= last
        }
        for (day, list) in result {
            result[day] = list.sorted { ($0.isAllDay ? 0 : 1, $0.start) < ($1.isAllDay ? 0 : 1, $1.start) }
        }
        return result
    }

    /// Opens Dayli's page in iOS Settings, where calendar access is turned on.
    func openSettings() {
        if let url = URL(string: UIApplication.openSettingsURLString) {
            UIApplication.shared.open(url)
        }
    }
}
