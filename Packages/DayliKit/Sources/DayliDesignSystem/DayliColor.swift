import SwiftUI
import UIKit

/// Brand colors from the "Fonts and colors" sheet in the design artifact.
/// Pair text and backgrounds only as the sheet lists. No gradients, no emoji,
/// orange as a fill only, danger always with a text label.
public enum DayliColor {
    // Core
    /// Page background. Ink on it: 11.0:1.
    public static let background = Color(hex: "#F9F4EA")
    /// Cards and journal pages.
    public static let paper = Color(hex: "#FFFCF4")
    /// Body text, icons, outlines.
    public static let ink = Color(hex: "#1F3A40")
    /// Primary buttons, links, done states. White on it: 6.3:1.
    public static let teal = Color(hex: "#1B6B61")
    /// Fills, highlights, selected tool. Never text.
    public static let orange = Color(hex: "#F58A3C")
    /// Orange text and accents on paper.
    public static let burntOrange = Color(hex: "#B4501A")
    /// Captions and secondary text.
    public static let mutedInk = Color(hex: "#546A6F")
    /// Dividers and card edges.
    public static let sand = Color(hex: "#E6DAC6")
    /// Dashed and input outlines only.
    public static let border = Color(hex: "#8A7F69")
    /// Delete and warnings, always with a label.
    public static let danger = Color(hex: "#A83A2A")

    // Tints
    public static let mintTint = Color(hex: "#DCEFEA")   // selected and info panels
    public static let skyTint = Color(hex: "#D6E6F5")    // Best of pages
    public static let butter = Color(hex: "#FBE7B5")     // Gratitude pages
    public static let creamLight = Color(hex: "#FDF9EF") // text on ink toolbars

    /// Week page day tabs, Monday first. Ink text sits on all of them.
    public static let weekdays: [Color] = [
        "#F2B8C6", "#F4A58A", "#F6C56F", "#D7E27A", "#8CCBF0", "#9DB4F0", "#BBA6EE",
    ].map { Color(hex: $0) }

    /// Writing inks, matched by eye to Paper Mate InkJoy gel pens. All read at
    /// 3:1 or better on paper. Black (the default) and brown, then rainbow order.
    public static let inks: [(name: String, hex: String)] = [
        ("Black", "#1C1C1E"),
        ("Brown", "#7A4A12"),
        ("Red", "#B3141C"),
        ("Pink", "#E0409F"),
        ("Orange", "#CC7000"),
        ("Light green", "#759A00"),
        ("Green", "#1D6B2A"),
        ("Teal", "#009688"),
        ("Light blue", "#1E90D6"),
        ("Blue", "#1D338F"),
        ("Purple", "#6B3FA0"),
    ]

    /// Ink or white, whichever reads better on `hex` (used for day numbers on
    /// mood colors).
    public static func readableText(on hex: String) -> Color {
        prefersLightText(on: hex) ? .white : ink
    }

    /// True when white reads better than ink on `hex`.
    public static func prefersLightText(on hex: String) -> Bool {
        relativeLuminance(hex) <= 0.18
    }

    static func relativeLuminance(_ hex: String) -> Double {
        let (r, g, b) = rgb(hex)
        func channel(_ c: Double) -> Double {
            c <= 0.03928 ? c / 12.92 : pow((c + 0.055) / 1.055, 2.4)
        }
        return 0.2126 * channel(r) + 0.7152 * channel(g) + 0.0722 * channel(b)
    }

    static func rgb(_ hex: String) -> (Double, Double, Double) {
        var string = hex.trimmingCharacters(in: .whitespacesAndNewlines)
        if string.hasPrefix("#") { string.removeFirst() }
        guard string.count == 6, let value = UInt32(string, radix: 16) else { return (0, 0, 0) }
        return (
            Double((value >> 16) & 0xFF) / 255,
            Double((value >> 8) & 0xFF) / 255,
            Double(value & 0xFF) / 255
        )
    }
}

public extension Color {
    /// "#RRGGBB". Invalid strings give black.
    init(hex: String) {
        let (r, g, b) = DayliColor.rgb(hex)
        self.init(.sRGB, red: r, green: g, blue: b, opacity: 1)
    }

    /// "#RRGGBB" in sRGB, ignoring opacity. Used to store colors the person
    /// picks with the system `ColorPicker`. Wide-gamut picks are clamped.
    var hexString: String {
        var r: CGFloat = 0, g: CGFloat = 0, b: CGFloat = 0, a: CGFloat = 0
        let srgb = UIColor(self).cgColor.converted(
            to: CGColorSpace(name: CGColorSpace.sRGB)!, intent: .defaultIntent, options: nil
        )
        if let c = srgb?.components, c.count >= 3 {
            (r, g, b) = (c[0], c[1], c[2])
        } else {
            UIColor(self).getRed(&r, green: &g, blue: &b, alpha: &a)
        }
        func byte(_ v: CGFloat) -> Int { Int((min(max(v, 0), 1) * 255).rounded()) }
        return String(format: "#%02X%02X%02X", byte(r), byte(g), byte(b))
    }
}
