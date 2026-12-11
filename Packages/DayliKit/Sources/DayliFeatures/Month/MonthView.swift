import SwiftUI
import SwiftData
import DayliCore
import DayliDesignSystem

/// The pages in one month of a notebook, with "Add page".
struct MonthView: View {
    @Environment(\.modelContext) private var context
    let notebook: Notebook
    let month: MonthKey

    private var pages: [Page] { notebook.pages(for: month) }

    private var addablePages: [PageKind] {
        let present = Set(pages.compactMap(\.kind))
        return PageKind.optionalPages.filter { !present.contains($0) }
    }

    var body: some View {
        List {
            ForEach(pages) { page in
                NavigationLink(value: Route.page(page)) {
                    Text(title(for: page))
                        .font(DayliFont.body(17, weight: .semibold))
                        .foregroundStyle(DayliColor.ink)
                }
                .listRowBackground(DayliColor.paper)
            }
            .onDelete(perform: delete)
        }
        .scrollContentBackground(.hidden)
        .dayliBackground()
        .safeAreaInset(edge: .top) {
            PageTitle("\(month.name()) \(String(month.year))", size: 34)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, 24)
                .padding(.top, 8)
        }
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                Menu {
                    if !addableWeeks.isEmpty {
                        Menu("Week") {
                            ForEach(addableWeeks, id: \.self) { start in
                                Button(weekTitle(start)) { addWeek(start) }
                            }
                        }
                    }
                    ForEach(addablePages, id: \.self) { kind in
                        Button(kind.title) { add(kind) }
                    }
                } label: {
                    Label("Add page", systemImage: "plus")
                }
                .disabled(addablePages.isEmpty && addableWeeks.isEmpty)
            }
        }
        .onAppear {
            DefaultContent.addDefaultPages(for: month, to: notebook, in: context)
            try? context.save()
        }
    }

    /// A month can hold one Week page per week; these weeks have none yet.
    private var addableWeeks: [DayKey] {
        let present = Set(pages.compactMap(\.weekStart))
        return month.weekStarts().filter { !present.contains($0) }
    }

    private func title(for page: Page) -> String {
        if let start = page.weekStart { return weekTitle(start) }
        return page.kind?.title ?? "Unsupported page"
    }

    private func weekTitle(_ start: DayKey) -> String {
        "Week of " + start.date().formatted(.dateTime.month(.wide).day())
    }

    @discardableResult
    private func add(_ kind: PageKind) -> Page {
        let nextOrder = (pages.map(\.order).max() ?? -1) + 1
        let page = Page(kind: kind, month: month, order: nextOrder, notebook: notebook)
        context.insert(page)
        notebook.touch()
        try? context.save()
        return page
    }

    private func addWeek(_ start: DayKey) {
        let page = add(.week)
        try? page.setPayload(WeekPageSettings(weekStart: start))
        try? context.save()
    }

    private func delete(at offsets: IndexSet) {
        // Soft delete, so the deletion can sync later.
        let current = pages
        for index in offsets { current[index].markDeleted() }
        try? context.save()
    }
}
