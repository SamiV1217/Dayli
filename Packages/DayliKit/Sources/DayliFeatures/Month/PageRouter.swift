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
        case .some(let kind):
            PlaceholderPage(title: kind.title, message: "This page is coming soon.")
        case .none:
            PlaceholderPage(title: "Unsupported page", message: "Update Dayli to open this page.")
        }
    }
}

struct PlaceholderPage: View {
    let title: String
    let message: String

    var body: some View {
        VStack(spacing: 12) {
            PageTitle(title)
            Text(message)
                .font(DayliFont.body())
                .foregroundStyle(DayliColor.mutedInk)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .dayliBackground()
    }
}
