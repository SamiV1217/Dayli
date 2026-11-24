import SwiftUI
import DayliCore
import DayliDesignSystem

/// A notebook's twelve months.
struct NotebookView: View {
    let notebook: Notebook

    private let columns = [GridItem(.adaptive(minimum: 140), spacing: 16)]

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                PageTitle(notebook.title, size: 40)
                LazyVGrid(columns: columns, spacing: 16) {
                    ForEach(MonthKey.months(of: notebook.year), id: \.self) { month in
                        NavigationLink(value: Route.month(notebook, month)) {
                            MonthTile(month: month, isCurrent: month == MonthKey(.now))
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
            .padding(24)
        }
        .dayliBackground()
        .navigationBarTitleDisplayMode(.inline)
    }
}

private struct MonthTile: View {
    let month: MonthKey
    let isCurrent: Bool

    var body: some View {
        Text(month.name())
            .font(DayliFont.title(28, weight: .semibold))
            .foregroundStyle(DayliColor.ink)
            .frame(maxWidth: .infinity, minHeight: 96)
            .background(
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .fill(isCurrent ? DayliColor.mintTint : DayliColor.paper)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .strokeBorder(isCurrent ? DayliColor.teal : DayliColor.sand, lineWidth: isCurrent ? 2 : 1)
            )
            .accessibilityAddTraits(isCurrent ? .isSelected : [])
    }
}
