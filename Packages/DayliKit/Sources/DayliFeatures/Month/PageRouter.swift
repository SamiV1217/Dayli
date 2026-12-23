import SwiftUI
import DayliCore
import DayliDesignSystem

/// Picks the screen for a page. Add a case here as each page kind is built.
struct PageRouter: View {
    let page: Page

    var body: some View {
        switch page.kind {
        case .mood:
            if let notebook = page.notebook, let month = page.month {
                MoodPageView(notebook: notebook, month: month)
            } else {
                PlaceholderPage(title: "Mood", message: "This page isn't attached to a notebook.")
            }
        case .finances:
            if let notebook = page.notebook, let month = page.month {
                FinancesPageView(notebook: notebook, month: month)
            } else {
                PlaceholderPage(title: "Finances", message: "This page isn't attached to a notebook.")
            }
        case .thoughts:
            if let notebook = page.notebook, let month = page.month {
                ThoughtsPageView(page: page, notebook: notebook, month: month)
            } else {
                PlaceholderPage(title: "Thoughts", message: "This page isn't attached to a notebook.")
            }
        case .gratitude:
            if let notebook = page.notebook, let month = page.month {
                GratitudePageView(page: page, notebook: notebook, month: month)
            } else {
                PlaceholderPage(title: "Gratitude", message: "This page isn't attached to a notebook.")
            }
        case .goals:
            if let notebook = page.notebook, let month = page.month {
                GoalsPageView(page: page, notebook: notebook, month: month)
            } else {
                PlaceholderPage(title: "Goals", message: "This page isn't attached to a notebook.")
            }
        case .week:
            if let notebook = page.notebook, let month = page.month {
                WeekPageView(page: page, notebook: notebook, month: month)
            } else {
                PlaceholderPage(title: "Week", message: "This page isn't attached to a notebook.")
            }
        case .vacation:
            if let notebook = page.notebook, let month = page.month {
                VacationPageView(page: page, notebook: notebook, month: month)
            } else {
                PlaceholderPage(title: "Vacation", message: "This page isn't attached to a notebook.")
            }
        case .trackers:
            if let notebook = page.notebook, let month = page.month {
                TrackersMonthPageView(page: page, notebook: notebook, month: month)
            } else {
                PlaceholderPage(title: "Trackers", message: "This page isn't attached to a notebook.")
            }
        case .cycle:
            if let notebook = page.notebook, let month = page.month {
                CyclePageView(page: page, notebook: notebook, month: month)
            } else {
                PlaceholderPage(title: "Cycle", message: "This page isn't attached to a notebook.")
            }
        case .cover:
            if let notebook = page.notebook, let month = page.month {
                CoverPageView(page: page, notebook: notebook, month: month)
            } else {
                PlaceholderPage(title: "Cover", message: "This page isn't attached to a notebook.")
            }
        case .some(let kind):
            PlaceholderPage(
                title: kind.title,
                message: "This page is coming soon.",
                monthHex: page.notebook.flatMap { notebook in page.month.map { notebook.colorHex(for: $0) } }
            )
        case .none:
            PlaceholderPage(title: "Unsupported page", message: "Update Dayli to open this page.")
        }
    }
}

struct PlaceholderPage: View {
    let title: String
    let message: String
    /// The month's color, for pages inside a month.
    var monthHex: String?

    var body: some View {
        VStack(spacing: 12) {
            if monthHex == nil { PageTitle(title) }
            Text(message)
                .font(DayliFont.body())
                .foregroundStyle(DayliColor.mutedInk)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .dayliBackground()
        .modifier(OptionalMonthHeader(title: title, hex: monthHex))
    }
}

private struct OptionalMonthHeader: ViewModifier {
    let title: String
    let hex: String?

    func body(content: Content) -> some View {
        if let hex {
            content.navigationBarTitleDisplayMode(.inline).monthHeader(title, hex: hex)
        } else {
            content
        }
    }
}
