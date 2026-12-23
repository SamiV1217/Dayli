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
    /// `.note` on a Week page, `.vacation` on a trip.
    let kind: JournalKind

    @State private var draft: Draft
    @State private var isDrawingLoaded = false
    @State private var saveError: String?

    struct Draft {
        var text: String
        /// Pen-colored writing, used on a trip (see `usesPens`).
        var rich = NSAttributedString()
        var inkHex = DayliColor.inks[0].hex
        var drawing = PKDrawing()
        var drawingChanged = false
        /// A trip entry is written first; the drawing is opt-in.
        var showsDrawing = false
    }

    /// Trip entries are written in pen colors like the Thoughts page, with a
    /// drawing as an extra. Week notes keep the short text field and canvas.
    private var usesPens: Bool { kind == .vacation }

    init(day: DayKey, pageID: UUID, notebook: Notebook, existing: JournalEntry?, kind: JournalKind = .note) {
        self.kind = kind
        self.day = day
        self.pageID = pageID
        self.notebook = notebook
        self.existing = existing
        var draft = Draft(text: existing?.plainText ?? "")
        if kind == .vacation {
            draft.rich = JournalRichText.decode(existing?.richText, fallback: existing?.plainText ?? "")
            draft.showsDrawing = existing?.drawingID != nil
        }
        _draft = State(initialValue: draft)
    }

    var body: some View {
        NavigationStack {
            VStack(spacing: 16) {
                if usesPens {
                    penEditor
                } else {
                    TextField("Write here…", text: $draft.text, axis: .vertical)
                        .font(DayliFont.handwriting(28))
                        .foregroundStyle(DayliColor.ink)
                        .lineLimit(1...4)
                        .padding(12)
                        .background(RoundedRectangle(cornerRadius: 12).fill(DayliColor.paper))
                        .overlay(RoundedRectangle(cornerRadius: 12).strokeBorder(DayliColor.border))
                    drawingArea
                }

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

    /// Writing first, in the Thoughts pens; the drawing opens on request.
    private var penEditor: some View {
        VStack(spacing: 12) {
            JournalTextView(
                text: $draft.rich,
                inkHex: draft.inkHex,
                isEditable: true,
                placeholder: "Write about the day…"
            )
            .padding(EdgeInsets(top: 16, leading: 20, bottom: 16, trailing: 16))
            .frame(maxWidth: .infinity, maxHeight: draft.showsDrawing ? 220 : .infinity)
            .background(RoundedRectangle(cornerRadius: 20, style: .continuous).fill(Color(hex: notebook.paperHex)))
            .overlay(RoundedRectangle(cornerRadius: 20, style: .continuous).strokeBorder(DayliColor.sand, lineWidth: 1))

            InkPicker(inks: DayliColor.inks, selectedHex: $draft.inkHex)

            if draft.showsDrawing {
                drawingArea
            } else {
                Button { draft.showsDrawing = true } label: {
                    Label("Add a drawing", systemImage: "pencil.tip.crop.circle")
                        .font(DayliFont.body(16, weight: .semibold))
                        .frame(maxWidth: .infinity, minHeight: 44)
                }
                .buttonStyle(.dayliSecondary)
            }
        }
    }

    private var drawingArea: some View {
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
    }

    private func save() {
        if draft.drawingChanged && drawingStore == nil {
            saveError = "Drawings can't be saved right now."
            return
        }
        let text = (usesPens ? draft.rich.string : draft.text).trimmingCharacters(in: .whitespacesAndNewlines)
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
                entry = JournalEntry(kind: kind, month: day.monthKey, day: day, pageID: pageID, notebook: notebook)
                context.insert(entry)
            }
            entry.plainText = text
            if usesPens {
                entry.richText = text.isEmpty ? nil : try JournalRichText.encode(draft.rich)
            }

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
