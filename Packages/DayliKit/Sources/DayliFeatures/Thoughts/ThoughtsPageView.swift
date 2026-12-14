import SwiftUI
import SwiftData
import DayliCore
import DayliDesignSystem

/// The month's Thoughts page: free writing in Caveat, each line in the ink it
/// was written in.
///
/// Reading is the default. The pencil switches to editing, which works on a
/// draft: ✓ writes it, ✕ drops it (see `MoodDayEditor` for the pattern).
struct ThoughtsPageView: View {
    @Environment(\.modelContext) private var context

    let page: Page
    let notebook: Notebook
    let month: MonthKey
    /// Thoughts and Gratitude are the same page with a different kind.
    var kind: JournalKind = .thoughts

    @State private var isEditing = false
    @State private var draft = Draft()
    @State private var saveError: String?

    struct Draft {
        var text = NSAttributedString()
        var inkHex = DayliColor.inks[0].hex
    }

    private var title: String { kind == .gratitude ? "Gratitude" : "Thoughts" }

    private var entry: JournalEntry? {
        kind == .gratitude ? notebook.gratitudeEntry(for: month) : notebook.thoughtsEntry(for: month)
    }

    private var savedText: NSAttributedString {
        guard let entry else { return NSAttributedString() }
        return JournalRichText.decode(entry.richText, fallback: entry.plainText)
    }

    var body: some View {
        VStack(spacing: 12) {
            paper
            if let saveError {
                Label(saveError, systemImage: "exclamationmark.triangle")
                    .font(DayliFont.caption())
                    .foregroundStyle(DayliColor.danger)
            }
            if isEditing {
                InkPicker(inks: DayliColor.inks, selectedHex: $draft.inkHex)
            }
        }
        .padding(.horizontal, 16)
        .padding(.bottom, 12)
        .dayliBackground()
        .navigationBarTitleDisplayMode(.inline)
        .monthHeaderBar(hex: notebook.colorHex(for: month))
        .preference(key: BlocksBackKey.self, value: isCurrentPage && isEditing)
        .toolbar { toolbar }
    }

    private var paper: some View {
        let showsEmptyMessage = !isEditing && savedText.length == 0
        return ZStack(alignment: .topLeading) {
            JournalTextView(
                text: isEditing ? $draft.text : .constant(savedText),
                inkHex: draft.inkHex,
                isEditable: isEditing
            )
            .accessibilityHidden(showsEmptyMessage)
            if showsEmptyMessage {
                Text(kind == .gratitude ? GratitudePrompts.prompt(for: month) : "Nothing written yet. Tap the pencil to start.")
                    .font(DayliFont.body())
                    .foregroundStyle(DayliColor.mutedInk)
            }
        }
        .padding(EdgeInsets(top: 28, leading: 36, bottom: 28, trailing: 28))
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .background(
            RoundedRectangle(cornerRadius: 22, style: .continuous)
                .fill(Color(hex: notebook.paperHex))
                .shadow(color: DayliColor.sand, radius: 0, x: 0, y: 1)
                .shadow(color: DayliColor.ink.opacity(0.08), radius: 12, x: 0, y: 8)
        )
        .overlay(alignment: .leading) { BinderHoles() }
    }

    @Environment(\.isCurrentPage) private var isCurrentPage

    @ToolbarContentBuilder
    private var toolbar: some ToolbarContent {
        if isCurrentPage { pageToolbar }
    }

    @ToolbarContentBuilder
    private var pageToolbar: some ToolbarContent {
        ToolbarItem(placement: .principal) {
            MonthHeaderTitle(text: title, hex: notebook.colorHex(for: month))
        }
        if isEditing {
            ToolbarItem(placement: .cancellationAction) {
                Button(action: discard) { Label("Discard changes", systemImage: "xmark") }
            }
            ToolbarItem(placement: .confirmationAction) {
                Button(action: save) {
                    Label("Save \(title.lowercased())", systemImage: "checkmark")
                }
                .buttonStyle(.borderedProminent)
                .tint(DayliColor.teal)
                .buttonBorderShape(.circle)
            }
        } else {
            ToolbarItem(placement: .primaryAction) {
                Button(action: startEditing) { Label("Edit \(title.lowercased())", systemImage: "pencil") }
            }
        }
    }

    private func startEditing() {
        draft = Draft(text: savedText, inkHex: draft.inkHex)
        saveError = nil
        isEditing = true
    }

    private func discard() {
        draft.text = NSAttributedString()
        saveError = nil
        isEditing = false
    }

    private func save() {
        let plain = draft.text.string
        // Nothing written and nothing to change: leave no empty record behind.
        if entry == nil && plain.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            isEditing = false
            return
        }
        do {
            let data = try JournalRichText.encode(draft.text)
            let target: JournalEntry
            if let entry {
                target = entry
            } else {
                target = JournalEntry(kind: kind, month: month, pageID: page.id, notebook: notebook)
                context.insert(target)
            }
            target.richText = data
            target.plainText = plain
            target.touch()
            try context.save()
            saveError = nil
            isEditing = false
        } catch {
            saveError = "Couldn't save your \(title.lowercased()). Try again."
        }
    }
}

/// The ink strip shown while writing: an ink-colored capsule of swatches.
struct InkPicker: View {
    let inks: [(name: String, hex: String)]
    @Binding var selectedHex: String

    var body: some View {
        // Scrolls only on screens too narrow for every pen.
        ViewThatFits(in: .horizontal) {
            swatches
            ScrollView(.horizontal, showsIndicators: false) { swatches }
        }
        .background(Capsule().fill(DayliColor.ink))
        .clipShape(Capsule())
        .accessibilityElement(children: .contain)
        .accessibilityLabel("Text color")
    }

    private var swatches: some View {
        HStack(spacing: 2) {
            ForEach(inks.indices, id: \.self) { index in
                let ink = inks[index]
                let selected = ink.hex == selectedHex
                Button {
                    selectedHex = ink.hex
                } label: {
                    // The selected pen grows a separate outer ring and a
                    // check, so it doesn't rely on a color that a pen might
                    // share. The thin ring keeps dark pens visible.
                    Circle()
                        .fill(Color(hex: ink.hex))
                        .overlay(Circle().strokeBorder(DayliColor.creamLight.opacity(0.6), lineWidth: 1.5))
                        .overlay {
                            if selected {
                                Image(systemName: "checkmark")
                                    .font(.system(size: 14, weight: .bold))
                                    .foregroundStyle(.white)
                            }
                        }
                        .frame(width: 28, height: 28)
                        .frame(width: 44, height: 44)
                        .overlay {
                            if selected {
                                Circle()
                                    .strokeBorder(DayliColor.creamLight, lineWidth: 3)
                                    .frame(width: 40, height: 40)
                            }
                        }
                    // The whole 44pt square takes taps, not just the dot.
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(ink.name)
                .accessibilityAddTraits(selected ? .isSelected : [])
            }
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 8)
    }
}

/// The notebook's punched holes down the left edge of the paper.
struct BinderHoles: View {
    var body: some View {
        VStack(spacing: 166) {
            ForEach(0..<3, id: \.self) { _ in
                UnevenRoundedRectangle(bottomTrailingRadius: 17, topTrailingRadius: 17)
                    .fill(DayliColor.background)
                    .frame(width: 16, height: 34)
            }
        }
        .padding(.top, 96)
        .frame(maxHeight: .infinity, alignment: .top)
        .clipped()
        .accessibilityHidden(true)
    }
}
