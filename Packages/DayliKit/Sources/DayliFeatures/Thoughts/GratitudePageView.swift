import SwiftUI
import SwiftData
import DayliCore
import DayliDesignSystem

/// The month's Gratitude page: a numbered list, one line per entry.
///
/// Reading is the default. The pencil switches to editing, which works on a
/// draft list of lines: ✓ writes it, ✕ drops it. Return starts the next line.
/// Each line is its own `JournalEntry` (kind `.gratitude`, `order` = position).
struct GratitudePageView: View {
    @Environment(\.modelContext) private var context
    @Environment(\.isCurrentPage) private var isCurrentPage

    let page: Page
    let notebook: Notebook
    let month: MonthKey

    @State private var isEditing = false
    @State private var draft: [Line] = []
    @State private var saveError: String?
    @FocusState private var focusedLine: UUID?

    /// One line of the list. `entryID` is nil for a line not saved yet.
    struct Line: Identifiable, Equatable {
        let id = UUID()
        var entryID: UUID?
        var text = ""
    }

    private var saved: [JournalEntry] { notebook.gratitudeItems(for: month) }

    var body: some View {
        VStack(spacing: 12) {
            paper
            if let saveError {
                Label(saveError, systemImage: "exclamationmark.triangle")
                    .font(DayliFont.caption())
                    .foregroundStyle(DayliColor.danger)
            }
        }
        .padding(.horizontal, 16)
        .padding(.bottom, 12)
        .dayliBackground()
        .navigationBarTitleDisplayMode(.inline)
        .monthHeaderBar(hex: notebook.colorHex(for: month))
        .preference(key: BlocksBackKey.self, value: isCurrentPage && isEditing)
        .toolbar { if isCurrentPage { pageToolbar } }
    }

    // MARK: - Paper

    private var paper: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                if isEditing {
                    ForEach(Array(draft.enumerated()), id: \.element.id) { index, line in
                        editRow(number: index + 1, line: line)
                    }
                } else if saved.isEmpty {
                    Text(GratitudePrompts.prompt(for: month) + "\nTap the pencil to start.")
                        .font(DayliFont.body())
                        .foregroundStyle(DayliColor.mutedInk)
                } else {
                    ForEach(Array(saved.enumerated()), id: \.element.id) { index, entry in
                        row(number: index + 1) {
                            Text(entry.plainText)
                                .font(DayliFont.handwriting(26))
                                .foregroundStyle(DayliColor.ink)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                    }
                }
            }
            .padding(EdgeInsets(top: 28, leading: 36, bottom: 28, trailing: 28))
            .frame(maxWidth: .infinity, alignment: .topLeading)
        }
        .background(
            RoundedRectangle(cornerRadius: 22, style: .continuous)
                .fill(Color(hex: notebook.paperHex))
                .shadow(color: DayliColor.sand, radius: 0, x: 0, y: 1)
                .shadow(color: DayliColor.ink.opacity(0.08), radius: 12, x: 0, y: 8)
        )
        .overlay(alignment: .leading) { BinderHoles() }
    }

    private func row<Content: View>(number: Int, @ViewBuilder content: () -> Content) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 12) {
            Text("\(number).")
                .font(DayliFont.handwriting(26))
                .foregroundStyle(DayliColor.mutedInk)
                .frame(minWidth: 36, alignment: .trailing)
                .accessibilityHidden(true)
            content()
            Spacer(minLength: 0)
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel("Item \(number)")
    }

    private func editRow(number: Int, line: Line) -> some View {
        row(number: number) {
            TextField("What are you grateful for?", text: binding(for: line.id), axis: .vertical)
                .font(DayliFont.handwriting(26))
                .foregroundStyle(DayliColor.ink)
                .focused($focusedLine, equals: line.id)
                .submitLabel(.next)
                .onSubmit { addLine(after: line.id) }
        }
    }

    private func binding(for id: UUID) -> Binding<String> {
        Binding(
            get: { draft.first { $0.id == id }?.text ?? "" },
            set: { newValue in
                guard let index = draft.firstIndex(where: { $0.id == id }) else { return }
                // A vertical TextField turns Return into a line break; treat
                // it as "next line" instead.
                if newValue.contains("\n") {
                    draft[index].text = newValue.replacingOccurrences(of: "\n", with: "")
                    addLine(after: id)
                } else {
                    draft[index].text = newValue
                }
            }
        )
    }

    private func addLine(after id: UUID) {
        guard let index = draft.firstIndex(where: { $0.id == id }) else { return }
        // Return on an empty last line doesn't pile up blank lines.
        if draft[index].text.isEmpty { return }
        let new = Line()
        draft.insert(new, at: index + 1)
        focusedLine = new.id
    }

    // MARK: - Toolbar

    @ToolbarContentBuilder
    private var pageToolbar: some ToolbarContent {
        ToolbarItem(placement: .principal) {
            MonthHeaderTitle(text: "Gratitude", hex: notebook.colorHex(for: month))
        }
        if isEditing {
            ToolbarItem(placement: .cancellationAction) {
                Button(action: discard) { Label("Discard changes", systemImage: "xmark") }
            }
            ToolbarItem(placement: .confirmationAction) {
                Button(action: save) { Label("Save gratitude", systemImage: "checkmark") }
                    .buttonStyle(.borderedProminent)
                    .tint(DayliColor.teal)
                    .buttonBorderShape(.circle)
            }
        } else {
            ToolbarItem(placement: .primaryAction) {
                Button(action: startEditing) { Label("Edit gratitude", systemImage: "pencil") }
            }
        }
    }

    // MARK: - Draft

    private func startEditing() {
        draft = saved.map { Line(entryID: $0.id, text: $0.plainText) }
        // Always a blank line at the end, ready to type in.
        let blank = Line()
        draft.append(blank)
        saveError = nil
        isEditing = true
        focusedLine = blank.id
    }

    private func discard() {
        draft = []
        saveError = nil
        isEditing = false
    }

    private func save() {
        let lines = draft.filter { !$0.text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }
        let existing = Dictionary(uniqueKeysWithValues: saved.map { ($0.id, $0) })
        let keptIDs = Set(lines.compactMap(\.entryID))
        do {
            // Lines the person cleared or removed are deleted (as tombstones).
            for entry in saved where !keptIDs.contains(entry.id) { entry.markDeleted() }
            for (position, line) in lines.enumerated() {
                let text = line.text.trimmingCharacters(in: .whitespacesAndNewlines)
                if let id = line.entryID, let entry = existing[id] {
                    if entry.plainText != text || entry.order != position {
                        entry.plainText = text
                        entry.order = position
                        entry.touch()
                    }
                } else {
                    let entry = JournalEntry(kind: .gratitude, month: month, pageID: page.id, notebook: notebook)
                    entry.plainText = text
                    entry.order = position
                    context.insert(entry)
                }
            }
            try context.save()
            saveError = nil
            isEditing = false
        } catch {
            saveError = "Couldn't save your list. Try again."
        }
    }
}
