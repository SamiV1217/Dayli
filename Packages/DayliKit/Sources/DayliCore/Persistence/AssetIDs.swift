import Foundation
import CryptoKit

/// Asset IDs that can be worked out rather than stored.
public enum AssetIDs {
    /// The thumbnail that goes with a drawing, for records that have a
    /// `drawingID` but no `thumbnailID` field (adding one would need a schema
    /// version). Derived by hashing, so every device gets the same ID and the
    /// synced thumbnail is found and replaced rather than duplicated.
    public static func thumbnailID(forDrawing drawingID: UUID) -> UUID {
        derived("dayli.thumbnail.\(drawingID.uuidString)")
    }

    /// The hand-drawn birthday art for a notebook. Each notebook is one year,
    /// so each year gets its own, with no field on `Notebook`.
    public static func birthdayDrawingID(forNotebook notebookID: UUID) -> UUID {
        derived("dayli.birthdays.\(notebookID.uuidString)")
    }

    /// The hand-drawn banner for a tracker. Derived from the tracker's ID, so
    /// the tracker needs no field for it and every device finds the same asset.
    public static func trackerBannerDrawingID(forTracker trackerID: UUID) -> UUID {
        derived("dayli.tracker.banner.\(trackerID.uuidString)")
    }

    /// The hand-drawn cover for one month. Derived from notebook and month
    /// rather than the page, so duplicate Cover pages share one drawing and a
    /// removed Cover gets its art back when added again.
    public static func coverDrawingID(forNotebook notebookID: UUID, month: MonthKey) -> UUID {
        derived("dayli.cover.\(notebookID.uuidString).\(month.rawValue)")
    }

    private static func derived(_ name: String) -> UUID {
        let digest = SHA256.hash(data: Data(name.utf8))
        var bytes = Array(digest.prefix(16))
        bytes[6] = (bytes[6] & 0x0F) | 0x50 // version 5 layout (name-based)
        bytes[8] = (bytes[8] & 0x3F) | 0x80 // RFC 4122 variant
        return UUID(uuid: (bytes[0], bytes[1], bytes[2], bytes[3], bytes[4], bytes[5], bytes[6], bytes[7],
                           bytes[8], bytes[9], bytes[10], bytes[11], bytes[12], bytes[13], bytes[14], bytes[15]))
    }
}

extension DayliSchemaV1.JournalEntry {
    /// The thumbnail for `drawingID`, if there is a drawing.
    public var thumbnailID: UUID? {
        drawingID.map(AssetIDs.thumbnailID(forDrawing:))
    }
}
