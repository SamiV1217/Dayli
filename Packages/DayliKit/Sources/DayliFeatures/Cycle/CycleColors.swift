import SwiftUI
import DayliCore
import DayliDesignSystem

/// Flow colors for the cycle page. Named in the key and read aloud, never
/// color alone (see "Show numbers on colors").
enum CycleColors {
    static func hex(for flow: CycleFlow) -> String {
        switch flow {
        case .spotting: "#F6D3CE"
        case .light: "#EDA59D"
        case .medium: "#D4655F"
        case .heavy: "#8E3040"
        }
    }

    static func color(for flow: CycleFlow) -> Color { Color(hex: hex(for: flow)) }

    /// Text that stays readable on a flow color.
    static func text(on flow: CycleFlow) -> Color {
        DayliColor.readableText(on: hex(for: flow))
    }

    /// The soft outline used for days the page expects, not days that were logged.
    static let predicted = Color(hex: "#D4655F")
}
