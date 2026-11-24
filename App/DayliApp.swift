import SwiftUI
import SwiftData
import DayliCore
import DayliDesignSystem
import DayliDrawing
import DayliFeatures

@main
struct DayliApp: App {
    private let container: ModelContainer
    private let drawingStore: DrawingStore
    @State private var sync = CloudSyncMonitor()

    init() {
        FontRegistry.registerBundledFonts()
        do {
            container = try DayliStore.makeContainer()
        } catch {
            // A store that can't open is unrecoverable here; surface it loudly
            // in development rather than running with no data.
            fatalError("Could not open the Dayli store: \(error)")
        }
        drawingStore = DrawingStore(assets: .live(container: container))
    }

    var body: some Scene {
        WindowGroup {
            DayliRootView()
                // Dark mode isn't designed yet.
                .preferredColorScheme(.light)
                .environment(\.drawingStore, drawingStore)
                .environment(sync)
        }
        .modelContainer(container)
    }
}
