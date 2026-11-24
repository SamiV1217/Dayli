import SwiftUI
import CoreText

/// Brand type. Three families, each with one job:
///
/// - Dancing Script: page titles and month names only.
/// - Quicksand: interface and body (labels, buttons, lists, captions).
/// - Caveat: journal text the person types on Thoughts pages and notes.
///
/// All are OFL-licensed and bundled from `Resources/Fonts` (see the README
/// there). `Font.custom(_:size:relativeTo:)` scales them with Dynamic Type.
/// If a file is missing, SwiftUI falls back to the system font.
public enum DayliFont {
    public enum Weight {
        case regular, medium, semibold, bold
    }

    /// Page titles. 40–48 on iPad, 28–34 on iPhone.
    public static func title(_ size: CGFloat = 34, weight: Weight = .bold) -> Font {
        let name = weight == .semibold ? "DancingScript-SemiBold" : "DancingScript-Bold"
        return .custom(name, size: size, relativeTo: .largeTitle)
    }

    /// Interface text. Body 16–17, captions 14 minimum, buttons bold 16.
    public static func body(_ size: CGFloat = 17, weight: Weight = .regular, relativeTo style: Font.TextStyle = .body) -> Font {
        let name: String
        switch weight {
        case .regular: name = "Quicksand-Regular"
        case .medium: name = "Quicksand-Medium"
        case .semibold: name = "Quicksand-SemiBold"
        case .bold: name = "Quicksand-Bold"
        }
        return .custom(name, size: size, relativeTo: style)
    }

    public static func caption(_ size: CGFloat = 14, weight: Weight = .medium) -> Font {
        body(size, weight: weight, relativeTo: .caption)
    }

    public static func button(_ size: CGFloat = 16) -> Font {
        body(size, weight: .bold, relativeTo: .headline)
    }

    /// Typed journal text, 34–38. Always in an ink color, never gray.
    public static func handwriting(_ size: CGFloat = 36, weight: Weight = .medium) -> Font {
        let name = weight == .semibold || weight == .bold ? "Caveat-SemiBold" : "Caveat-Medium"
        return .custom(name, size: size, relativeTo: .body)
    }
}

/// Registers the bundled font files. Call once at launch.
public enum FontRegistry {
    public static func registerBundledFonts() {
        let extensions = ["ttf", "otf"]
        let urls = extensions.flatMap { ext in
            Bundle.module.urls(forResourcesWithExtension: ext, subdirectory: nil) ?? []
        }
        for url in urls {
            // Fails harmlessly if already registered.
            CTFontManagerRegisterFontsForURL(url as CFURL, .process, nil)
        }
    }
}
