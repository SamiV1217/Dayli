import SwiftUI
import SwiftData
import DayliCore
import DayliDesignSystem

/// A Goals page: a checklist, one `GoalItem` per line. With a `page` and
/// `month` it is a month's Goals page; with neither it is the notebook's
/// Year goals page.
///
/// Reading is the default, and a goal can be ticked off right there. The
/// pencil switches to editing, which works on a draft: ✓ writes it, ✕ drops
/// it. Return starts the next goal.
struct GoalsPageView: View {
    @Environment(\.modelContext) private var context
    @Environment(\.isCurrentPage) private var isCurrentPage

    var page: Page?
    let notebook: Notebook
    var month: MonthKey?

    @State private var isEditing = false
    @State private var draft: [Line] = []
    @State private var saveError: String?
    @FocusState private var focusedLine: UUID?

    /// One goal in the draft. `itemID` is nil for a goal not saved yet.
    struct Line: Identifiable, Equatable {
        let id = UUID()
        var itemID: UUID?
        var text = ""
        var isDone = false
    }

    private var saved: [GoalItem] {
        page.map { notebook.goals(on: $0.id) } ?? notebook.yearGoals
    }

    private var isYear: Bool { month == nil }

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
        .modifier(GoalsHeader(notebook: notebook, month: month, isEditing: isEditing))
        .preference(key: BlocksBackKey.self, value: isCurrentPage && isEditing)
        .toolbar { if isCurrentPage { pageToolbar } }
    }

    // MARK: - Paper

    private var paper: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                if isEditing {
                    ForEach($draft) { $line in
                        editRow($line)
                    }
                } else if saved.isEmpty {
                    Text(isYear ? "No goals for the year yet. Tap the pencil to add one." : "No goals yet. Tap the pencil to add one.")
                        .font(DayliFont.body())
                        .foregroundStyle(DayliColor.mutedInk)
                } else {
                    summary
                    ForEach(saved) { item in
                        readRow(item)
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

    private var summary: some View {
        let done = saved.filter(\.isDone).count
        return Text("\(done) of \(saved.count) done")
            .font(DayliFont.caption())
            .foregroundStyle(DayliColor.mutedInk)
    }

    private func readRow(_ item: GoalItem) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 12) {
            Button {
                toggle(item)
            } label: {
                checkbox(isDone: item.isDone)
            }
            .buttonStyle(.plain)
            .accessibilityLabel(item.title)
            .accessibilityValue(item.isDone ? "Done" : "Not done")
            .accessibilityHint("Double tap to change")
            Text(item.title)
                .font(DayliFont.handwriting(26))
                .foregroundStyle(item.isDone ? DayliColor.mutedInk : DayliColor.ink)
                .strikethrough(item.isDone)
                .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
        }
    }

    private func editRow(_ line: Binding<Line>) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 12) {
            Button {
                line.wrappedValue.isDone.toggle()
            } label: {
                checkbox(isDone: line.wrappedValue.isDone)
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Done")
            .accessibilityValue(line.wrappedValue.isDone ? "On" : "Off")
            TextField(isYear ? "A goal for this year" : "A goal for this month", text: line.text, axis: .vertical)
                .font(DayliFont.handwriting(26))
                .foregroundStyle(DayliColor.ink)
                .focused($focusedLine, equals: line.wrappedValue.id)
                .submitLabel(.next)
                .onChange(of: line.wrappedValue.text) { _, newValue in
                    // A vertical TextField turns Return into a line break;
                    // treat it as "next goal" instead.
                    if newValue.contains("\n") {
                        line.wrappedValue.text = newValue.replacingOccurrences(of: "\n", with: "")
                        addLine(after: line.wrappedValue.id)
                    }
                }
        }
    }

    /// A box with a check mark when done, so state never relies on color.
    private func checkbox(isDone: Bool) -> some View {
        Image(systemName: isDone ? "checkmark.square.fill" : "square")
            .font(.system(size: 26))
            .foregroundStyle(isDone ? DayliColor.teal : DayliColor.ink)
            .frame(width: 44, height: 44)
            .contentShape(Rectangle())
    }

    private func addLine(after id: UUID) {
        guard let index = draft.firstIndex(where: { $0.id == id }) else { return }
        // Return on an empty line doesn't pile up blank goals.
        if draft[index].text.isEmpty { return }
        let new = Line()
        draft.insert(new, at: index + 1)
        focusedLine = new.id
    }

    // MARK: - Toolbar

    @ToolbarContentBuilder
    private var pageToolbar: some ToolbarContent {
        if let month {
            ToolbarItem(placement: .principal) {
                MonthHeaderTitle(text: "Goals", hex: notebook.colorHex(for: month))
            }
        }
        if isEditing {
            ToolbarItem(placement: .cancellationAction) {
                Button(action: discard) { Label("Discard changes", systemImage: "xmark") }
            }
            ToolbarItem(placement: .confirmationAction) {
                Button(action: save) { Label("Save goals", systemImage: "checkmark") }
                    .buttonStyle(.borderedProminent)
                    .tint(DayliColor.teal)
                    .buttonBorderShape(.circle)
            }
        } else {
            ToolbarItem(placement: .primaryAction) {
                Button(action: startEditing) { Label("Edit goals", systemImage: "pencil") }
            }
        }
    }

    // MARK: - Draft

    /// Ticking a goal off while reading is a one-field change, so it saves
    /// at once instead of opening the editor.
    private func toggle(_ item: GoalItem) {
        item.isDone.toggle()
        item.touch()
        do {
            try context.save()
            saveError = nil
        } catch {
            item.isDone.toggle()
            saveError = "Couldn't update that goal. Try again."
        }
    }

    private func startEditing() {
        draft = saved.map { Line(itemID: $0.id, text: $0.title, isDone: $0.isDone) }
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
        let keptIDs = Set(lines.compactMap(\.itemID))
        do {
            // Goals the person cleared or removed become tombstones.
            for item in saved where !keptIDs.contains(item.id) { item.markDeleted() }
            for (position, line) in lines.enumerated() {
                let text = line.text.trimmingCharacters(in: .whitespacesAndNewlines)
                if let id = line.itemID, let item = existing[id] {
                    if item.title != text || item.order != position || item.isDone != line.isDone {
                        item.title = text
                        item.order = position
                        item.isDone = line.isDone
                        item.touch()
                    }
                } else {
                    let item: GoalItem
                    if let page, let month {
                        item = GoalItem(month: month, pageID: page.id, title: text, order: position, notebook: notebook)
                    } else {
                        item = GoalItem(yearGoal: text, order: position, notebook: notebook)
                    }
                    item.isDone = line.isDone
                    context.insert(item)
                }
            }
            try context.save()
            saveError = nil
            isEditing = false
        } catch {
            saveError = "Couldn't save your goals. Try again."
        }
    }
}

/// A month's Goals page paints the month's color; the Year goals page has a
/// plain title and hides Back while editing, so a draft isn't lost.
private struct GoalsHeader: ViewModifier {
    let notebook: Notebook
    let month: MonthKey?
    let isEditing: Bool

    func body(content: Content) -> some View {
        if let month {
            content.monthHeaderBar(hex: notebook.colorHex(for: month))
        } else {
            content
                .navigationTitle("Year goals")
                .backLabel(notebook.title, blocked: isEditing)
        }
    }
}
