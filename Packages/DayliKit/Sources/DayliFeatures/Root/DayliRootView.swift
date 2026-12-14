import SwiftUI
import SwiftData
import DayliCore
import DayliDesignSystem
import DayliDrawing

/// Navigation destinations. Models are Hashable, so they can be routes.
enum Route: Hashable {
    case notebook(Notebook)
    case month(Notebook, MonthKey)
    case page(Page)
    case yearPage(Notebook, YearPageKind)
}

/// The app's root: Notebooks → a notebook's year → a month's pages → a page.
public struct DayliRootView: View {
    @Environment(\.modelContext) private var context
    @Environment(\.scenePhase) private var scenePhase
    /// Nil in previews.
    @Environment(CloudSyncMonitor.self) private var sync: CloudSyncMonitor?
    @State private var path: [Route] = []
    /// Per device: each new iPhone or iPad shows the welcome once.
    @AppStorage("dayli.hasCompletedWelcome") private var hasCompletedWelcome = false

    public init() {}

    public var body: some View {
        NavigationStack(path: $path) {
            NotebooksView()
                .navigationDestination(for: Route.self) { route in
                    switch route {
                    case .notebook(let notebook):
                        NotebookView(notebook: notebook)
                    case .month(let notebook, let month):
                        MonthView(notebook: notebook, month: month)
                    case .page(let page):
                        PageRouter(page: page)
                    case .yearPage(let notebook, let kind):
                        switch kind {
                        case .birthdays:
                            BirthdaysPageView(notebook: notebook)
                        case .goals:
                            GoalsPageView(notebook: notebook)
                        case .trackers:
                            PlaceholderPage(title: kind.title, message: "This page is coming soon.")
                        }
                    }
                }
        }
        .tint(DayliColor.teal)
        .fullScreenCover(isPresented: Binding(
            get: { !hasCompletedWelcome },
            set: { hasCompletedWelcome = !$0 }
        )) {
            WelcomeFlow { hasCompletedWelcome = true }
                .tint(DayliColor.teal)
        }
        // Tidy up duplicates that arrive from another device.
        .task(id: sync?.importCount) {
            DuplicateResolver.resolve(in: context)
        }
        .onChange(of: scenePhase) { _, phase in
            guard phase == .active else { return }
            DuplicateResolver.resolve(in: context)
            Task { await sync?.refreshAccountStatus() }
        }
    }
}

#Preview {
    let container = DayliStore.preview()
    return DayliRootView()
        .modelContainer(container)
        .environment(\.drawingStore, DrawingStore.preview(container: container))
}
