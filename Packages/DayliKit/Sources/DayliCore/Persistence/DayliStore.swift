import Foundation
import SwiftData

/// Builds the app's SwiftData container.
public enum DayliStore {
    /// The iCloud container. Must match `App/Dayli.entitlements` and the
    /// container created in the Apple Developer portal.
    public static let cloudKitContainerID = "iCloud.com.samiv.dayli"

    /// - Parameter inMemory: Use for previews and tests. In-memory stores never sync.
    ///
    /// The on-device store is the source of truth; SwiftData mirrors it to the
    /// person's private iCloud database in the background. If they aren't
    /// signed in to iCloud, everything still works locally and syncs once
    /// they sign in.
    public static func makeContainer(inMemory: Bool = false) throws -> ModelContainer {
        let schema = Schema(versionedSchema: DayliSchemaV1.self)
        let database: ModelConfiguration.CloudKitDatabase = inMemory ? .none : .private(cloudKitContainerID)
        let configuration = ModelConfiguration(
            "Dayli",
            schema: schema,
            isStoredInMemoryOnly: inMemory,
            cloudKitDatabase: database
        )
        return try ModelContainer(
            for: schema,
            migrationPlan: DayliMigrationPlan.self,
            configurations: [configuration]
        )
    }

    /// An in-memory container with sample content, for SwiftUI previews.
    @MainActor
    public static func preview() -> ModelContainer {
        do {
            let container = try makeContainer(inMemory: true)
            let context = container.mainContext
            let notebook = DefaultContent.makeNotebook(title: "2026", year: 2026, in: context)
            DefaultContent.addDefaultPages(for: MonthKey(year: 2026, month: 11)!, to: notebook, in: context)
            try context.save()
            return container
        } catch {
            fatalError("Could not build preview container: \(error)")
        }
    }
}
