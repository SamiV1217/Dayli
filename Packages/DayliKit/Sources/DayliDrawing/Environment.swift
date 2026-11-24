import SwiftUI
import SwiftData
import DayliCore

private struct DrawingStoreKey: EnvironmentKey {
    static let defaultValue: DrawingStore? = nil
}

public extension EnvironmentValues {
    /// Where drawings and thumbnails are saved. The app injects the live
    /// store; previews inject `DrawingStore.preview(container:)`. Nil means
    /// nothing was injected, and drawing views show nothing rather than
    /// writing somewhere unexpected.
    var drawingStore: DrawingStore? {
        get { self[DrawingStoreKey.self] }
        set { self[DrawingStoreKey.self] = newValue }
    }
}

public extension DrawingStore {
    /// In-memory assets with throwaway keys, sharing `container`.
    static func preview(container: ModelContainer) -> DrawingStore {
        DrawingStore(assets: try! AssetStore.inMemory(container: container))
    }
}
