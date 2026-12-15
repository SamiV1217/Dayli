import SwiftUI
import UIKit
import DayliCore
import DayliDesignSystem
import DayliDrawing

/// A tiny seeded random source, so a hand-drawn shape wobbles the same way
/// every time it is drawn (and differently for each tracker).
struct WobbleRandom {
    private var state: UInt64

    init(seed: UInt64) { state = seed &+ 0x9E37_79B9_7F4A_7C15 }

    /// A value in -1...1.
    mutating func next() -> CGFloat {
        state = state &+ 0x9E37_79B9_7F4A_7C15
        var z = state
        z = (z ^ (z >> 30)) &* 0xBF58_476D_1CE4_E5B9
        z = (z ^ (z >> 27)) &* 0x94D0_49BB_1331_11EB
        z ^= z >> 31
        return CGFloat(Double(z % 20_001) / 10_000.0 - 1.0)
    }
}

extension UUID {
    /// A seed that stays the same across launches (`hashValue` does not).
    var wobbleSeed: UInt64 {
        withUnsafeBytes(of: uuid) { bytes in
            bytes.reduce(UInt64(14_695_981_039_346_656_037)) { ($0 ^ UInt64($1)) &* 1_099_511_628_211 }
        }
    }
}

/// A banner with swallowtail ends and slightly uneven edges, like one drawn
/// freehand in a bullet journal.
struct RibbonShape: Shape {
    var seed: UInt64

    func path(in rect: CGRect) -> Path {
        var random = WobbleRandom(seed: seed)
        func jitter(_ amount: CGFloat) -> CGFloat { random.next() * amount }

        let notch = min(18, rect.width * 0.07)
        let topLeft = CGPoint(x: rect.minX + jitter(2), y: rect.minY + jitter(2))
        let topRight = CGPoint(x: rect.maxX + jitter(2), y: rect.minY + jitter(2))
        let rightNotch = CGPoint(x: rect.maxX - notch + jitter(2), y: rect.midY + jitter(2))
        let bottomRight = CGPoint(x: rect.maxX + jitter(2), y: rect.maxY + jitter(2))
        let bottomLeft = CGPoint(x: rect.minX + jitter(2), y: rect.maxY + jitter(2))
        let leftNotch = CGPoint(x: rect.minX + notch + jitter(2), y: rect.midY + jitter(2))

        var path = Path()
        path.move(to: topLeft)
        // The top and bottom edges bow a little, as a hand-drawn line does.
        path.addQuadCurve(to: topRight, control: CGPoint(x: rect.midX + jitter(20), y: rect.minY + jitter(4)))
        path.addLine(to: rightNotch)
        path.addLine(to: bottomRight)
        path.addQuadCurve(to: bottomLeft, control: CGPoint(x: rect.midX + jitter(20), y: rect.maxY + jitter(4)))
        path.addLine(to: leftNotch)
        path.closeSubpath()
        return path
    }
}

/// A wavy underline that wanders a little, like a pen squiggle.
struct SquiggleShape: Shape {
    var seed: UInt64
    var waves: CGFloat = 6

    func path(in rect: CGRect) -> Path {
        var random = WobbleRandom(seed: seed)
        let steps = 48
        var path = Path()
        for step in 0...steps {
            let t = CGFloat(step) / CGFloat(steps)
            let swing = sin(t * waves * .pi * 2) * rect.height * 0.35
            let point = CGPoint(
                x: rect.minX + t * rect.width,
                y: rect.midY + swing + random.next() * rect.height * 0.08
            )
            step == 0 ? path.move(to: point) : path.addLine(to: point)
        }
        return path
    }
}

/// A banner with one straight end and one pointed end, like a pennant.
struct FlagShape: Shape {
    var seed: UInt64

