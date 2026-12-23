import SwiftUI
import SwiftData
import PencilKit
import DayliCore
import DayliDesignSystem
import DayliDrawing

/// "Write or draw" for one day of a Week page: a short note in Caveat and a
/// drawing. Works on a draft; ✓ saves, ✕ discards (as `MoodDayEditor`).
struct DayNoteEditor: View {
    @Environment(\.modelContext) private var context
    @Environment(\.drawingStore) private var drawingStore
    @Environment(\.dismiss) private var dismiss

    let day: DayKey
    let pageID: UUID
    let notebook: Notebook
    let existing: JournalEntry?

    @State private var draft: Draft
    @State private var isDrawingLoaded = false
    @State private var saveError: String?

    struct Draft {
        var text: String
        var drawing = PKDrawing()
        var drawingChanged = false
    }

    init(day: DayKey, pageID: UUID, notebook: Notebook, existing: JournalEntry?) {
        self.day = day
        self.pageID = pageID
        self.notebook = notebook
        self.existing = existing
        _draft = State(initialValue: Draft(text: existing?.plainText ?? ""))
    }

    var body: some View {
        NavigationStack {
            VStack(spacing: 16) {
                TextField("Write here…", text: $draft.text, axis: .vertical)
                    .font(DayliFont.handwriting(28))
                    .foregroundStyle(DayliColor.ink)
                    .lineLimit(1...4)
                    .padding(12)
                    .background(RoundedRectangle(cornerRadius: 12).fill(DayliColor.paper))
                    .overlay(RoundedRectangle(cornerRadius: 12).strokeBorder(DayliColor.border))

                Group {
                    if isDrawingLoaded {
                        DrawingCanvas(initialDrawing: draft.drawing) { drawing in
                            draft.drawing = drawing
                            draft.drawingChanged = true
                        }
                    } else {
                        ProgressView().frame(maxWidth: .infinity, maxHeight: .infinity)
                    }
                }
                .background(RoundedRectangle(cornerRadius: 20, style: .continuous).fill(DayliColor.paper))
                .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: 20, style: .continuous).strokeBorder(DayliColor.sand, lineWidth: 1))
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
                guard !isDrawingLoaded else { return }
                draft.drawing = drawingStore?.loadDrawing(existing?.drawingID) ?? PKDrawing()
                isDrawingLoaded = true
            }
            .navigationTitle(day.date().formatted(.dateTime.weekday(.wide).month(.wide).day()))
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
        if draft.drawingChanged && drawingStore == nil {
            saveError = "Drawings can't be saved right now."
            return
        }
        let text = draft.text.trimmingCharacters(in: .whitespacesAndNewlines)
        let drawingEmpty = draft.drawingChanged ? draft.drawing.strokes.isEmpty : existing?.drawingID == nil
        do {
            // Emptied out: remove the note rather than keep a blank one.
            if text.isEmpty && drawingEmpty {
                if let existing {
                    drawingStore?.delete(drawingID: existing.drawingID, thumbnailID: existing.thumbnailID)
                    existing.drawingID = nil
                    existing.markDeleted()
                    try context.save()
                }
                dismiss()
                return
            }

            let entry: JournalEntry
            if let existing {
                entry = existing
            } else {
                entry = JournalEntry(kind: .note, month: day.monthKey, day: day, pageID: pageID, notebook: notebook)
                context.insert(entry)
            }
            entry.plainText = text

            if draft.drawingChanged, let drawingStore {
                if draft.drawing.strokes.isEmpty {
                    drawingStore.delete(drawingID: entry.drawingID, thumbnailID: entry.thumbnailID)
                    entry.drawingID = nil
                } else {
                    let drawingID = entry.drawingID ?? UUID()
                    _ = try drawingStore.save(
                        draft.drawing,
                        replacing: (drawingID, AssetIDs.thumbnailID(forDrawing: drawingID))
                    )
                    entry.drawingID = drawingID
                }
            }

            entry.touch()
            try context.save()
            dismiss()
        } catch {
            saveError = "Couldn't save this day. Try again."
        }
    }
}
