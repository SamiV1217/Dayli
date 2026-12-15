import SwiftUI
import SwiftData
import DayliCore
import DayliDesignSystem

/// One tracker's year: a spreadsheet with a column per month and a row per
/// day. A tap on a day moves it to the next level (none, 1, 2, 3, none), and
/// saves at once.
struct TrackerYearView: View {
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss

    let notebook: Notebook
    let tracker: Tracker

    @State private var showingEditor = false
    @State private var saveError: String?

    private var colors: [Color] { tracker.levelColorHexes.map { Color(hex: $0) } }

    var body: some View {
        ScrollView {
            VStack(spacing: 16) {
                TrackerBanner(
                    name: tracker.name,
                    seed: tracker.id.wobbleSeed,
                    fill: Color(hex: tracker.levelColorHexes[1])
                )
                Text(String(notebook.year))
                    .font(DayliFont.body(20, weight: .bold))
                YearGrid(tracker: tracker, year: notebook.year, colors: colors, onTap: tap)
                LevelKey(tracker: tracker, colors: colors)
                if let saveError {
                    Label(saveError, systemImage: "exclamationmark.triangle")
                        .font(DayliFont.caption())
                        .foregroundStyle(DayliColor.danger)
                }
            }
            .padding(24)
        }
        .dayliBackground()
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                Button { showingEditor = true } label: { Label("Edit \(tracker.name)", systemImage: "pencil") }
            }
        }
        .sheet(isPresented: $showingEditor) {
            TrackerEditorSheet(notebook: notebook, tracker: tracker)
        }
        // Deleting the tracker in the editor leaves nothing to show here.
        .onChange(of: tracker.deletedAt) { _, deletedAt in
            if deletedAt != nil { dismiss() }
        }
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

/// The key under the grid: each of the three colors with its number and the
/// person's own label. Tapping a day cycles through these in order.
private struct LevelKey: View {
    let tracker: Tracker
    let colors: [Color]
    @AppStorage(AppSettings.showColorNumbersKey) private var showNumbers = false

    var body: some View {
        HStack(alignment: .top, spacing: 20) {
            ForEach(1...3, id: \.self) { level in
                HStack(spacing: 8) {
                    RoundedRectangle(cornerRadius: 4, style: .continuous)
                        .fill(colors[level - 1])
                        .overlay(RoundedRectangle(cornerRadius: 4, style: .continuous).strokeBorder(DayliColor.sand, lineWidth: 0.5))
                        .overlay {
                            if showNumbers {
                                Text("\(level)")
                                    .font(DayliFont.caption(10))
                                    .foregroundStyle(level == 3 ? DayliColor.creamLight : DayliColor.ink)
                            }
                        }
                        .frame(width: 34, height: 25)
                    Text(tracker.keyLabel(for: level))
                        .font(DayliFont.caption(13))
                        .foregroundStyle(DayliColor.ink)
                        .lineLimit(2)
                }
                .accessibilityElement(children: .combine)
            }
        }
        .frame(maxWidth: .infinity)
    }
}

/// A spreadsheet of one year: a column per month, a row per day. Days a month
/// doesn't have (30 February) are left blank. Logged cells show their level
/// number too when "Show numbers on colors" is on in Settings.
private struct YearGrid: View {
    let tracker: Tracker
    let year: Int
    let colors: [Color]
    let onTap: (Tracker, DayKey) -> Void
    @AppStorage(AppSettings.showColorNumbersKey) private var showNumbers = false

    /// Cells are wider than tall, and narrow to fit a phone.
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
                    if level > 0 && showNumbers {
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
