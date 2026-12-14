import SwiftUI
import SwiftData
import DayliCore
import DayliDesignSystem

/// The notebook's Trackers page. "Year" is a spreadsheet-style grid per
/// tracker (a column per month, a row per day); "Month" is a larger calendar
/// with bigger tap targets. A tap on a day moves it to the next level (none,
/// 1, 2, 3, none), and saves at once.
struct TrackersPageView: View {
    @Environment(\.modelContext) private var context

    let notebook: Notebook

    @State private var mode = TrackerViewMode.year
    @State private var month: MonthKey
    @State private var editing: Editing?
    @State private var saveError: String?

    /// The editor sheet's subject; `tracker` is nil when adding.
    private struct Editing: Identifiable {
        let id = UUID()
        let tracker: Tracker?
    }

    init(notebook: Notebook) {
        self.notebook = notebook
        // Today's month when the notebook is for this year, else January.
        let today = MonthKey(Date())
        _month = State(initialValue: today.year == notebook.year ? today : MonthKey(year: notebook.year, month: 1)!)
    }

    private var trackers: [Tracker] { notebook.activeTrackers }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                PageTitle("Trackers", size: 34)
                Picker("View", selection: $mode) {
                    Text("Year").tag(TrackerViewMode.year)
                    Text("Month").tag(TrackerViewMode.month)
                }
                .pickerStyle(.segmented)
                if mode == .month {
                    monthPicker
                } else {
                    Text(String(notebook.year))
                        .font(DayliFont.body(20, weight: .bold))
                        .frame(maxWidth: .infinity)
                }
                if trackers.isEmpty {
                    Text("No trackers yet. Add one, like Water or Reading, then tap a day to log it.")
                        .font(DayliFont.body())
                        .foregroundStyle(DayliColor.mutedInk)
                } else {
                    ForEach(trackers) { tracker in
                        TrackerCard(tracker: tracker, mode: mode, month: month, year: notebook.year, onEdit: { editing = Editing(tracker: tracker) }, onTap: tap)
                    }
                }
                if let saveError {
                    Label(saveError, systemImage: "exclamationmark.triangle")
                        .font(DayliFont.caption())
                        .foregroundStyle(DayliColor.danger)
                }
                Button("Add a tracker") { editing = Editing(tracker: nil) }
                    .buttonStyle(.dayliPrimary)
                    .frame(maxWidth: .infinity)
            }
            .padding(24)
        }
        .dayliBackground()
        .navigationBarTitleDisplayMode(.inline)
        .sheet(item: $editing) { subject in
            TrackerEditorSheet(notebook: notebook, tracker: subject.tracker)
        }
    }

    private var monthPicker: some View {
        HStack {
            Button { step(-1) } label: { Image(systemName: "chevron.left").frame(width: 44, height: 44) }
                .disabled(month.month == 1)
                .accessibilityLabel("Previous month")
            Spacer()
            Text("\(month.name()) \(String(month.year))")
                .font(DayliFont.body(20, weight: .bold))
            Spacer()
            Button { step(1) } label: { Image(systemName: "chevron.right").frame(width: 44, height: 44) }
                .disabled(month.month == 12)
                .accessibilityLabel("Next month")
        }
    }

    private func step(_ delta: Int) {
        if let next = MonthKey(year: month.year, month: month.month + delta) { month = next }
    }

    private func tap(_ tracker: Tracker, _ day: DayKey) {
        tracker.setLevel(TrackerLevel.next(after: tracker.level(on: day)), on: day, in: context)
        do {
            try context.save()
            saveError = nil
        } catch {
            saveError = "Couldn't save that day. Try again."
        }
    }
}

enum TrackerViewMode: Hashable { case year, month }

private struct TrackerCard: View {
    let tracker: Tracker
    let mode: TrackerViewMode
    let month: MonthKey
    let year: Int
    let onEdit: () -> Void
    let onTap: (Tracker, DayKey) -> Void

    private let columns = Array(repeating: GridItem(.flexible(), spacing: 6), count: 7)

    private var colors: [Color] { tracker.levelColorHexes.map { Color(hex: $0) } }

    /// Empty cells before the 1st, so days sit under the right weekday.
    private var leadingBlanks: Int {
        let calendar = Calendar.current
        let weekday = calendar.component(.weekday, from: month.firstDay.date())
        return (weekday - calendar.firstWeekday + 7) % 7
    }

