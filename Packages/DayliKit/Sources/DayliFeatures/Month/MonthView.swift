import SwiftUI
import SwiftData
import DayliCore
import DayliDesignSystem

/// One month of a notebook as a stack of pages you flip through: swipe
/// sideways, or tap a page in the strip along the bottom.
struct MonthView: View {
    @Environment(\.modelContext) private var context
    @State private var showsSettings = false
    @State private var selected: UUID?
    /// A page waiting for the person to say where it goes.
    @State private var pending: PendingPage?
    /// The current page is mid-edit, so the back button hides.
    @State private var isEditingPage = false
    let notebook: Notebook
    let month: MonthKey

    private var pages: [Page] { notebook.pages(for: month) }
    private var hex: String { notebook.colorHex(for: month) }

    /// The page showing: the one picked, else the first.
    private var selection: Binding<UUID?> {
        Binding(
            get: { pages.contains { $0.id == selected } ? selected : pages.first?.id },
            set: { selected = $0 }
        )
    }

    private var addablePages: [PageKind] {
        let present = Set(pages.compactMap(\.kind))
        return PageKind.optionalPages.filter { !present.contains($0) }
    }

    /// What "Add page" is about to add, until a spot is chosen.
    private struct PendingPage {
        let kind: PageKind
        var weekStart: DayKey?
    }

    var body: some View {
        let current = selection.wrappedValue
        Group {
            if pages.isEmpty {
                emptyMonth
            } else {
                TabView(selection: selection) {
                    ForEach(pages) { page in
                        PageRouter(page: page)
                            .environment(\.isCurrentPage, page.id == current)
                            .tag(Optional(page.id))
                    }
                }
                .tabViewStyle(.page(indexDisplayMode: .never))
            }
        }
        .background(backdrop(current).ignoresSafeArea())
        .safeAreaInset(edge: .bottom, spacing: 0) {
            if !pages.isEmpty { pageStrip(current: current) }
        }
        .monthHeaderBar(hex: hex, hidden: showsCover(current))
        .navigationBarTitleDisplayMode(.inline)
        .backLabel(notebook.title, blocked: isEditingPage)
        .onPreferenceChange(BlocksBackKey.self) { isEditingPage = $0 }
        .toolbar { toolbar(current: current) }
        .confirmationDialog("Where should it go?", isPresented: placing, titleVisibility: .visible, presenting: pending) { page in
            Button("At the start") { place(page, at: 0) }
            ForEach(Array(pages.enumerated()), id: \.element.id) { index, existing in
                Button("After \(title(for: existing))") { place(page, at: index + 1) }
            }
        }
        .sheet(isPresented: $showsSettings) {
            MonthSettingsSheet(notebook: notebook, month: month)
        }
        .onAppear {
            DefaultContent.addDefaultPages(for: month, to: notebook, in: context)
            try? context.save()
        }
    }

    /// The Cover fills the whole screen, so the bar loses its color there.
    private func showsCover(_ current: UUID?) -> Bool {
        pages.first { $0.id == current }?.kind == .cover
    }

    /// What's behind the page. On the Cover it's the cover's paper, so the
    /// paper also runs up under the bar to the top of the screen.
    private func backdrop(_ current: UUID?) -> Color {
        guard showsCover(current), let cover = pages.first(where: { $0.id == current }) else {
            return DayliColor.background
        }
        return Color(hex: cover.coverSettings.paperHex ?? notebook.paperHex)
    }

    // MARK: Toolbar

    /// Month settings and "Add page" live on the Cover only, so the other
    /// pages keep their bar to themselves. If the month has no Cover (or no
    /// pages), they show everywhere so the month can still be changed.
    private func showsControls(_ current: UUID?) -> Bool {
        pages.isEmpty || showsCover(current) || !pages.contains { $0.kind == .cover }
    }

