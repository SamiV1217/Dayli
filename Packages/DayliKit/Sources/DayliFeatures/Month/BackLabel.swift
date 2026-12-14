import SwiftUI
import DayliDesignSystem

/// Pages that are mid-edit report it here, so the back button steps aside
/// for their ✕ and ✓ (and a half-written page isn't left by accident).
struct BlocksBackKey: PreferenceKey {
    static let defaultValue = false
    static func reduce(value: inout Bool, nextValue: () -> Bool) { value = value || nextValue() }
}

extension View {
    /// Replaces the round back arrow with one that says where it goes, e.g.
    /// "‹ Notebooks". `blocked` hides it while a page is being edited.
    func backLabel(_ destination: String, blocked: Bool = false) -> some View {
        modifier(BackLabelModifier(destination: destination, blocked: blocked))
    }
}

private struct BackLabelModifier: ViewModifier {
    @Environment(\.dismiss) private var dismiss
    let destination: String
    let blocked: Bool

    func body(content: Content) -> some View {
        content
            .navigationBarBackButtonHidden(true)
            .toolbar {
                if !blocked {
                    ToolbarItem(placement: .topBarLeading) {
                        Button { dismiss() } label: {
                            HStack(spacing: 4) {
                                Image(systemName: "chevron.left")
                                Text(destination)
                                    .font(DayliFont.body(16, weight: .semibold))
                            }
                        }
                        .accessibilityLabel("Back to \(destination)")
                    }
                }
            }
    }
}
