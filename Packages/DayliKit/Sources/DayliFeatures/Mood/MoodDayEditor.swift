import SwiftUI
import SwiftData
import PencilKit
import DayliCore
import DayliDesignSystem
import DayliDrawing

/// Log one day's mood: pick a mood, color in the shape, add a note.
///
/// Edits go into a draft and are written only on ✓. ✕ discards them. This is
/// the pattern for every view/edit screen (Finances, Thoughts, Vacation):
/// SwiftData autosaves, so never bind fields straight to a model.
struct MoodDayEditor: View {
    @Environment(\.modelContext) private var context
    @Environment(\.drawingStore) private var drawingStore
    @Environment(\.dismiss) private var dismiss

    let day: DayKey
    let notebook: Notebook
    let existing: MoodEntry?
    let moods: [Mood]

    @State private var draft: Draft
    @State private var isDrawingLoaded = false
    @State private var saveError: String?

    struct Draft {
        var moodID: UUID?
        var drawing = PKDrawing()
        var note: String
        var drawingChanged = false
    }

    init(day: DayKey, notebook: Notebook, existing: MoodEntry?, moods: [Mood]) {
        self.day = day
        self.notebook = notebook
        self.existing = existing
        self.moods = moods
        _draft = State(initialValue: Draft(moodID: existing?.moodID, note: existing?.note ?? ""))
    }

    var body: some View {
        NavigationStack {
            VStack(spacing: 16) {
                moodPicker
                // The canvas reads its drawing once, so wait for the file to load.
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
                .background(
                    RoundedRectangle(cornerRadius: 20, style: .continuous).fill(DayliColor.paper)
                )
                .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 20, style: .continuous)
                        .strokeBorder(DayliColor.sand, lineWidth: 1)
                )
                .accessibilityLabel("Drawing area")

                TextField("Add a note", text: $draft.note, axis: .vertical)
                    .font(DayliFont.body())
                    .lineLimit(1...3)
                    .padding(12)
                    .background(RoundedRectangle(cornerRadius: 12).strokeBorder(DayliColor.border))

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
                        .disabled(existing == nil && draft.moodID == nil && draft.drawing.strokes.isEmpty)
                }
            }
        }
    }

    private var moodPicker: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 14) {
                ForEach(moods) { mood in
                    let selected = draft.moodID == mood.id
                    Button {
                        draft.moodID = selected ? nil : mood.id
                    } label: {
                        VStack(spacing: 6) {
                            Swatch(hex: mood.colorHex, size: 44, isSelected: selected)
                            Text(mood.name)
                                .font(DayliFont.caption(14, weight: selected ? .bold : .medium))
                                .foregroundStyle(DayliColor.ink)
                        }
                    }
                    .buttonStyle(.plain)
                    .accessibilityAddTraits(selected ? .isSelected : [])
                }
            }
            .padding(.vertical, 4)
        }
    }

    private func save() {
        // Check before touching any model, so a failed save leaves nothing half-written.
        if draft.drawingChanged && drawingStore == nil {
            saveError = "Drawings can't be saved right now."
            return
        }
        do {
            let entry: MoodEntry
            if let existing {
                entry = existing
            } else {
                entry = MoodEntry(day: day, moodID: nil, notebook: notebook)
                context.insert(entry)
            }
            entry.moodID = draft.moodID
            entry.note = draft.note

            if draft.drawingChanged, let drawingStore {
                if draft.drawing.strokes.isEmpty {
                    drawingStore.delete(drawingID: entry.drawingID, thumbnailID: entry.thumbnailID)
                    entry.drawingID = nil
                    entry.thumbnailID = nil
                } else {
                    let saved = try drawingStore.save(draft.drawing, replacing: (entry.drawingID, entry.thumbnailID))
                    entry.drawingID = saved.drawingID
                    entry.thumbnailID = saved.thumbnailID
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
