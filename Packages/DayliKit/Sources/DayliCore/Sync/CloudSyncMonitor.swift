import Foundation
import CloudKit
import CoreData
import Observation

/// Watches iCloud sync so the app can show its state ("Synced 2 min ago",
/// "Sign in to iCloud to sync").
///
/// SwiftData runs the actual sync (through `NSPersistentCloudKitContainer`
/// under the hood) whenever the app saves or a silent push arrives, so there
/// is nothing to trigger by hand.
@MainActor
@Observable
public final class CloudSyncMonitor: SyncEngine {
    public private(set) var current: SyncStatus = .idle(lastSynced: nil)
    /// Bumped after each finished import, so views can re-run cleanup
    /// (`DuplicateResolver`) with `.task(id:)`.
    public private(set) var importCount = 0
    /// False until the first iCloud account check finishes, so screens can
    /// wait instead of flashing the wrong state.
    public private(set) var hasCheckedAccount = false
    /// Whether this device is signed in to iCloud with Dayli allowed to sync.
    public var isICloudAvailable: Bool { current != .notSignedIn }

    @ObservationIgnored private let containerID: String
    @ObservationIgnored private var observers: [NSObjectProtocol] = []

    public init(containerID: String = DayliStore.cloudKitContainerID) {
        self.containerID = containerID
        let center = NotificationCenter.default
        observers.append(center.addObserver(
            forName: NSPersistentCloudKitContainer.eventChangedNotification, object: nil, queue: .main
        ) { [weak self] note in
            guard let event = note.userInfo?[NSPersistentCloudKitContainer.eventNotificationUserInfoKey]
                    as? NSPersistentCloudKitContainer.Event else { return }
            MainActor.assumeIsolated { self?.handle(event) }
        })
        observers.append(center.addObserver(
            forName: .CKAccountChanged, object: nil, queue: .main
        ) { [weak self] _ in
            Task { @MainActor in
                guard let self else { return }
                await self.refreshAccountStatus()
            }
        })
        Task { await refreshAccountStatus() }
    }

    public func status() async -> SyncStatus { current }

    /// Sync is automatic; this only refreshes the account state.
    public func syncNow() async throws {
        await refreshAccountStatus()
    }

    public func refreshAccountStatus() async {
        let status = try? await CKContainer(identifier: containerID).accountStatus()
        defer { hasCheckedAccount = true }
        if status == .available {
            if current == .notSignedIn { current = .idle(lastSynced: nil) }
        } else {
            current = .notSignedIn
        }
    }

    private func handle(_ event: NSPersistentCloudKitContainer.Event) {
        guard current != .notSignedIn else { return }
        guard let endDate = event.endDate else {
            current = .syncing
            return
        }
        if let error = event.error {
            current = .failed(message: Self.message(for: error))
        } else {
            current = .idle(lastSynced: endDate)
            if event.type == .import { importCount += 1 }
        }
    }

    private static func message(for error: Error) -> String {
        if let ck = error as? CKError {
            switch ck.code {
            case .quotaExceeded: return "Your iCloud storage is full, so new pages aren't syncing."
            case .networkUnavailable, .networkFailure: return "Offline. Changes will sync when you're back online."
            case .notAuthenticated: return "Sign in to iCloud to sync your journal."
            default: break
            }
        }
        return "Sync paused. Your journal is safe on this device."
    }
}
