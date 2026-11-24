import Foundation

public enum SyncStatus: Equatable, Sendable {
    /// In-memory store (tests, previews).
    case localOnly
    /// Signed out of iCloud (or iCloud Drive off for Dayli). Everything keeps
    /// working on this device and syncs after sign-in.
    case notSignedIn
    case idle(lastSynced: Date?)
    case syncing
    case failed(message: String)
}

/// The seam between the local store and whatever syncs it.
///
/// Dayli is local-first: the SwiftData store is the source of truth and the UI
/// never waits on the network. Today sync is iCloud (`CloudSyncMonitor`),
/// which SwiftData runs automatically; the engine only reports status. A
/// future `BackendSyncEngine` for Android would talk to `/v1/...` instead.
public protocol SyncEngine: Sendable {
    func status() async -> SyncStatus
    func syncNow() async throws
}

public struct LocalOnlySyncEngine: SyncEngine {
    public init() {}
    public func status() async -> SyncStatus { .localOnly }
    public func syncNow() async throws {}
}