    func path(in rect: CGRect) -> Path {
        var random = WobbleRandom(seed: seed)
        func jitter(_ amount: CGFloat) -> CGFloat { random.next() * amount }

        let point = min(30, rect.width * 0.1)
        var path = Path()
        path.move(to: CGPoint(x: rect.minX + jitter(2), y: rect.minY + jitter(2)))
        path.addQuadCurve(
            to: CGPoint(x: rect.maxX - point + jitter(2), y: rect.minY + jitter(2)),
            control: CGPoint(x: rect.midX + jitter(20), y: rect.minY + jitter(4))
        )
        path.addLine(to: CGPoint(x: rect.maxX + jitter(2), y: rect.midY + jitter(2)))
        path.addLine(to: CGPoint(x: rect.maxX - point + jitter(2), y: rect.maxY + jitter(2)))
        path.addQuadCurve(
            to: CGPoint(x: rect.minX + jitter(2), y: rect.maxY + jitter(2)),
            control: CGPoint(x: rect.midX + jitter(20), y: rect.maxY + jitter(4))
        )
        path.closeSubpath()
        return path
    }
}

/// A banner whose ends bulge outward, like a rolled-up scroll.
struct ScrollShape: Shape {
    var seed: UInt64

    func path(in rect: CGRect) -> Path {
        var random = WobbleRandom(seed: seed)
        func jitter(_ amount: CGFloat) -> CGFloat { random.next() * amount }

        let curl = min(22, rect.width * 0.08)
        let left = rect.minX + curl
        let right = rect.maxX - curl
        var path = Path()
        path.move(to: CGPoint(x: left + jitter(2), y: rect.minY + jitter(2)))
        path.addQuadCurve(
            to: CGPoint(x: right + jitter(2), y: rect.minY + jitter(2)),
            control: CGPoint(x: rect.midX + jitter(20), y: rect.minY + jitter(4))
        )
        // The right roll.
        path.addQuadCurve(
            to: CGPoint(x: right + jitter(2), y: rect.maxY + jitter(2)),
            control: CGPoint(x: rect.maxX + jitter(2), y: rect.midY + jitter(2))
        )
        path.addQuadCurve(
            to: CGPoint(x: left + jitter(2), y: rect.maxY + jitter(2)),
            control: CGPoint(x: rect.midX + jitter(20), y: rect.maxY + jitter(4))
        )
        // The left roll.
        path.addQuadCurve(
            to: CGPoint(x: left + jitter(2), y: rect.minY + jitter(2)),
            control: CGPoint(x: rect.minX + jitter(2), y: rect.midY + jitter(2))
        )
        path.closeSubpath()
        return path
    }
}

/// A strip of washi tape: straight top and bottom, torn zigzag ends.
struct TapeShape: Shape {
    var seed: UInt64

    func path(in rect: CGRect) -> Path {
        var random = WobbleRandom(seed: seed)
        let teeth = max(3, Int(rect.height / 9))
        let depth: CGFloat = 5
        var path = Path()
        path.move(to: CGPoint(x: rect.minX + depth, y: rect.minY))
        path.addLine(to: CGPoint(x: rect.maxX - depth, y: rect.minY))
        for step in 1...teeth {
            let y = rect.minY + rect.height * CGFloat(step) / CGFloat(teeth)
            let x = rect.maxX - (step.isMultiple(of: 2) ? depth : 0) + random.next() * 1.5
            path.addLine(to: CGPoint(x: x, y: y))
        }
        path.addLine(to: CGPoint(x: rect.minX + depth, y: rect.maxY))
        for step in 1...teeth {
            let y = rect.maxY - rect.height * CGFloat(step) / CGFloat(teeth)
            let x = rect.minX + (step.isMultiple(of: 2) ? depth : 0) + random.next() * 1.5
            path.addLine(to: CGPoint(x: x, y: y))
        }
        path.closeSubpath()
        return path
    }
}

