import SwiftUI
import PencilKit
import DayliCore
import DayliDesignSystem
import DayliDrawing

/// Draw a year's birthday art. Works on a draft; ✓ saves, ✕ discards.
struct BirthdayArtEditor: View {
    @Environment(\.drawingStore) private var drawingStore
    @Environment(\.dismiss) private var dismiss

    let notebook: Notebook

    @State private var drawing = PKDrawing()
    @State private var isLoaded = false
    @State private var isChanged = false
    @State private var saveError: String?

    private var drawingID: UUID { AssetIDs.birthdayDrawingID(forNotebook: notebook.id) }
    private var thumbnailID: UUID { AssetIDs.thumbnailID(forDrawing: drawingID) }

    var body: some View {
        NavigationStack {
            VStack(spacing: 12) {
                Group {
                    if isLoaded {
                        DrawingCanvas(initialDrawing: drawing) {
                            drawing = $0
                            isChanged = true
                        }
                    } else {
                        ProgressView().frame(maxWidth: .infinity, maxHeight: .infinity)
                    }
                }
                .background(RoundedRectangle(cornerRadius: 20, style: .continuous).fill(DayliColor.paper))
                .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
                .accessibilityLabel("Drawing area")

                if let saveError {
                    Label(saveError, systemImage: "exclamationmark.triangle")
                        .font(DayliFont.caption())
                        .foregroundStyle(DayliColor.danger)
                }
            }
            .padding(20)
            .dayliBackground()
            .task {
                guard !isLoaded else { return }
                drawing = drawingStore?.loadDrawing(drawingID) ?? PKDrawing()
                isLoaded = true
            }
            .navigationTitle("\(notebook.title) birthdays")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button { dismiss() } label: { Label("Discard", systemImage: "xmark") }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button(action: save) { Label("Save", systemImage: "checkmark") }
                }
            }
        }
    }

    private func save() {
        guard isChanged else { dismiss(); return }
        guard let drawingStore else {
            saveError = "Drawings can't be saved right now."
            return
        }
        do {
            if drawing.strokes.isEmpty {
                drawingStore.delete(drawingID: drawingID, thumbnailID: thumbnailID)
            } else {
                _ = try drawingStore.save(drawing, replacing: (drawingID, thumbnailID),
                                          thumbnailSize: CGSize(width: 600, height: 360))
            }
            dismiss()
        } catch {
            saveError = "Couldn't save this drawing. Try again."
        }
    }
}
