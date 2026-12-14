import SwiftUI
import SwiftData
import DayliCore
import DayliDesignSystem

/// Write or edit one gratitude entry.
///
/// Edits go into a draft and are written only on ✓. ✕ discards them (see
/// `MoodDayEditor` for the pattern). A new entry picks its day here; an
/// existing one keeps the day it was written on.
struct GratitudeEntryEditor: View {
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss

    let page: Page
    let notebook: Notebook
    let month: MonthKey
    let existing: JournalEntry?
    let day: DayKey
    let prompt: String?

    @State private var draft: Draft
    @State private var saveError: String?
    @State private var confirmingDelete = false
    @FocusState private var isFocused: Bool

    struct Draft {
        var text: String
        var date: Date
    }

    init(page: Page, notebook: Notebook, month: MonthKey, existing: JournalEntry?, day: DayKey, prompt: String?) {
        self.page = page
        self.notebook = notebook
        self.month = month
        self.existing = existing
        self.day = day
        self.prompt = prompt
        _draft = State(initialValue: Draft(text: existing?.plainText ?? "", date: day.date()))
    }

    private var trimmedText: String {
        draft.text.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private var dayRange: ClosedRange<Date> {
        month.firstDay.date()...(month.days.last ?? month.firstDay).date()
    }

    var body: some View {
        NavigationStack {
            VStack(alignment: .leading, spacing: 16) {
                if let prompt {
                    Text(prompt)
                        .font(DayliFont.handwriting(26, weight: .semibold))
                        .foregroundStyle(DayliColor.mutedInk)
                        .fixedSize(horizontal: false, vertical: true)
                }

                TextField("I'm grateful for…", text: $draft.text, axis: .vertical)
                    .font(DayliFont.handwriting(30, weight: .semibold))
                    .foregroundStyle(DayliColor.ink)
                    .lineLimit(3...12)
                    .focused($isFocused)
                    .padding(16)
                    .frame(maxWidth: .infinity, alignment: .topLeading)
                    .background(
                        RoundedRectangle(cornerRadius: 20, style: .continuous).fill(DayliColor.paper)
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: 20, style: .continuous)
                            .strokeBorder(DayliColor.sand, lineWidth: 1)
                    )

                if existing == nil {
                    DatePicker("Day", selection: $draft.date, in: dayRange, displayedComponents: .date)
                        .font(DayliFont.body(16, weight: .semibold))
                        .foregroundStyle(DayliColor.ink)
                }

                if let saveError {
                    Label(saveError, systemImage: "exclamationmark.triangle")
                        .font(DayliFont.caption())
                        .foregroundStyle(DayliColor.danger)
                }

                Spacer(minLength: 0)

                if existing != nil {
                    Button { confirmingDelete = true } label: {
                        Label("Delete entry", systemImage: "trash")
                            .font(DayliFont.button())
                            .foregroundStyle(DayliColor.danger)
                            .frame(maxWidth: .infinity, minHeight: 48)
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(20)
            .dayliBackground()
            .navigationTitle(
                (existing == nil ? DayKey(draft.date) : day)
                    .date().formatted(.dateTime.weekday(.wide).month(.wide).day())
            )
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button { dismiss() } label: { Label("Discard", systemImage: "xmark") }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button(action: save) { Label("Save", systemImage: "checkmark") }
                        .disabled(trimmedText.isEmpty)
                }
            }
            .confirmationDialog("Delete this entry?", isPresented: $confirmingDelete, titleVisibility: .visible) {
                Button("Delete entry", role: .destructive, action: delete)
                Button("Keep entry", role: .cancel) {}
            }
            .task { isFocused = true }
        }
    }

    private func save() {
        guard !trimmedText.isEmpty else { return }
        do {
            let entry: JournalEntry
            if let existing {
                entry = existing
            } else {
                entry = JournalEntry(
                    kind: .gratitude,
                    month: month,
                    day: DayKey(draft.date),
                    pageID: page.id,
                    notebook: notebook
                )
                context.insert(entry)
            }
            entry.plainText = trimmedText
            entry.touch()
            try context.save()
            dismiss()
        } catch {
            saveError = "Couldn't save this entry. Try again."
        }
    }

    private func delete() {
        // Soft delete, so the deletion can sync.
        existing?.markDeleted()
        do {
            try context.save()
            dismiss()
        } catch {
            saveError = "Couldn't delete this entry. Try again."
        }
    }
}
