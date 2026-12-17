import SwiftUI
import DayliCore
import DayliDesignSystem

/// The printed part of a cover, laid out in `CoverLayout.designSize` and then
/// scaled: the month's name (unless drawn) and the trace guide. The paper color
/// goes behind it and the drawing on top.
struct CoverPrint: View {
    let lettering: CoverLettering
    let title: String
    var guide: CoverGuide = .off

    var body: some View {
        ZStack(alignment: .topLeading) {
            CoverGuideShape(guide: guide)
                .frame(width: 250, height: 172)
                .opacity(0.35)
                .offset(x: 54, y: 210)
            if lettering != .drawn {
                Text(title)
                    .font(lettering.font)
                    .foregroundStyle(DayliColor.ink)
                    .lineLimit(1)
                    .minimumScaleFactor(0.4)
                    .frame(width: CoverLayout.designSize.width - 48)
                    .frame(width: CoverLayout.designSize.width)
                    .offset(y: 54)
            }
        }
        // Top-leading, so the offsets above count from the page's corner.
        .frame(width: CoverLayout.designSize.width, height: CoverLayout.designSize.height,
               alignment: .topLeading)
    }
}

extension CoverLettering {
    /// Fixed sizes: this is artwork, so it mustn't move under the drawing
    /// when the person changes their text size.
    var font: Font {
        switch self {
        // `drawn` prints no title, so its font is never shown.
        case .script, .drawn: .custom("DancingScript-Bold", fixedSize: 52)
        case .handwritten: .custom("Caveat-SemiBold", fixedSize: 60)
        case .print: .custom("Quicksand-Bold", fixedSize: 40)
        }
    }
}

/// The trace guides, drawn in the design sheet's 160×110 space.
struct CoverGuideShape: View {
    let guide: CoverGuide

    var body: some View {
        Canvas { context, size in
            context.scaleBy(x: size.width / 160, y: size.height / 110)
            for (path, hex) in strokes {
                context.stroke(path, with: .color(Color(hex: hex)),
                               style: StrokeStyle(lineWidth: 3, lineCap: .round, lineJoin: .round))
            }
        }
        .aspectRatio(160.0 / 110, contentMode: .fit)
        .accessibilityHidden(true)
    }

    private var strokes: [(Path, String)] {
        switch guide {
        case .off:
            []
        case .sunAndVine:
            [(Path { p in
                p.addEllipse(in: CGRect(x: 62, y: 20, width: 36, height: 36))
                for (a, b) in [((80, 10), (80, 4)), ((80, 66), (80, 72)), ((50, 38), (44, 38)), ((110, 38), (116, 38))] {
                    p.move(to: CGPoint(x: a.0, y: a.1))
                    p.addLine(to: CGPoint(x: b.0, y: b.1))
                }
            }, "#E8741F"),
             (Path { p in
                p.move(to: CGPoint(x: 30, y: 106))
                p.addQuadCurve(to: CGPoint(x: 58, y: 44), control: CGPoint(x: 32, y: 68))
                p.move(to: CGPoint(x: 38, y: 82))
                p.addQuadCurve(to: CGPoint(x: 19, y: 64), control: CGPoint(x: 19, y: 82))
                p.addQuadCurve(to: CGPoint(x: 38, y: 82), control: CGPoint(x: 38, y: 64))
            }, "#1B6B61")]
        case .moon:
            [(Path { p in
                p.move(to: CGPoint(x: 96, y: 14))
                p.addCurve(to: CGPoint(x: 120, y: 58), control1: CGPoint(x: 62, y: 30), control2: CGPoint(x: 86, y: 80))
                p.addCurve(to: CGPoint(x: 96, y: 14), control1: CGPoint(x: 92, y: 58), control2: CGPoint(x: 80, y: 30))
            }, "#1F3A40"),
             (Path { p in
                for (x, y, r) in [(30.0, 35.0, 5.0), (126, 88, 4)] {
                    p.move(to: CGPoint(x: x, y: y - r))
                    p.addLine(to: CGPoint(x: x, y: y + r))
                    p.move(to: CGPoint(x: x - r, y: y))
                    p.addLine(to: CGPoint(x: x + r, y: y))
                }
            }, "#E8741F")]
        case .waves:
            [(wave(y: 56), "#1B6B61"), (wave(y: 84), "#5FB8A8")]
        case .leaves:
            [(Path { p in
                p.move(to: CGPoint(x: 80, y: 106))
                p.addQuadCurve(to: CGPoint(x: 80, y: 26), control: CGPoint(x: 83, y: 66))
            }, "#1B6B61"),
             (Path { p in
                p.move(to: CGPoint(x: 80, y: 80))
                p.addQuadCurve(to: CGPoint(x: 44, y: 52), control: CGPoint(x: 46, y: 80))
                p.addQuadCurve(to: CGPoint(x: 80, y: 80), control: CGPoint(x: 80, y: 52))
                p.move(to: CGPoint(x: 80, y: 60))
                p.addQuadCurve(to: CGPoint(x: 116, y: 32), control: CGPoint(x: 114, y: 60))
                p.addQuadCurve(to: CGPoint(x: 80, y: 60), control: CGPoint(x: 80, y: 32))
            }, "#5FB8A8")]
        }
    }

    private func wave(y: CGFloat) -> Path {
        Path { p in
            p.move(to: CGPoint(x: 8, y: y))
            for i in 0..<8 {
                let x = 8 + CGFloat(i) * 18
                p.addQuadCurve(to: CGPoint(x: x + 18, y: y),
                               control: CGPoint(x: x + 9, y: i.isMultiple(of: 2) ? y - 12 : y + 12))
            }
        }
    }
}
