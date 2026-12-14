import SwiftUI
import SwiftData
import DayliCore
import DayliDesignSystem

/// The "This year" cards at the top of a notebook.
struct YearPagesSection: View {
    let notebook: Notebook

    @Query(filter: #Predicate<Birthday> { $0.deletedAt == nil })
    private var birthdays: [Birthday]

    private let columns = [GridItem(.adaptive(minimum: 150), spacing: 16)]

    var body: some View {
        LazyVGrid(columns: columns, spacing: 16) {
            ForEach(YearPageKind.allCases, id: \.self) { kind in
                NavigationLink(value: Route.yearPage(notebook, kind)) {
                    YearCard(title: kind.title, symbol: symbol(kind), summary: summary(kind), tint: tint(kind))
                }
                .buttonStyle(.plain)
            }
        }
    }

    private func symbol(_ kind: YearPageKind) -> String {
        switch kind {
        case .goals: "target"
        case .birthdays: "gift"
        case .trackers: "square.grid.3x3"
        }
    }

    private func tint(_ kind: YearPageKind) -> Color {
        switch kind {
        case .goals: DayliColor.mintTint
        case .birthdays: DayliColor.butter
        case .trackers: DayliColor.skyTint
        }
    }
    private func summary(_ kind: YearPageKind) -> String {
        switch kind {
        case .goals:
            let goals = notebook.yearGoals
            if goals.isEmpty { return "Add the first one" }
            return "\(goals.filter(\.isDone).count) of \(goals.count) done"
        case .trackers:
            let count = notebook.activeTrackers.count
            if count == 0 { return "Add the first one" }
            return count == 1 ? "1 tracker" : "\(count) trackers"
        case .birthdays:
            let today = DayKey.today()
            guard let next = birthdays.min(by: { $0.daysUntilNext(from: today) < $1.daysUntilNext(from: today) })
            else { return "Add the first one" }
            return "\(next.name), \(BirthdayText.countdown(next.daysUntilNext(from: today)).lowercased())"
        }
    }
}

private struct YearCard: View {
    let title: String
    let symbol: String
    let summary: String
    let tint: Color

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Image(systemName: symbol)
                .font(.title2)
                .accessibilityHidden(true)
            Spacer(minLength: 4)
            Text(title)
                .font(DayliFont.body(17, weight: .bold))
            Text(summary)
                .font(DayliFont.caption())
                .lineLimit(2)
        }
        .foregroundStyle(DayliColor.ink)
        .frame(maxWidth: .infinity, minHeight: 100, alignment: .leading)
        .padding(16)
        .background(RoundedRectangle(cornerRadius: 20, style: .continuous).fill(tint))
        .accessibilityElement(children: .combine)
    }
}
