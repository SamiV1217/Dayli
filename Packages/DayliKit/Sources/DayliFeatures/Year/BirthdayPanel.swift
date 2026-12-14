import SwiftUI
import SwiftData
import PencilKit
import DayliCore
import DayliDesignSystem
import DayliDrawing

/// The Birthdays page's first view: this year's hand-drawn art above every
/// birthday, with the ones coming up in bold.
struct BirthdayPanel: View {
    /// How far ahead a birthday counts as coming up.
    private static let upcomingDays = 30

    @Environment(\.drawingStore) private var drawingStore
    let notebook: Notebook
    /// Called when a name is tapped.
    let onSelect: (Birthday) -> Void

    @Query(filter: #Predicate<Birthday> { $0.deletedAt == nil })
    private var birthdays: [Birthday]

    @State private var art: UIImage?
    @State private var isDrawing = false

    private let columns = [GridItem(.adaptive(minimum: 150), spacing: 12, alignment: .leading)]

    private var inYearOrder: [Birthday] {
        birthdays.sorted { ($0.month, $0.day, $0.name) < ($1.month, $1.day, $1.name) }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Button { isDrawing = true } label: {
                if let art {
                    Image(uiImage: art)
                        .resizable()
                        .scaledToFit()
                        .frame(maxWidth: .infinity, maxHeight: 180)
                } else {
                    Label("Draw this year's page", systemImage: "pencil.tip")
                        .font(DayliFont.button())
                        .frame(maxWidth: .infinity, minHeight: 90)
                        .overlay(RoundedRectangle(cornerRadius: 14)
                            .strokeBorder(DayliColor.border, style: StrokeStyle(lineWidth: 1.5, dash: [6, 4])))
                }
            }
            .buttonStyle(.plain)
            .accessibilityLabel(art == nil ? "Draw this year's birthday page" : "Edit this year's birthday drawing")

            if birthdays.isEmpty {
                Text("No birthdays yet.")
                    .font(DayliFont.body())
                    .foregroundStyle(DayliColor.mutedInk)
            } else {
                LazyVGrid(columns: columns, alignment: .leading, spacing: 8) {
                    ForEach(inYearOrder) { birthday in
                        Button { onSelect(birthday) } label: { entry(birthday) }
                            .buttonStyle(.plain)
                    }
                }
            }
        }
        .foregroundStyle(DayliColor.ink)
        .paperCard()
        .onAppear(perform: loadArt)
        .sheet(isPresented: $isDrawing, onDismiss: loadArt) {
            BirthdayArtEditor(notebook: notebook)
        }
    }

    private func entry(_ birthday: Birthday) -> some View {
        let soon = birthday.daysUntilNext(from: .today()) <= Self.upcomingDays
        return HStack(spacing: 6) {
            // A dot as well as bold, so it doesn't rely on weight alone.
            Circle()
                .fill(soon ? DayliColor.burntOrange : .clear)
                .frame(width: 6, height: 6)
            Text("\(birthday.name), \(shortDate(birthday))")
                .font(DayliFont.body(16, weight: soon ? .bold : .regular))
        }
        .accessibilityElement(children: .combine)
        .accessibilityValue(soon ? "Coming up" : "")
    }

    private func shortDate(_ birthday: Birthday) -> String {
        "\(Calendar.current.shortStandaloneMonthSymbols[birthday.month - 1]) \(birthday.day)"
    }

    private func loadArt() {
        let id = AssetIDs.birthdayDrawingID(forNotebook: notebook.id)
        art = drawingStore?.loadThumbnail(AssetIDs.thumbnailID(forDrawing: id))
    }
}
