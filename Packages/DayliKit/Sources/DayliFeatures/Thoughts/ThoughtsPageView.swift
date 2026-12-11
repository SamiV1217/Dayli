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

    @State private var isEditing = false
    @State private var draft = Draft()
    @State private var saveError: String?

    /// The inks offered while writing: every writing ink, not the drawing ones.
    static let inks = Array(DayliColor.inks.prefix(5))

    struct Draft {
        var text = NSAttributedString()
        var inkHex = ThoughtsPageView.inks[0].hex
    }

    private var entry: JournalEntry? { notebook.thoughtsEntry(for: month) }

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
                InkPicker(inks: Self.inks, selectedHex: $draft.inkHex)
            }
        }
        .padding(.horizontal, 16)
        .padding(.bottom, 12)
        .dayliBackground()
        .navigationBarTitleDisplayMode(.inline)
        .navigationBarBackButtonHidden(isEditing)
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
                Text("Nothing written yet. Tap the pencil to start.")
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

    @ToolbarContentBuilder
    private var toolbar: some ToolbarContent {
        ToolbarItem(placement: .principal) {
            PageTitle("Thoughts", size: 30)
        }
        if isEditing {
            ToolbarItem(placement: .cancellationAction) {
                Button(action: discard) { Label("Discard changes", systemImage: "xmark") }
            }
            ToolbarItem(placement: .confirmationAction) {
                Button(action: save) {
                    Label("Save thoughts", systemImage: "checkmark")
                }
                .buttonStyle(.borderedProminent)
                .tint(DayliColor.teal)
                .buttonBorderShape(.circle)
            }
        } else {
            ToolbarItem(placement: .primaryAction) {
                Button(action: startEditing) { Label("Edit thoughts", systemImage: "pencil") }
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
                target = JournalEntry(kind: .thoughts, month: month, pageID: page.id, notebook: notebook)
                context.insert(target)
            }
            target.richText = data
            target.plainText = plain
            target.touch()
            try context.save()
            saveError = nil
            isEditing = false
        } catch {
            saveError = "Couldn't save your thoughts. Try again."
        }
    }
}

/// The ink strip shown while writing: an ink-colored capsule of swatches.
private struct InkPicker: View {
    let inks: [(name: String, hex: String)]
    @Binding var selectedHex: String

    var body: some View {
        HStack(spacing: 4) {
            ForEach(inks.indices, id: \.self) { index in
                let ink = inks[index]
                let selected = ink.hex == selectedHex
                Button {
                    selectedHex = ink.hex
                } label: {
                    Circle()
                        // Dark ink would vanish on the dark strip, so its
                        // swatch is drawn light, as in the design.
                        .fill(ink.hex == DayliColor.inks[0].hex ? DayliColor.creamLight : Color(hex: ink.hex))
                        .overlay(
                            Circle().strokeBorder(
                                selected ? DayliColor.orange : DayliColor.creamLight.opacity(0.6),
                                lineWidth: selected ? 3 : 2
                            )
                        )
                        .frame(width: 28, height: 28)
                        .frame(width: 44, height: 44)
                }
                .buttonStyle(.plain)
                .accessibilityLabel(ink.name)
                .accessibilityAddTraits(selected ? .isSelected : [])
            }
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 8)
        .background(Capsule().fill(DayliColor.ink))
        .accessibilityElement(children: .contain)
        .accessibilityLabel("Text color")
    }
}

/// The notebook's punched holes down the left edge of the paper.
private struct BinderHoles: View {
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
