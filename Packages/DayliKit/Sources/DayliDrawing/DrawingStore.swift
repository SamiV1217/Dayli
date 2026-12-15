import UIKit
import PencilKit
import DayliCore

/// Saves drawings through `AssetStore` (encrypted, synced via iCloud) and
/// keeps a PNG thumbnail beside each one, so grids (the month's mood shapes,
/// Trends) never render dozens of live drawings.
@MainActor
public struct DrawingStore {
    public let assets: AssetStore

    public init(assets: AssetStore) {
        self.assets = assets
    }

    public struct Saved: Sendable {
        public let drawingID: UUID
        public let thumbnailID: UUID?
    }

    /// Writes `drawing`, replacing the assets at `existing` IDs if given so a
    /// record keeps pointing at the same assets.
    public func save(
        _ drawing: PKDrawing,
        replacing existing: (drawingID: UUID?, thumbnailID: UUID?) = (nil, nil),
        thumbnailSize: CGSize = CGSize(width: 240, height: 240)
    ) throws -> Saved {
        let drawingID = try assets.save(drawing.dataRepresentation(), kind: .drawing, id: existing.drawingID ?? UUID())

        var thumbnailID: UUID?
        if let png = Self.thumbnail(for: drawing, size: thumbnailSize)?.pngData() {
            thumbnailID = try assets.save(png, kind: .thumbnail, id: existing.thumbnailID ?? UUID())
        } else if let old = existing.thumbnailID {
            assets.delete(old, kind: .thumbnail)
        }
        return Saved(drawingID: drawingID, thumbnailID: thumbnailID)
    }

    public func loadDrawing(_ id: UUID?) -> PKDrawing? {
        guard let id, let data = assets.load(id, kind: .drawing) else { return nil }
        return try? PKDrawing(data: data)
    }

    public func loadThumbnail(_ id: UUID?) -> UIImage? {
        guard let id, let data = assets.load(id, kind: .thumbnail) else { return nil }
        return UIImage(data: data)
    }

    public func delete(drawingID: UUID?, thumbnailID: UUID?) {
        if let drawingID { assets.delete(drawingID, kind: .drawing) }
        if let thumbnailID { assets.delete(thumbnailID, kind: .thumbnail) }
    }

    /// Renders the drawing's strokes, fitted into `size`. Nil for an empty drawing.
    public static func thumbnail(for drawing: PKDrawing, size: CGSize) -> UIImage? {
        let bounds = drawing.bounds
        guard !bounds.isEmpty, bounds.width > 0, bounds.height > 0 else { return nil }
        let scale = min(size.width / bounds.width, size.height / bounds.height)
        // Render in light mode so ink colors match the paper, whatever the device setting.
        var image: UIImage?
        UITraitCollection(userInterfaceStyle: .light).performAsCurrent {
            image = drawing.image(from: bounds, scale: scale * UIScreen.main.scale)
        }
        return image
    }
}
