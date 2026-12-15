import SwiftUI
import SwiftData
import DayliCore
import DayliDesignSystem

/// A month's Cycle page: a calendar where a tap on a day opens its flow and
/// note, a summary with the next-period estimate, and the periods so far.
///
/// Marks belong to the notebook (the year), so they carry from month to month
/// and the averages use every period logged. Averages and predictions are
/// derived each time the page draws; nothing about them is stored.
struct CyclePageView: View {
    let page: Page
    let notebook: Notebook
    let month: MonthKey

    @State private var editingDay: DayKey?

    var body: some View {
        let summary = notebook.cycleSummary
        ScrollView {
            VStack(spacing: 24) {
                CycleSummaryCard(summary: summary)
                CycleCalendar(
                    notebook: notebook,
                    month: month,
                    predicted: Set(summary.predictedDays),
                    onTap: { editingDay = $0 }
                )
                CycleKey()
                CyclePeriodList(periods: summary.periods)
            }
            .padding(24)
            .frame(maxWidth: .infinity)
        }
        .dayliBackground()
        .navigationBarTitleDisplayMode(.inline)
        .monthHeader("Cycle", hex: notebook.colorHex(for: month))
        .sheet(item: $editingDay) { day in
            CycleDaySheet(notebook: notebook, day: day)
        }
    }
}

/// Average cycle, average period and when the next one is expected.
private struct CycleSummaryCard: View {
    let summary: CycleSummary

    var body: some View {
        VStack(spacing: 14) {
            if summary.periods.isEmpty {
                Text("Tap a day to log your first period. Averages and an estimate for the next one appear as you log.")
                    .font(DayliFont.body())
                    .foregroundStyle(DayliColor.mutedInk)
                    .multilineTextAlignment(.center)
            } else {
                HStack(alignment: .top, spacing: 12) {
                    stat("Next period", value: nextText, detail: nextDetail)
                    stat("Cycle", value: summary.averageCycleLength.map(daysText) ?? "Needs 2 periods", detail: "average")
                    stat("Period", value: summary.averagePeriodLength.map(daysText) ?? "-", detail: "average")
                }
            }
        }
        .padding(16)
        .frame(maxWidth: 560)
        .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(DayliColor.paper))
        .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).strokeBorder(DayliColor.sand, lineWidth: 1))
    }

    private func daysText(_ n: Int) -> String { "\(n) \(n == 1 ? "day" : "days")" }

    private var nextText: String {
        summary.nextStart.map { $0.date().formatted(.dateTime.month(.abbreviated).day()) } ?? "Needs 2 periods"
    }

    private var nextDetail: String {
        guard let next = summary.nextStart else { return "estimate" }
        let days = DayKey.today().days(until: next)
        switch days {
        case 0: return "today (estimate)"
        case 1: return "tomorrow (estimate)"
        case 2...: return "in \(days) days (estimate)"
        case -1: return "1 day late (estimate)"
        default: return "\(-days) days late (estimate)"
        }
    }

    private func stat(_ title: String, value: String, detail: String) -> some View {
        VStack(spacing: 4) {
            Text(title).font(DayliFont.caption(13, weight: .bold)).foregroundStyle(DayliColor.mutedInk)
            Text(value).font(DayliFont.body(19, weight: .bold)).foregroundStyle(DayliColor.ink)
            Text(detail).font(DayliFont.caption(12)).foregroundStyle(DayliColor.mutedInk)
        }
        .multilineTextAlignment(.center)
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .combine)
    }
}

/// One month, lined up with the real weekdays. Logged days are filled by
/// flow; days the page expects the next period to cover get a dashed outline.
private struct CycleCalendar: View {
    let notebook: Notebook
    let month: MonthKey
    let predicted: Set<DayKey>
    let onTap: (DayKey) -> Void

    @AppStorage(AppSettings.showColorNumbersKey) private var showNumbers = false
    private let today = DayKey.today()
    private let columns = Array(repeating: GridItem(.flexible(), spacing: 6), count: 7)

    private var weekdayHeaders: [String] {
        let calendar = Calendar.current
        let symbols = calendar.veryShortStandaloneWeekdaySymbols
        let start = calendar.firstWeekday - 1
        return (0..<7).map { symbols[(start + $0) % 7] }
    }

    private var leadingBlanks: Int {
        let calendar = Calendar.current
        let weekday = calendar.component(.weekday, from: month.firstDay.date(calendar: calendar))
        return (weekday - calendar.firstWeekday + 7) % 7
    }

