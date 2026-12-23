import Foundation
import CoreGraphics

/// Settings saved in a Cover page's `payload`. Raw strings, so a choice added
/// by a newer version falls back to the default instead of failing to decode.
public struct CoverPageSettings: Codable, Equatable, Sendable {
    /// Nil follows the notebook's paper color.
    public var paperHex: String?
    public var letteringRaw: String
    public var guideRaw: String
    /// What the person typed as the title. Nil or blank prints the month's name.
    public var customTitle: String?

    public init(paperHex: String? = nil, lettering: CoverLettering = .script, guide: CoverGuide = .off) {
        self.paperHex = paperHex
        self.letteringRaw = lettering.rawValue
        self.guideRaw = guide.rawValue
    }

    public var lettering: CoverLettering {
        get { CoverLettering(rawValue: letteringRaw) ?? .script }
        set { letteringRaw = newValue.rawValue }
    }

    public var guide: CoverGuide {
        get { CoverGuide(rawValue: guideRaw) ?? .off }
        set { guideRaw = newValue.rawValue }
    }

    /// The title to print: what was typed, else the month's name.
    public func title(for month: MonthKey) -> String {
        let typed = customTitle?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        return typed.isEmpty ? month.name() : typed
    }

    public static let papers: [(name: String, hex: String)] = [
        ("Cream", "#FFFCF4"), ("Mint", "#DCEFEA"), ("Peach", "#F9D9C4"),
        ("Butter", "#FBE7B5"), ("Sky", "#D6E6F5"), ("Lilac", "#E4DBF3"),
    ]
}

/// How the month's name is lettered on the cover. With `drawn`, nothing is
/// printed: the person draws the title as part of their cover.
public enum CoverLettering: String, CaseIterable, Sendable {
    case script, handwritten, print, drawn

    /// The choices for a typed title.
    public static let typed: [CoverLettering] = [.script, .handwritten, .print]

    public var title: String { rawValue.capitalized }
}

/// A faint picture to trace over. Shown only while drawing.
public enum CoverGuide: String, CaseIterable, Sendable {
    case off, sunAndVine, moon, waves, leaves

    public var title: String {
        switch self {
        case .off: "No guide"
        case .sunAndVine: "Sun and vine"
        case .moon: "Moon"
        case .waves: "Waves"
        case .leaves: "Leaves"
        }
    }
}

/// The paper fills the screen. The title, guide and drawing are placed against
/// one fixed-size page centered on it, so a drawing made on an iPad lands in the
/// same place on an iPhone. Strokes are stored in `designSize` coordinates and
/// may run past the page onto the paper around it.
public enum CoverLayout {
    public static let designSize = CGSize(width: 358, height: 676)

    /// Where the page sits on a screen area of `size`. The result must keep
    /// the design's aspect ratio (one scale for both axes) and be centered.
    public static func pageRect(in size: CGSize) -> CGRect {
        fit(designSize, in: size)
    }

    /// The largest centered rect in `size` with the shape of `content`.
    public static func fit(_ content: CGSize, in size: CGSize) -> CGRect {
        let scale = max(0.01, min(size.width / content.width, size.height / content.height))
        let fitted = CGSize(width: content.width * scale, height: content.height * scale)
        return CGRect(x: (size.width - fitted.width) / 2, y: (size.height - fitted.height) / 2,
                      width: fitted.width, height: fitted.height)
    }
}

extension DayliSchemaV1.Page {
    public var coverSettings: CoverPageSettings {
        decodePayload(CoverPageSettings.self) ?? CoverPageSettings()
    }
}
