import Foundation
import SwiftData

public enum AssetKind: String, CaseIterable, Sendable {
    case drawing
    case thumbnail
    case photo
}

/// Large binary content (drawings, thumbnails, photos). Records hold only the
/// asset's UUID (`drawingID`, `photoID`...); the bytes live in `AssetBlob`
/// rows with external storage, so they sync through iCloud with everything
/// else.
///
/// Every blob is encrypted with `cipher` (AES-GCM, keys in iCloud Keychain)
/// before it's stored, so it's end-to-end encrypted in iCloud. On device, the
/// store's files also have complete data protection (app entitlement).
@MainActor
public final class AssetStore {
    public typealias Kind = AssetKind

    private let container: ModelContainer
    private let cipher: AssetCipher
    private var context: ModelContext { container.mainContext }

    public init(container: ModelContainer, cipher: AssetCipher) {
        self.container = container
        self.cipher = cipher
    }

    /// The app's store: shares the main container, keys from iCloud Keychain.
    public static func live(container: ModelContainer) -> AssetStore {
        AssetStore(container: container, cipher: KeyRingCipher(keyRing: ICloudKeychainKeyRing()))
    }

    /// An in-memory store with in-memory keys, for previews and tests.
    public static func inMemory(container: ModelContainer? = nil, keyRing: KeyRing = InMemoryKeyRing()) throws -> AssetStore {
        AssetStore(container: try container ?? DayliStore.makeContainer(inMemory: true),
                   cipher: KeyRingCipher(keyRing: keyRing))
    }

    /// Encrypts and stores `data`, replacing any asset with the same `id`.
    @discardableResult
    public func save(_ data: Data, kind: Kind, id: UUID = UUID()) throws -> UUID {
        let sealed = try cipher.seal(data)
        if let blob = blob(id) {
            blob.sealedData = sealed
            blob.kindRaw = kind.rawValue
            blob.deletedAt = nil
            blob.touch()
        } else {
            context.insert(AssetBlob(id: id, kind: kind, sealedData: sealed))
        }
        try context.save()
        return id
    }

    /// The decrypted contents, or nil if missing, deleted, not synced yet, or
    /// unreadable (e.g. its key hasn't arrived from iCloud Keychain yet).
    public func load(_ id: UUID, kind: Kind) -> Data? {
        guard let blob = blob(id), blob.deletedAt == nil, let sealed = blob.sealedData else { return nil }
        return try? cipher.open(sealed)
    }

    /// The stored (encrypted) bytes, exactly as they sync.
    public func sealedData(_ id: UUID) -> Data? {
        blob(id)?.sealedData
    }

    public func exists(_ id: UUID, kind: Kind) -> Bool {
        guard let blob = blob(id) else { return false }
        return blob.deletedAt == nil && blob.sealedData != nil
    }

    /// Tombstones the asset and drops its bytes, freeing space on every device.
    public func delete(_ id: UUID, kind: Kind) {
        guard let blob = blob(id) else { return }
        blob.sealedData = nil
        blob.markDeleted()
        try? context.save()
    }

    private func blob(_ id: UUID) -> AssetBlob? {
        // Two devices can each create a blob for a derived ID: newest wins.
        var descriptor = FetchDescriptor<AssetBlob>(
            predicate: #Predicate<AssetBlob> { $0.id == id },
            sortBy: [SortDescriptor(\.updatedAt, order: .reverse)]
        )
        descriptor.fetchLimit = 1
        return try? context.fetch(descriptor).first
    }
}
