import Foundation
import CryptoKit
import Security

/// Holds the symmetric keys that encrypt asset files.
public protocol KeyRing: Sendable {
    /// The key new files are encrypted with, creating one if none exists.
    func currentKey() throws -> (id: UUID, key: SymmetricKey)
    /// Any key ever used, for decrypting older files.
    func key(for id: UUID) throws -> SymmetricKey?
}

/// Keys live in iCloud Keychain (synchronizable), so every device signed in to
/// the same Apple Account can read the same files, and Apple can't. Losing
/// iCloud Keychain and all its recovery options means losing the keys, the
/// same trade-off as Apple's own end-to-end encrypted data.
///
/// If two devices each create a key before the keychain syncs, both keys end
/// up on both devices; files name their key in the header, and every device
/// then converges on the same "current" key (lowest ID) for new files.
public final class ICloudKeychainKeyRing: KeyRing, @unchecked Sendable {
    private let service: String
    private let lock = NSLock()
    private var cache: [UUID: SymmetricKey] = [:]

    public init(service: String = "com.samiv.dayli.asset-keys") {
        self.service = service
    }

    public func currentKey() throws -> (id: UUID, key: SymmetricKey) {
        lock.lock(); defer { lock.unlock() }
        try reloadLocked()
        if let id = cache.keys.min(by: { $0.uuidString < $1.uuidString }), let key = cache[id] {
            return (id, key)
        }
        let id = UUID()
        let key = SymmetricKey(size: .bits256)
        try add(key, id: id)
        cache[id] = key
        return (id, key)
    }

    public func key(for id: UUID) throws -> SymmetricKey? {
        lock.lock(); defer { lock.unlock() }
        if let key = cache[id] { return key }
        try reloadLocked()
        return cache[id]
    }

    private func reloadLocked() throws {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrSynchronizable as String: kCFBooleanTrue!,
            kSecMatchLimit as String: kSecMatchLimitAll,
            kSecReturnAttributes as String: true,
            kSecReturnData as String: true,
        ]
        var result: CFTypeRef?
        let status = SecItemCopyMatching(query as CFDictionary, &result)
        if status == errSecItemNotFound { return }
        guard status == errSecSuccess, let items = result as? [[String: Any]] else {
            throw KeychainError(status: status)
        }
        for item in items {
            guard let account = item[kSecAttrAccount as String] as? String,
                  let id = UUID(uuidString: account),
                  let data = item[kSecValueData as String] as? Data, data.count == 32
            else { continue }
            cache[id] = SymmetricKey(data: data)
        }
    }

    private func add(_ key: SymmetricKey, id: UUID) throws {
        let data = key.withUnsafeBytes { Data($0) }
        let attributes: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: id.uuidString,
            kSecAttrSynchronizable as String: kCFBooleanTrue!,
            // Synchronizable items can't be ThisDeviceOnly. After-first-unlock
            // lets background work (thumbnail refresh, sync) read files.
            kSecAttrAccessible as String: kSecAttrAccessibleAfterFirstUnlock,
            kSecAttrLabel as String: "Dayli journal encryption key",
            kSecValueData as String: data,
        ]
        let status = SecItemAdd(attributes as CFDictionary, nil)
        guard status == errSecSuccess else { throw KeychainError(status: status) }
    }
}

public struct KeychainError: Error, Equatable {
    public let status: OSStatus
}

/// In-memory keys for tests and previews.
public final class InMemoryKeyRing: KeyRing, @unchecked Sendable {
    private let lock = NSLock()
    private var keys: [UUID: SymmetricKey] = [:]
    private var current: UUID?

    public init() {}

    public func currentKey() throws -> (id: UUID, key: SymmetricKey) {
        lock.lock(); defer { lock.unlock() }
        if let current, let key = keys[current] { return (current, key) }
        let id = UUID()
        let key = SymmetricKey(size: .bits256)
        keys[id] = key
        current = id
        return (id, key)
    }

    public func key(for id: UUID) throws -> SymmetricKey? {
        lock.lock(); defer { lock.unlock() }
        return keys[id]
    }

    /// Simulates a second device's key arriving via sync.
    public func importKey(_ key: SymmetricKey, id: UUID) {
        lock.lock(); defer { lock.unlock() }
        keys[id] = key
    }
}
