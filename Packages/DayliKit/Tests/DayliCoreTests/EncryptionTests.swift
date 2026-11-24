import XCTest
import CryptoKit
@testable import DayliCore

final class EncryptionTests: XCTestCase {
    func testSealOpenRoundTrip() throws {
        let cipher = KeyRingCipher(keyRing: InMemoryKeyRing())
        let plaintext = Data("Slow morning, coffee on the porch.".utf8)
        let sealed = try cipher.seal(plaintext)
        XCTAssertNotEqual(sealed, plaintext)
        XCTAssertNil(sealed.range(of: plaintext))
        XCTAssertEqual(try cipher.open(sealed), plaintext)
    }

    func testTamperingIsDetected() throws {
        let cipher = KeyRingCipher(keyRing: InMemoryKeyRing())
        var sealed = try cipher.seal(Data([1, 2, 3, 4]))
        sealed[sealed.count - 1] ^= 0xFF
        XCTAssertThrowsError(try cipher.open(sealed))
    }

    func testRejectsPlainFilesAndUnknownKeys() throws {
        let cipher = KeyRingCipher(keyRing: InMemoryKeyRing())
        XCTAssertThrowsError(try cipher.open(Data("not encrypted at all, just text".utf8))) { error in
            XCTAssertEqual(error as? AssetCipherError, .notDayliCiphertext)
        }
        let other = try KeyRingCipher(keyRing: InMemoryKeyRing()).seal(Data([9]))
        XCTAssertThrowsError(try cipher.open(other))
    }

    func testFileFromAnotherDevicesKeyOpensOnceThatKeySyncs() throws {
        let deviceA = InMemoryKeyRing()
        let deviceB = InMemoryKeyRing()
        let sealedOnB = try KeyRingCipher(keyRing: deviceB).seal(Data([7, 7]))

        let (idB, keyB) = try deviceB.currentKey()
        deviceA.importKey(keyB, id: idB)
        XCTAssertEqual(try KeyRingCipher(keyRing: deviceA).open(sealedOnB), Data([7, 7]))
    }

    @MainActor
    func testAssetStoreOnlyEverStoresCiphertext() throws {
        let store = try AssetStore.inMemory()
        let secret = Data("cycle day 14".utf8)
        let id = try store.save(secret, kind: .drawing)
        let stored = try XCTUnwrap(store.sealedData(id))
        XCTAssertNil(stored.range(of: secret))
        XCTAssertEqual(store.load(id, kind: .drawing), secret)

        // Saving again with the same ID replaces the asset in place.
        try store.save(Data("updated".utf8), kind: .drawing, id: id)
        XCTAssertEqual(store.load(id, kind: .drawing), Data("updated".utf8))
    }
}
