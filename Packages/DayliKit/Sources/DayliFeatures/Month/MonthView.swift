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
                    Text(page.kind?.title ?? "Unsupported page")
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
                    ForEach(addablePages, id: \.self) { kind in
                        Button(kind.title) { add(kind) }
                    }
                } label: {
                    Label("Add page", systemImage: "plus")
                }
                .disabled(addablePages.isEmpty)
            }
        }
        .onAppear {
            DefaultContent.addDefaultPages(for: month, to: notebook, in: context)
            try? context.save()
        }
    }

    private func add(_ kind: PageKind) {
        let nextOrder = (pages.map(\.order).max() ?? -1) + 1
        context.insert(Page(kind: kind, month: month, order: nextOrder, notebook: notebook))
        notebook.touch()
        try? context.save()
    }

    private func delete(at offsets: IndexSet) {
        // Soft delete, so the deletion can sync later.
        let current = pages
        for index in offsets { current[index].markDeleted() }
        try? context.save()
    }
}
