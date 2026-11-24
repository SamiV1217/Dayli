import Foundation
import SwiftData

extension DayliSchemaV1 {
    /// The bytes of a drawing, thumbnail or photo, already encrypted by
    /// `AssetStore` before they get here.
    ///
    /// `.externalStorage` keeps large data in files beside the database, and
    /// CloudKit syncs it as an asset. Because the bytes are Dayli ciphertext,
    /// the asset is end-to-end encrypted whether or not the person has
    /// Advanced Data Protection on.
    @Model
    public final class AssetBlob: SyncableRecord {
        /// The asset ID that other records point at (`drawingID`, `photoID`...).
        public var id: UUID = UUID()
        public var createdAt: Date = Date()
        public var updatedAt: Date = Date()
        public var deletedAt: Date?

        public var kindRaw: String = AssetKind.drawing.rawValue
        @Attribute(.externalStorage) public var sealedData: Data?

        public init(id: UUID, kind: AssetKind, sealedData: Data) {
            self.id = id
            self.kindRaw = kind.rawValue
            self.sealedData = sealedData
        }
    }
}
