import SwiftUI
import DayliCore
import DayliDesignSystem

/// A page title for the navigation bar, in ink or white, whichever reads on
/// the month's color.
struct MonthHeaderTitle: View {
    let text: String
    let hex: String
    var size: CGFloat = 30

    var body: some View {
        Text(text)
            .font(DayliFont.title(size))
            .foregroundStyle(DayliColor.readableText(on: hex))
            .lineLimit(1)
            .minimumScaleFactor(0.7)
            .accessibilityAddTraits(.isHeader)
    }
}

extension View {
    /// Paints the navigation bar in the month's color, so every page of a
    /// month carries it. Back and action buttons follow the text color.
    ///
    /// With `hidden`, the bar has no background at all (a Cover page, where
    /// the page fills the whole screen) and its buttons are ink.
    func monthHeaderBar(hex: String, hidden: Bool = false) -> some View {
        modifier(MonthHeaderBarModifier(hex: hex, hidden: hidden))
    }

    /// A title and the month's color, for pages with no toolbar of their own.
    func monthHeader(_ title: String, hex: String) -> some View {
        modifier(MonthHeaderModifier(title: title, hex: hex))
    }
}

private struct MonthHeaderBarModifier: ViewModifier {
    @Environment(\.isCurrentPage) private var isCurrentPage
    let hex: String
    let hidden: Bool

    func body(content: Content) -> some View {
        // Pages beside the current one stay out of it, so only the page
        // showing decides how the bar looks.
        if isCurrentPage {
            if hidden {
                content
                    .toolbarBackground(.hidden, for: .navigationBar)
                    .toolbarColorScheme(.light, for: .navigationBar)
            } else {
                content
                    .toolbarBackground(Color(hex: hex), for: .navigationBar)
                    .toolbarBackground(.visible, for: .navigationBar)
                    .toolbarColorScheme(DayliColor.prefersLightText(on: hex) ? .dark : .light, for: .navigationBar)
            }
        } else {
            content
        }
    }
}

private struct MonthHeaderModifier: ViewModifier {
    @Environment(\.isCurrentPage) private var isCurrentPage
    let title: String
    let hex: String

    func body(content: Content) -> some View {
        content
            .monthHeaderBar(hex: hex)
            .toolbar {
                if isCurrentPage {
                    ToolbarItem(placement: .principal) {
                        MonthHeaderTitle(text: title, hex: hex)
                    }
                }
            }
    }
}
