import SwiftUI
import PencilKit
import DayliCore
import DayliDesignSystem
import DayliDrawing

/// Draw a tracker's banner on a blank banner-shaped canvas. Works on a draft:
/// ✓ hands the drawing back to the tracker editor (which saves it with the
/// tracker), ✕ discards it.
struct TrackerBannerDrawingSheet: View {
    @Environment(\.drawingStore) private var drawingStore
    @Environment(\.dismiss) private var dismiss

    /// The tracker's name, so the sheet can remind the person to write it.
    let name: String
    /// The tracker being edited, if it exists yet, to load its saved banner.
    let trackerID: UUID?
    /// A drawing already made in this editing session, not saved yet.
    let initial: PKDrawing?
    let onDone: (PKDrawing) -> Void

    @State private var drawing = PKDrawing()
    @State private var isLoaded = false

    var body: some View {
        NavigationStack {
            VStack(spacing: 12) {
                Text(name.isEmpty
                     ? "Draw your banner, and write its title too."
                     : "Draw your banner, and write \u{201C}\(name)\u{201D} on it.")
                    .font(DayliFont.caption())
                    .foregroundStyle(DayliColor.mutedInk)
                    .multilineTextAlignment(.center)
                Group {
                    if isLoaded {
                        DrawingCanvas(initialDrawing: drawing) { drawing = $0 }
                    } else {
                        ProgressView().frame(maxWidth: .infinity, maxHeight: .infinity)
                    }
                }
                .aspectRatio(3, contentMode: .fit)
                .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(DayliColor.paper))
                .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 16, style: .continuous)
                        .strokeBorder(DayliColor.border, style: StrokeStyle(lineWidth: 1.5, dash: [6, 5]))
                )
                .accessibilityLabel("Banner drawing area")
                Spacer(minLength: 0)
            }
            .padding(20)
            .dayliBackground()
            .task {
                guard !isLoaded else { return }
                if let initial {
                    drawing = initial
                } else if let trackerID {
                    let id = AssetIDs.trackerBannerDrawingID(forTracker: trackerID)
                    drawing = drawingStore?.loadDrawing(id) ?? PKDrawing()
                }
                isLoaded = true
            }
            .navigationTitle("Draw a banner")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button { dismiss() } label: { Label("Discard drawing", systemImage: "xmark") }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button {
                        onDone(drawing)
                        dismiss()
                    } label: { Label("Use this banner", systemImage: "checkmark") }
                }
            }
        }
    }
}
