import SwiftUI
import DayliCore
import DayliDesignSystem

/// A notebook's year pages, above its months.
struct NotebookView: View {
    let notebook: Notebook

    private let columns = [GridItem(.adaptive(minimum: 140), spacing: 16)]

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                PageTitle(notebook.title, size: 40)
                YearPagesSection(notebook: notebook)

                Text("Months")
                    .font(DayliFont.body(20, weight: .bold))
                    .foregroundStyle(DayliColor.ink)
                    .accessibilityAddTraits(.isHeader)
                    // Sets the months apart from the year cards.
                    .padding(.top, 24)
                LazyVGrid(columns: columns, spacing: 16) {
                    ForEach(MonthKey.months(of: notebook.year), id: \.self) { month in
                        monthLink(month)
                    }
                }
            }
            .padding(24)
        }
        .dayliBackground()
        .navigationBarTitleDisplayMode(.inline)
        .backLabel("Notebooks")
    }

    private var current: MonthKey { MonthKey(.now) }

    private func monthLink(_ month: MonthKey) -> some View {
        NavigationLink(value: Route.month(notebook, month)) {
            MonthTile(month: month, colorHex: notebook.colorHex(for: month), isCurrent: month == current)
        }
        .buttonStyle(.plain)
    }
}

private struct MonthTile: View {
    let month: MonthKey
    let colorHex: String
    let isCurrent: Bool

    var body: some View {
        Text(month.name())
            .font(DayliFont.title(28, weight: .semibold))
            .foregroundStyle(DayliColor.readableText(on: colorHex))
            .frame(maxWidth: .infinity, minHeight: 96)
            .background(
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .fill(Color(hex: colorHex))
            )
            .overlay(
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    // The fill is the month's color, so only the outline marks today's month.
                    .strokeBorder(isCurrent ? DayliColor.ink : DayliColor.sand, lineWidth: isCurrent ? 3 : 1)
            )
            .accessibilityAddTraits(isCurrent ? .isSelected : [])
    }
}
