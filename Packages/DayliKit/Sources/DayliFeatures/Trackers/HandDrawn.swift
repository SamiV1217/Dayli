import SwiftUI
import DayliCore
import DayliDesignSystem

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

/// A tracker's name on a hand-drawn banner with a double squiggle under it.
struct TrackerBanner: View {
    let name: String
    let seed: UInt64
    let fill: Color

    var body: some View {
        VStack(spacing: 2) {
            Text(name)
                .font(DayliFont.title(34))
                .foregroundStyle(DayliColor.ink)
                .multilineTextAlignment(.center)
                .lineLimit(2)
            SquiggleShape(seed: seed &+ 1, waves: 7)
                .stroke(DayliColor.ink, style: StrokeStyle(lineWidth: 2.5, lineCap: .round, lineJoin: .round))
                .frame(height: 9)
                .padding(.horizontal, 6)
            SquiggleShape(seed: seed &+ 2, waves: 5)
                .stroke(DayliColor.ink.opacity(0.7), style: StrokeStyle(lineWidth: 2, lineCap: .round, lineJoin: .round))
                .frame(height: 7)
                .padding(.horizontal, 28)
        }
        .padding(.horizontal, 44)
        .padding(.vertical, 12)
        .background(
            RibbonShape(seed: seed)
                .fill(fill)
                .overlay(
                    RibbonShape(seed: seed)
                        .stroke(DayliColor.ink, style: StrokeStyle(lineWidth: 2.5, lineJoin: .round))
                )
        )
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(name)
        .accessibilityAddTraits(.isHeader)
    }
}
