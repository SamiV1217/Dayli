import UIKit
import PencilKit
import DayliCore

/// Changing a mood's color repaints it everywhere, including shapes the
/// person already colored in by hand.
///
/// Legends, Trends and day cells read `Mood.colorHex` live, so they update on
/// their own. Hand-colored drawings have the color baked into their strokes,
/// so for every entry logged with that mood we swap strokes drawn in the old
/// color for the new one and regenerate the thumbnail. Strokes in other
/// colors (outlines, doodles) are left alone.
public enum MoodRecolor {
    /// Sets `mood`'s color and repaints its entries in `notebook`.
    /// Returns how many drawings changed.
    @MainActor
    @discardableResult
    public static func changeColor(
        of mood: Mood,
        to newHex: String,
        in notebook: Notebook,
        drawingStore: DrawingStore
    ) throws -> Int {
        let oldHex = mood.colorHex
        guard oldHex.caseInsensitiveCompare(newHex) != .orderedSame else { return 0 }
        mood.colorHex = newHex
        mood.touch()

        let oldColor = UIColor(hex: oldHex)
        let newColor = UIColor(hex: newHex)
        var changed = 0
        let entries = (notebook.moodEntries ?? []).filter { $0.moodID == mood.id && $0.deletedAt == nil }
        for entry in entries {
            guard let drawing = drawingStore.loadDrawing(entry.drawingID) else { continue }
            let (recolored, didChange) = recolor(drawing, from: oldColor, to: newColor)
            guard didChange else { continue }
            let saved = try drawingStore.save(recolored, replacing: (entry.drawingID, entry.thumbnailID))
            entry.drawingID = saved.drawingID
            entry.thumbnailID = saved.thumbnailID
            entry.touch()
            changed += 1
        }
        return changed
    }

    /// Replaces the ink color of every stroke close to `old` with `new`,
    /// keeping each stroke's ink type, opacity, path and mask.
    public static func recolor(_ drawing: PKDrawing, from old: UIColor, to new: UIColor, tolerance: CGFloat = 0.02) -> (PKDrawing, Bool) {
        var didChange = false
        let strokes = drawing.strokes.map { stroke -> PKStroke in
            guard matches(stroke.ink.color, old, tolerance: tolerance) else { return stroke }
            var copy = stroke
            let alpha = stroke.ink.color.rgba.a
            copy.ink = PKInk(stroke.ink.inkType, color: new.withAlphaComponent(alpha))
            didChange = true
            return copy
        }
        return (PKDrawing(strokes: strokes), didChange)
    }

    /// Compares RGB only; highlighter and pencil strokes carry their own alpha.
    static func matches(_ a: UIColor, _ b: UIColor, tolerance: CGFloat) -> Bool {
        let x = a.rgba, y = b.rgba
        return abs(x.r - y.r) <= tolerance && abs(x.g - y.g) <= tolerance && abs(x.b - y.b) <= tolerance
    }
}

extension UIColor {
    convenience init(hex: String) {
        var string = hex.trimmingCharacters(in: .whitespacesAndNewlines)
        if string.hasPrefix("#") { string.removeFirst() }
        let value = UInt32(string, radix: 16) ?? 0
        self.init(
            red: CGFloat((value >> 16) & 0xFF) / 255,
            green: CGFloat((value >> 8) & 0xFF) / 255,
            blue: CGFloat(value & 0xFF) / 255,
            alpha: 1
        )
    }

    /// sRGB components, resolved for light mode (PencilKit adapts ink colors
    /// for dark mode; Dayli's pages are always light).
    var rgba: (r: CGFloat, g: CGFloat, b: CGFloat, a: CGFloat) {
        let resolved = resolvedColor(with: UITraitCollection(userInterfaceStyle: .light))
        var r: CGFloat = 0, g: CGFloat = 0, b: CGFloat = 0, a: CGFloat = 0
        resolved.getRed(&r, green: &g, blue: &b, alpha: &a)
        return (r, g, b, a)
    }
}