/// A tracker's name on a banner. A ready-made style draws the name with a
/// double squiggle under it. A drawn banner shows the person's own picture,
/// with the name in plain script above it.
struct TrackerBanner: View {
    let name: String
    let seed: UInt64
    let fill: Color
    var style: TrackerBannerStyle = .swallowtail
    /// The thumbnail of a drawn banner. Without it a drawn style falls back to the swallowtail.
    var drawn: UIImage?
    /// Smaller, for the style choices in the editor.
    var compact = false

    var body: some View {
        Group {
            if style == .drawn, let drawn {
                drawnBanner(drawn)
            } else {
                templateBanner(style == .drawn ? .swallowtail : style)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(name)
        .accessibilityAddTraits(.isHeader)
    }

    private func drawnBanner(_ image: UIImage) -> some View {
        VStack(spacing: 6) {
            Text(name)
                .font(DayliFont.title(compact ? 18 : 30))
                .foregroundStyle(DayliColor.ink)
                .multilineTextAlignment(.center)
                .lineLimit(1)
            Image(uiImage: image)
                .resizable()
                .scaledToFit()
                .frame(maxHeight: compact ? 36 : 90)
        }
        .frame(maxWidth: .infinity)
    }

    private func templateBanner(_ style: TrackerBannerStyle) -> some View {
        VStack(spacing: 2) {
            Text(name)
                .font(DayliFont.title(compact ? 20 : 34))
                .foregroundStyle(DayliColor.ink)
                .multilineTextAlignment(.center)
                .lineLimit(compact ? 1 : 2)
            SquiggleShape(seed: seed &+ 1, waves: 7)
                .stroke(DayliColor.ink, style: StrokeStyle(lineWidth: compact ? 1.5 : 2.5, lineCap: .round, lineJoin: .round))
                .frame(height: compact ? 5 : 9)
                .padding(.horizontal, 6)
            SquiggleShape(seed: seed &+ 2, waves: 5)
                .stroke(DayliColor.ink.opacity(0.7), style: StrokeStyle(lineWidth: compact ? 1.2 : 2, lineCap: .round, lineJoin: .round))
                .frame(height: compact ? 4 : 7)
                .padding(.horizontal, compact ? 14 : 28)
        }
        .padding(.horizontal, style == .underline ? 6 : (compact ? 22 : 44))
        .padding(.vertical, compact ? 6 : 12)
        .background { shape(for: style) }
    }

    @ViewBuilder
    private func shape(for style: TrackerBannerStyle) -> some View {
        switch style {
        case .flag: outlined(FlagShape(seed: seed))
        case .scroll: outlined(ScrollShape(seed: seed))
        case .tape: outlined(TapeShape(seed: seed))
        case .underline, .drawn: EmptyView()
        case .swallowtail: outlined(RibbonShape(seed: seed))
        }
    }

    private func outlined<S: Shape>(_ shape: S) -> some View {
        shape
            .fill(fill)
            .overlay(shape.stroke(DayliColor.ink, style: StrokeStyle(lineWidth: compact ? 1.5 : 2.5, lineJoin: .round)))
    }
}

/// A tracker's banner, loading its drawing when it has one.
struct TrackerBannerView: View {
    @Environment(\.drawingStore) private var drawingStore

    let tracker: Tracker
    @State private var drawn: UIImage?

    var body: some View {
        TrackerBanner(
            name: tracker.name,
            seed: tracker.id.wobbleSeed,
            fill: Color(hex: tracker.levelColorHexes[1]),
            style: tracker.bannerStyle,
            drawn: drawn
        )
        // Reloads after an edit (`updatedAt` changes when the editor saves).
        .task(id: tracker.updatedAt) {
            guard tracker.bannerStyle == .drawn else { drawn = nil; return }
            let drawingID = AssetIDs.trackerBannerDrawingID(forTracker: tracker.id)
            drawn = drawingStore?.loadThumbnail(AssetIDs.thumbnailID(forDrawing: drawingID))
        }
    }
}