    /// The page's own title and buttons sit beside these, so with no pages
    /// the month's name takes the title.
    @ToolbarContentBuilder
    private func toolbar(current: UUID?) -> some ToolbarContent {
        if pages.isEmpty {
            ToolbarItem(placement: .principal) {
                MonthHeaderTitle(text: "\(month.name()) \(String(month.year))", hex: hex)
            }
        }
        if showsControls(current) {
            ToolbarItem(placement: .primaryAction) {
                Button { showsSettings = true } label: { Label("Month settings", systemImage: "gearshape") }
            }
            ToolbarItem(placement: .primaryAction) {
                Menu {
                    if !addableWeeks.isEmpty {
                        Menu("Week") {
                            ForEach(addableWeeks, id: \.self) { start in
                                Button(weekTitle(start)) { pending = PendingPage(kind: .week, weekStart: start) }
                            }
                        }
                    }
                    ForEach(addablePages, id: \.self) { kind in
                        Button(kind.title) { pending = PendingPage(kind: kind) }
                    }
                } label: {
                    Label("Add page", systemImage: "plus")
                }
                .disabled(addablePages.isEmpty && addableWeeks.isEmpty)
            }
        }
    }

    // MARK: Page strip

    /// The month's name, then a chip per page. Tap to jump; press and hold
    /// to remove a page.
    private func pageStrip(current: UUID?) -> some View {
        ScrollViewReader { proxy in
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 10) {
                    Text("\(month.name()) \(String(month.year))")
                        .font(DayliFont.title(24))
                        .foregroundStyle(DayliColor.ink)
                        .padding(.trailing, 6)
                    ForEach(pages) { page in
                        chip(for: page, isCurrent: page.id == current)
                            .id(page.id)
                    }
                }
                .padding(.horizontal, 20)
                .padding(.vertical, 10)
            }
            .onChange(of: current) { _, id in
                guard let id else { return }
                withAnimation { proxy.scrollTo(id, anchor: .center) }
            }
        }
        .background(DayliColor.background.shadow(color: DayliColor.sand, radius: 0, x: 0, y: -1))
        // And down to the screen's edge, past the home indicator.
        .background(DayliColor.background.ignoresSafeArea(edges: .bottom))
    }

    private func chip(for page: Page, isCurrent: Bool) -> some View {
        Button {
            withAnimation { selected = page.id }
        } label: {
            Text(title(for: page))
                .font(DayliFont.body(15, weight: .semibold))
                .foregroundStyle(DayliColor.ink)
                .padding(.horizontal, 16)
                .frame(minHeight: 40)
                .background(Capsule().fill(isCurrent ? Color(hex: hex) : DayliColor.paper))
                .overlay(Capsule().strokeBorder(isCurrent ? DayliColor.ink : DayliColor.sand, lineWidth: isCurrent ? 2 : 1))
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isCurrent ? .isSelected : [])
        .contextMenu {
            Button(role: .destructive) { remove(page) } label: {
                Label("Remove page", systemImage: "trash")
            }
        }
    }

    private var emptyMonth: some View {
        VStack(spacing: 12) {
            Text("No pages in \(month.name()) yet.")
                .font(DayliFont.body(18, weight: .semibold))
                .foregroundStyle(DayliColor.ink)
            Text("Add one with the plus button, or choose pages in month settings.")
                .font(DayliFont.body())
                .foregroundStyle(DayliColor.mutedInk)
        }
        .multilineTextAlignment(.center)
        .padding(32)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    // MARK: Pages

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

    private var placing: Binding<Bool> {
        Binding(get: { pending != nil }, set: { if !$0 { pending = nil } })
    }

    /// Adds the page at the chosen spot and flips to it.
    private func place(_ pending: PendingPage, at index: Int) {
        let page = notebook.addPage(pending.kind, to: month, at: index, in: context)
        if let start = pending.weekStart {
            try? page.setPayload(WeekPageSettings(weekStart: start))
        }
        try? context.save()
        withAnimation { selected = page.id }
    }

    private func remove(_ page: Page) {
        // Soft delete, so the deletion can sync later.
        page.markDeleted()
        notebook.touch()
        try? context.save()
    }
}
