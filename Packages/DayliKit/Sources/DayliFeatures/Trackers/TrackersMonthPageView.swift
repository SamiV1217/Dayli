import SwiftUI
import SwiftData
import DayliCore
import DayliDesignSystem

/// A month's Trackers page: pick one of the notebook's trackers, see the
/// month as a calendar, and tap a day to move it through the levels.
///
/// What is logged here belongs to this page. It is kept apart from the
/// tracker's year grid (`TrackerEntry.pageID`), so the two never change each
/// other.
struct TrackersMonthPageView: View {
    @Environment(\.modelContext) private var context

    let page: Page
    let notebook: Notebook
    let month: MonthKey

    @State private var selectedID: UUID?
    @State private var saveError: String?

    private var trackers: [Tracker] { notebook.activeTrackers }
    private var selected: Tracker? { trackers.first { $0.id == selectedID } ?? trackers.first }

    var body: some View {
        ScrollView {
            VStack(spacing: 20) {
                if let tracker = selected {
                    trackerPicker(tracker)
                    MonthCalendar(tracker: tracker, month: month, pageID: page.id, onTap: tap)
                    LevelKey(tracker: tracker, colors: tracker.levelColorHexes.map { Color(hex: $0) })
                    if let saveError {
                        Label(saveError, systemImage: "exclamationmark.triangle")
                            .font(DayliFont.caption())
                            .foregroundStyle(DayliColor.danger)
                    }
                } else {
                    emptyState
                }
            }
            .padding(24)
        }
        .dayliBackground()
        .navigationBarTitleDisplayMode(.inline)
        .monthHeader("Trackers", hex: notebook.colorHex(for: month))
    }

    /// One chip per tracker, in the tracker's own color, with its name.
    private func trackerPicker(_ current: Tracker) -> some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 10) {
                ForEach(trackers) { tracker in
                    let hex = tracker.levelColorHexes[1]
                    let isSelected = tracker.id == current.id
                    Button { selectedID = tracker.id } label: {
                        Text(tracker.name)
                            .font(DayliFont.body(16, weight: .bold))
                            .foregroundStyle(DayliColor.readableText(on: hex))
                            .padding(.horizontal, 16)
                            .padding(.vertical, 10)
                            .background(Capsule().fill(Color(hex: hex)))
                            .overlay(
                                Capsule().strokeBorder(isSelected ? DayliColor.teal : DayliColor.border,
                                                       lineWidth: isSelected ? 3 : 1)
                            )
                    }
                    .buttonStyle(.plain)
                    .accessibilityAddTraits(isSelected ? .isSelected : [])
                }
            }
            .padding(.vertical, 4)
        }
    }

    private var emptyState: some View {
        VStack(spacing: 8) {
            Text("No trackers yet")
                .font(DayliFont.body(20, weight: .bold))
            Text("Add one from Trackers on the year page, then it shows up here.")
                .font(DayliFont.body())
                .foregroundStyle(DayliColor.mutedInk)
                .multilineTextAlignment(.center)
        }
        .foregroundStyle(DayliColor.ink)
        .padding(.top, 40)
    }

    private func tap(_ tracker: Tracker, _ day: DayKey) {
        tracker.setLevel(TrackerLevel.next(after: tracker.level(on: day, page: page.id)), on: day, page: page.id, in: context)
        do {
            try context.save()
            saveError = nil
        } catch {
            saveError = "Couldn't save that day. Try again."
        }
    }
}

/// One month as a calendar: weekday headers, then a square per day, lined up
/// with the real weekdays.
private struct MonthCalendar: View {
    let tracker: Tracker
    let month: MonthKey
    let pageID: UUID
    let onTap: (Tracker, DayKey) -> Void

    @AppStorage(AppSettings.showColorNumbersKey) private var showNumbers = false
    private let today = DayKey.today()
    private let columns = Array(repeating: GridItem(.flexible(), spacing: 6), count: 7)

    /// Weekday letters starting at the device's first weekday.
    private var weekdayHeaders: [String] {
        let calendar = Calendar.current
        let symbols = calendar.veryShortStandaloneWeekdaySymbols
        let start = calendar.firstWeekday - 1
        return (0..<7).map { symbols[(start + $0) % 7] }
    }

    /// Empty squares before day 1.
    private var leadingBlanks: Int {
        let calendar = Calendar.current
        let weekday = calendar.component(.weekday, from: month.firstDay.date(calendar: calendar))
        return (weekday - calendar.firstWeekday + 7) % 7
    }

    var body: some View {
        VStack(spacing: 8) {
            LazyVGrid(columns: columns, spacing: 6) {
                ForEach(Array(weekdayHeaders.enumerated()), id: \.offset) { _, letter in
                    Text(letter)
                        .font(DayliFont.caption(14, weight: .bold))
                        .foregroundStyle(DayliColor.mutedInk)
                        .accessibilityHidden(true)
                }
            }
            LazyVGrid(columns: columns, spacing: 6) {
                ForEach(0..<leadingBlanks, id: \.self) { _ in Color.clear.aspectRatio(1, contentMode: .fit) }
                ForEach(month.days, id: \.self) { day in cell(day) }
            }
        }
        .frame(maxWidth: 560)
    }

    private func cell(_ day: DayKey) -> some View {
        let level = tracker.level(on: day, page: pageID)
        let colors = tracker.levelColorHexes
        return Button {
            onTap(tracker, day)
        } label: {
            RoundedRectangle(cornerRadius: 8, style: .continuous)
                .fill(level == 0 ? DayliColor.paper : Color(hex: colors[level - 1]))
                .overlay(
                    RoundedRectangle(cornerRadius: 8, style: .continuous)
                        .strokeBorder(day == today ? DayliColor.teal : DayliColor.border, lineWidth: day == today ? 2.5 : 1)
                )
                .overlay {
                    VStack(spacing: 0) {
                        Text("\(day.day)")
                            .font(DayliFont.caption(15, weight: .bold))
                        if showNumbers && level > 0 {
                            Text("\(level)").font(DayliFont.caption(11))
                        }
                    }
                    .foregroundStyle(level == 3 ? DayliColor.creamLight : DayliColor.ink)
                }
                .aspectRatio(1, contentMode: .fit)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(day.date().formatted(.dateTime.weekday(.wide).month(.wide).day()))
        .accessibilityValue(level == 0 ? "Not logged" : "Level \(level) of 3")
        .accessibilityHint("Double tap to change the level")
    }
}