    private var weekdayInitials: [String] {
        let calendar = Calendar.current
        let symbols = calendar.veryShortStandaloneWeekdaySymbols
        return (0..<7).map { symbols[(calendar.firstWeekday - 1 + $0) % 7] }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text(tracker.name).font(DayliFont.body(18, weight: .bold))
                    Text(summary)
                        .font(DayliFont.caption())
                        .foregroundStyle(DayliColor.mutedInk)
                }
                Spacer()
                Button(action: onEdit) { Image(systemName: "pencil").frame(width: 44, height: 44) }
                    .accessibilityLabel("Edit \(tracker.name)")
            }
            if mode == .year {
                YearGrid(tracker: tracker, year: year, colors: colors, onTap: onTap)
            } else {
                monthGrid
            }
        }
        .padding(16)
        .background(RoundedRectangle(cornerRadius: 20, style: .continuous).fill(Color(hex: "#FFFCF4")))
        .overlay(RoundedRectangle(cornerRadius: 20, style: .continuous).strokeBorder(DayliColor.sand))
    }

    private var summary: String {
        let inYear = tracker.daysLogged(inYear: year)
        return mode == .year
            ? "\(inYear) days this year"
            : "\(tracker.daysLogged(inMonth: month)) days this month · \(inYear) this year"
    }

    private var monthGrid: some View {
        VStack {
            LazyVGrid(columns: columns, spacing: 6) {
                ForEach(weekdayInitials.indices, id: \.self) { index in
                    Text(weekdayInitials[index])
                        .font(DayliFont.caption(12))
                        .foregroundStyle(DayliColor.mutedInk)
                        .accessibilityHidden(true)
                }
                ForEach(0..<leadingBlanks, id: \.self) { _ in Color.clear.frame(height: 1) }
                ForEach(month.days) { day in
                    cell(day)
                }
            }
        }
    }

    private func cell(_ day: DayKey) -> some View {
        let level = tracker.level(on: day)
        return Button {
            onTap(tracker, day)
        } label: {
            ZStack {
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .fill(level == 0 ? DayliColor.background : colors[level - 1])
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .strokeBorder(DayliColor.sand)
                VStack(spacing: 1) {
                    Text("\(day.day)")
                        .font(DayliFont.caption(13))
                        .foregroundStyle(level == 3 ? DayliColor.creamLight : DayliColor.ink)
                    // Pips repeat the level, so it never depends on color.
                    HStack(spacing: 2) {
                        ForEach(0..<level, id: \.self) { _ in
                            Circle()
                                .fill(level == 3 ? DayliColor.creamLight : DayliColor.ink)
                                .frame(width: 4, height: 4)
                        }
                    }
                    .frame(height: 4)
                }
            }
            .aspectRatio(1, contentMode: .fit)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(day.date().formatted(.dateTime.month(.wide).day()))
        .accessibilityValue(level == 0 ? "Not logged" : "Level \(level) of 3")
        .accessibilityHint("Double tap to change the level")
    }
}

/// A spreadsheet of one year: a column per month, a row per day. Days a month
/// doesn't have (30 February) are left blank. Each logged cell shows its
/// level number as well as its color. Cells are small, so the Month view is
/// there for precise taps.
private struct YearGrid: View {
    let tracker: Tracker
    let year: Int
    let colors: [Color]
    let onTap: (Tracker, DayKey) -> Void

    /// Cells are twice as wide as tall on wide screens, and narrow to fit a
    /// phone. The height stays small so the year stays compact.
    private static let cellHeight: CGFloat = 25
    private static let maxCellWidth: CGFloat = 50

    private let today = DayKey.today()
    private var monthNames: [String] { Calendar.current.shortStandaloneMonthSymbols }

    var body: some View {
        Grid(horizontalSpacing: 3, verticalSpacing: 3) {
            GridRow {
                Color.clear.frame(width: 22, height: 1)
                ForEach(1...12, id: \.self) { month in
                    Text(monthNames[month - 1])
                        .font(DayliFont.caption(12))
                        .foregroundStyle(DayliColor.mutedInk)
                        // Three letters can be tight on a phone.
                        .lineLimit(1)
                        .minimumScaleFactor(0.6)
                        .accessibilityHidden(true)
                }
            }
            ForEach(1...31, id: \.self) { dayNumber in
                GridRow {
                    Text("\(dayNumber)")
                        .font(DayliFont.caption(10))
                        .foregroundStyle(DayliColor.mutedInk)
                        .frame(width: 22, alignment: .trailing)
                        .accessibilityHidden(true)
                    ForEach(1...12, id: \.self) { month in
                        if let day = DayKey(year: year, month: month, day: dayNumber) {
                            cell(day)
                        } else {
                            Color.clear.frame(height: Self.cellHeight).frame(maxWidth: Self.maxCellWidth)
                        }
                    }
                }
            }
        }
        .frame(maxWidth: .infinity)
    }

    private func cell(_ day: DayKey) -> some View {
        let level = tracker.level(on: day)
        return Button {
            onTap(tracker, day)
        } label: {
            RoundedRectangle(cornerRadius: 4, style: .continuous)
                .fill(level == 0 ? DayliColor.background : colors[level - 1])
                .overlay(
                    RoundedRectangle(cornerRadius: 4, style: .continuous)
                        .strokeBorder(day == today ? DayliColor.teal : DayliColor.sand, lineWidth: day == today ? 2 : 0.5)
                )
                .overlay {
                    if level > 0 {
                        Text("\(level)")
                            .font(DayliFont.caption(10))
                            .foregroundStyle(level == 3 ? DayliColor.creamLight : DayliColor.ink)
                    }
                }
                .frame(height: Self.cellHeight)
                .frame(maxWidth: Self.maxCellWidth)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(day.date().formatted(.dateTime.month(.wide).day()))
        .accessibilityValue(level == 0 ? "Not logged" : "Level \(level) of 3")
        .accessibilityHint("Double tap to change the level")
    }
}
