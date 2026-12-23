import SwiftUI
import DayliCore
import DayliDesignSystem
import DayliDrawing

/// A month of mood shapes. Each day shows the shape the person colored in,
/// or the logged mood's color if there's no drawing yet. Tap a day to log it.
struct MoodPageView: View {
    let notebook: Notebook
    let month: MonthKey

    /// The notebook's own palette.
    private var moods: [Mood] { notebook.activeMoods }

    @State private var editingDay: DayKey?

    private let columns = Array(repeating: GridItem(.flexible(), spacing: 10), count: 7)

    /// Live entries for this month, keyed by day.
    private var entriesByDay: [String: MoodEntry] {
        let prefix = month.rawValue + "-"
        let entries = (notebook.moodEntries ?? []).filter { $0.deletedAt == nil && $0.dayRaw.hasPrefix(prefix) }
        return Dictionary(entries.map { ($0.dayRaw, $0) }, uniquingKeysWith: { a, b in a.updatedAt >= b.updatedAt ? a : b })
    }

    var body: some View {
        let entries = entriesByDay
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                LazyVGrid(columns: columns, spacing: 10) {
                    ForEach(month.days, id: \.self) { day in
                        let entry = entries[day.rawValue]
                        Button {
                            editingDay = day
                        } label: {
                            MoodDayCell(day: day, entry: entry, mood: notebook.mood(withID: entry?.moodID))
                        }
                        .buttonStyle(.plain)
                    }
                }
                MoodLegend(moods: moods)
            }
            .padding(24)
        }
        .dayliBackground()
        .navigationBarTitleDisplayMode(.inline)
        .monthHeader("Mood", hex: notebook.colorHex(for: month))
        .sheet(item: $editingDay) { day in
            MoodDayEditor(
                day: day,
                notebook: notebook,
                existing: entries[day.rawValue],
                moods: moods
            )
        }
    }
}

private struct MoodDayCell: View {
    @Environment(\.drawingStore) private var drawingStore
    let day: DayKey
    let entry: MoodEntry?
    let mood: Mood?

    var body: some View {
        ZStack {
            Circle()
                .fill(mood.map { Color(hex: $0.colorHex) } ?? DayliColor.paper)
                .overlay(Circle().strokeBorder(DayliColor.border, style: StrokeStyle(lineWidth: 1, dash: mood == nil ? [4, 3] : [])))
            if let image = drawingStore?.loadThumbnail(entry?.thumbnailID) {
                Image(uiImage: image)
                    .resizable()
                    .scaledToFit()
                    .padding(4)
            }
            Text(String(day.day))
                .font(DayliFont.caption(14, weight: .bold))
                .foregroundStyle(mood.map { DayliColor.readableText(on: $0.colorHex) } ?? DayliColor.ink)
        }
        .aspectRatio(1, contentMode: .fit)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(day.day), \(mood?.name ?? "no mood logged")")
        .accessibilityAddTraits(.isButton)
    }
}

private struct MoodLegend: View {
    let moods: [Mood]

    var body: some View {
        // Every mood has a name, so color is never the only signal.
        FlowRow(spacing: 16) {
            ForEach(moods) { mood in
                HStack(spacing: 8) {
                    Swatch(hex: mood.colorHex, size: 22)
                    Text(mood.name)
                        .font(DayliFont.body(15, weight: .semibold))
                        .foregroundStyle(DayliColor.ink)
                }
            }
        }
        .paperCard(padding: 16)
    }
}

/// Wraps children onto new lines when they don't fit.
struct FlowRow: Layout {
    var spacing: CGFloat = 8

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let maxWidth = proposal.width ?? .infinity
        var x: CGFloat = 0, y: CGFloat = 0, rowHeight: CGFloat = 0, widest: CGFloat = 0
        for subview in subviews {
            let size = subview.sizeThatFits(.unspecified)
            if x > 0, x + size.width > maxWidth {
                x = 0
                y += rowHeight + spacing
                rowHeight = 0
            }
            x += size.width + spacing
            rowHeight = max(rowHeight, size.height)
            widest = max(widest, x - spacing)
        }
        return CGSize(width: widest, height: y + rowHeight)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        var x = bounds.minX, y = bounds.minY, rowHeight: CGFloat = 0
        for subview in subviews {
            let size = subview.sizeThatFits(.unspecified)
            if x > bounds.minX, x + size.width > bounds.maxX {
                x = bounds.minX
                y += rowHeight + spacing
                rowHeight = 0
            }
            subview.place(at: CGPoint(x: x, y: y), proposal: ProposedViewSize(size))
            x += size.width + spacing
            rowHeight = max(rowHeight, size.height)
        }
    }
}
