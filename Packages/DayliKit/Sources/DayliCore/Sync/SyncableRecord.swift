import Foundation

/// Every persisted record carries these fields so it can sync later, whichever
/// sync route Dayli takes (CloudKit or the custom backend):
///
/// - `id`: client-generated UUID, stable across devices and the server.
/// - `updatedAt`: bumped on every change; last-writer-wins per record.
/// - `deletedAt`: soft-delete tombstone. Rows are hidden, not removed, until
///   the deletion has synced.
///
/// Call `touch()` after editing and `markDeleted()` instead of
/// `modelContext.delete(_:)`.
public protocol SyncableRecord: AnyObject {
    var id: UUID { get }
    var createdAt: Date { get }
    var updatedAt: Date { get set }
    var deletedAt: Date? { get set }
}

public extension SyncableRecord {
    /// True once the record has been soft-deleted. (Named to avoid clashing
    /// with SwiftData's own `isDeleted`.)
    var isTombstoned: Bool { deletedAt != nil }

    func touch(_ now: Date = .now) {
        updatedAt = now
    }

    func markDeleted(_ now: Date = .now) {
        deletedAt = now
        updatedAt = now
    }
}
