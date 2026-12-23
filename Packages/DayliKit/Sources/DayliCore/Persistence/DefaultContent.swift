import Foundation
import SwiftData

/// New-notebook content and page templates.
public enum DefaultContent {
    /// The five default moods from the brand sheet.
    public static let moods: [(name: String, hex: String)] = [
        ("Happy", "#F5B83C"),
        ("Upset", "#7A2B52"),
        ("Meh", "#B9A98C"),
        ("Tired", "#6C7FA3"),
        ("Content", "#5FB8A8"),
    ]

    /// Creates a notebook with its own default mood palette.
    @MainActor
    @discardableResult
    public static func makeNotebook(title: String, year: Int, accentHex: String = "#F58A3C", in context: ModelContext) -> Notebook {
        let notebook = Notebook(title: title, year: year, accentHex: accentHex)
        context.insert(notebook)
        seedMoodsIfNeeded(for: notebook, in: context)
        return notebook
    }

    /// Gives `notebook` the default moods if its palette is empty.
    @MainActor
    public static func seedMoodsIfNeeded(for notebook: Notebook, in context: ModelContext) {
        guard notebook.activeMoods.isEmpty else { return }
        for (index, mood) in moods.enumerated() {
            context.insert(Mood(name: mood.name, colorHex: mood.hex, order: index, notebook: notebook))
        }
        notebook.touch()
    }

    /// Creates the standard pages for a month if it has none yet.
    @MainActor
    @discardableResult
    public static func addDefaultPages(for month: MonthKey, to notebook: Notebook, in context: ModelContext, today: DayKey = .today()) -> [Page] {
        let current = notebook.pages(for: month)
        guard current.isEmpty else { return current }
        // A month whose pages were all switched off stays empty: only a
        // month that never had pages gets the defaults.
        let hadPages = (notebook.pages ?? []).contains { $0.monthRaw == month.rawValue }
        guard !hadPages else { return current }
        let pages = PageKind.defaultMonthPages.enumerated().map { index, kind in
            let page = Page(kind: kind, month: month, order: index, notebook: notebook)
            if kind == .week {
                // Opens on this week, or the month's first week.
                try? page.setPayload(WeekPageSettings(weekStart: month.initialWeekStart(today: today)))
            }
            return page
        }
        for page in pages { context.insert(page) }
        notebook.touch()
        return pages
    }
}
