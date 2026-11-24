import SwiftUI

/// Dancing Script page title, e.g. a month name.
public struct PageTitle: View {
    private let text: String
    private let size: CGFloat

    public init(_ text: String, size: CGFloat = 34) {
        self.text = text
        self.size = size
    }

    public var body: some View {
        Text(text)
            .font(DayliFont.title(size))
            .foregroundStyle(DayliColor.ink)
            .accessibilityAddTraits(.isHeader)
    }
}

/// A paper card: cream paper, rounded, with a sand edge.
public struct PaperCard: ViewModifier {
    var cornerRadius: CGFloat
    var padding: CGFloat

    public func body(content: Content) -> some View {
        content
            .padding(padding)
            .background(
                RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                    .fill(DayliColor.paper)
                    .shadow(color: DayliColor.sand, radius: 0, x: 0, y: 1)
            )
    }
}

public extension View {
    func paperCard(cornerRadius: CGFloat = 20, padding: CGFloat = 20) -> some View {
        modifier(PaperCard(cornerRadius: cornerRadius, padding: padding))
    }

    /// The cream page background, edge to edge.
    func dayliBackground(_ color: Color = DayliColor.background) -> some View {
        background(color.ignoresSafeArea())
    }
}

/// Teal capsule button with white bold Quicksand.
public struct DayliPrimaryButtonStyle: ButtonStyle {
    public init() {}

    public func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(DayliFont.button())
            .foregroundStyle(.white)
            .padding(.horizontal, 24)
            .frame(minHeight: 48)
            .background(Capsule().fill(DayliColor.teal))
            .opacity(configuration.isPressed ? 0.85 : 1)
    }
}

/// Outlined secondary button in ink.
public struct DayliSecondaryButtonStyle: ButtonStyle {
    public init() {}

    public func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(DayliFont.button())
            .foregroundStyle(DayliColor.ink)
            .padding(.horizontal, 24)
            .frame(minHeight: 48)
            .background(Capsule().strokeBorder(DayliColor.ink, lineWidth: 1.5))
            .opacity(configuration.isPressed ? 0.7 : 1)
    }
}

public extension ButtonStyle where Self == DayliPrimaryButtonStyle {
    static var dayliPrimary: DayliPrimaryButtonStyle { DayliPrimaryButtonStyle() }
}

public extension ButtonStyle where Self == DayliSecondaryButtonStyle {
    static var dayliSecondary: DayliSecondaryButtonStyle { DayliSecondaryButtonStyle() }
}

/// A round color swatch with an ink outline, as on the brand sheet.
public struct Swatch: View {
    let hex: String
    let size: CGFloat
    let isSelected: Bool

    public init(hex: String, size: CGFloat = 44, isSelected: Bool = false) {
        self.hex = hex
        self.size = size
        self.isSelected = isSelected
    }

    public var body: some View {
        Circle()
            .fill(Color(hex: hex))
            .overlay(Circle().strokeBorder(DayliColor.ink, lineWidth: isSelected ? 3 : 1.5))
            .frame(width: size, height: size)
    }
}