    var body: some View {
        let logged = notebook.activeCycleDays.reduce(into: [DayKey: CycleDay]()) { result, entry in
            if let day = entry.day { result[day] = entry }
        }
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
                ForEach(month.days, id: \.self) { day in cell(day, entry: logged[day]) }
            }
        }
        .frame(maxWidth: 560)
    }

    private func cell(_ day: DayKey, entry: CycleDay?) -> some View {
        let flow = entry?.flow
        let isPredicted = flow == nil && predicted.contains(day)
        let shape = RoundedRectangle(cornerRadius: 8, style: .continuous)
        return Button { onTap(day) } label: {
            shape
                .fill(flow.map(CycleColors.color(for:)) ?? DayliColor.paper)
                .overlay {
                    if isPredicted {
                        shape.strokeBorder(CycleColors.predicted, style: StrokeStyle(lineWidth: 2, dash: [4, 3]))
                    } else {
                        shape.strokeBorder(day == today ? DayliColor.teal : DayliColor.border, lineWidth: day == today ? 2.5 : 1)
                    }
                }
                .overlay {
                    VStack(spacing: 0) {
                        Text("\(day.day)").font(DayliFont.caption(15, weight: .bold))
                        if showNumbers, let flow {
                            Text("\(flow.strength)").font(DayliFont.caption(11))
                        }
                    }
                    .foregroundStyle(flow.map(CycleColors.text(on:)) ?? DayliColor.ink)
                }
                .aspectRatio(1, contentMode: .fit)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(day.date().formatted(.dateTime.weekday(.wide).month(.wide).day()))
        .accessibilityValue(valueText(flow: flow, predicted: isPredicted, note: entry?.note ?? ""))
        .accessibilityHint("Double tap to log flow and a note")
    }

    private func valueText(flow: CycleFlow?, predicted: Bool, note: String) -> String {
        var parts = [flow.map { "\($0.title) flow" } ?? (predicted ? "Expected period" : "Not logged")]
        if !note.isEmpty { parts.append("Has a note") }
        return parts.joined(separator: ", ")
    }
}

/// Names every flow color, plus the dashed "expected" outline.
private struct CycleKey: View {
    @AppStorage(AppSettings.showColorNumbersKey) private var showNumbers = false

    var body: some View {
        HStack(alignment: .top, spacing: 14) {
            ForEach(CycleFlow.allCases, id: \.self) { flow in
                HStack(spacing: 6) {
                    RoundedRectangle(cornerRadius: 4, style: .continuous)
                        .fill(CycleColors.color(for: flow))
                        .overlay(RoundedRectangle(cornerRadius: 4, style: .continuous).strokeBorder(DayliColor.sand, lineWidth: 0.5))
                        .overlay {
                            if showNumbers {
                                Text("\(flow.strength)")
                                    .font(DayliFont.caption(10))
                                    .foregroundStyle(CycleColors.text(on: flow))
                            }
                        }
                        .frame(width: 30, height: 22)
                    Text(flow.title).font(DayliFont.caption(13)).foregroundStyle(DayliColor.ink)
                }
                .accessibilityElement(children: .combine)
            }
            HStack(spacing: 6) {
                RoundedRectangle(cornerRadius: 4, style: .continuous)
                    .strokeBorder(CycleColors.predicted, style: StrokeStyle(lineWidth: 1.5, dash: [3, 2]))
                    .frame(width: 30, height: 22)
                Text("Expected").font(DayliFont.caption(13)).foregroundStyle(DayliColor.ink)
            }
            .accessibilityElement(children: .combine)
        }
        .frame(maxWidth: .infinity)
    }
}

/// Every period logged so far, newest first.
private struct CyclePeriodList: View {
    let periods: [CyclePeriod]

    var body: some View {
        if !periods.isEmpty {
            VStack(alignment: .leading, spacing: 10) {
                Text("Periods")
                    .font(DayliFont.body(18, weight: .bold))
                    .foregroundStyle(DayliColor.ink)
                ForEach(periods.reversed()) { period in
                    HStack(spacing: 12) {
                        RoundedRectangle(cornerRadius: 4, style: .continuous)
                            .fill(CycleColors.color(for: period.peak))
                            .frame(width: 14, height: 34)
                            .accessibilityHidden(true)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(range(period)).font(DayliFont.body(17, weight: .bold))
                            Text("\(period.length) \(period.length == 1 ? "day" : "days"), \(period.peak.title.lowercased()) at its heaviest")
                                .font(DayliFont.caption(13))
                                .foregroundStyle(DayliColor.mutedInk)
                        }
                        .foregroundStyle(DayliColor.ink)
                        Spacer()
                    }
                    .accessibilityElement(children: .combine)
                }
            }
            .padding(16)
            .frame(maxWidth: 560, alignment: .leading)
            .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(DayliColor.paper))
            .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).strokeBorder(DayliColor.sand, lineWidth: 1))
        }
    }

    private func range(_ period: CyclePeriod) -> String {
        let style = Date.FormatStyle().month(.abbreviated).day()
        let start = period.start.date().formatted(style)
        guard period.end != period.start else { return start }
        return "\(start) to \(period.end.date().formatted(style))"
    }
}
