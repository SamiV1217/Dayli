import Foundation
import CryptoKit

/// Encrypts asset files (drawings, thumbnails, photos) before they touch disk.
///
/// Why our own encryption: CloudKit's encrypted fields are end to end, but
/// CloudKit *assets* are end-to-end encrypted only for people who have turned
/// on Advanced Data Protection. Encrypting the bytes ourselves makes drawings
/// and photos end to end for everyone, and keeps working unchanged if Dayli
/// later moves to its own backend (the server only ever sees ciphertext).
public protocol AssetCipher: Sendable {
    func seal(_ plaintext: Data) throws -> Data
    func open(_ sealed: Data) throws -> Data
}

public enum AssetCipherError: Error, Equatable {
    case notDayliCiphertext
    case unknownKey(UUID)
}

/// AES-256-GCM with a key ID in the header, so files written on two devices
/// with different keys (before iCloud Keychain synced) can both be read.
///
/// Layout: `"DLY1"` (4 bytes) + key ID (16 bytes) + AES-GCM combined box
/// (nonce + ciphertext + tag).
public struct KeyRingCipher: AssetCipher {
    static let magic = Data("DLY1".utf8)
    let keyRing: KeyRing

    public init(keyRing: KeyRing) {
        self.keyRing = keyRing
    }

    public func seal(_ plaintext: Data) throws -> Data {
        let (keyID, key) = try keyRing.currentKey()
        let box = try AES.GCM.seal(plaintext, using: key)
        guard let combined = box.combined else { throw CryptoKitError.incorrectParameterSize }
        var out = Self.magic
        out.append(keyID.data)
        out.append(combined)
        return out
    }

    public func open(_ sealed: Data) throws -> Data {
        let headerLength = Self.magic.count + 16
        guard sealed.count > headerLength, sealed.prefix(Self.magic.count) == Self.magic else {
            throw AssetCipherError.notDayliCiphertext
        }
        let idStart = sealed.startIndex + Self.magic.count
        let keyID = UUID(data: sealed[idStart..<(idStart + 16)])
        guard let key = try keyRing.key(for: keyID) else { throw AssetCipherError.unknownKey(keyID) }
        let box = try AES.GCM.SealedBox(combined: sealed[(idStart + 16)...])
        return try AES.GCM.open(box, using: key)
    }
}

extension UUID {
    var data: Data {
        withUnsafeBytes(of: uuid) { Data($0) }
    }

    /// `bytes` must be exactly 16 bytes.
    init(data bytes: Data) {
        let raw = Array(bytes)
        precondition(raw.count == 16)
        self.init(uuid: (raw[0], raw[1], raw[2], raw[3], raw[4], raw[5], raw[6], raw[7],
                         raw[8], raw[9], raw[10], raw[11], raw[12], raw[13], raw[14], raw[15]))
    }
}
