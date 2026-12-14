import SwiftUI
import SwiftData
import DayliCore
import DayliDesignSystem

/// Settings for one month of a notebook: its color and which pages it shows.
/// Edits a draft; ✓ writes it, ✕ drops it.
struct MonthSettingsSheet: View {
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss

    let notebook: Notebook
    let month: MonthKey

    @State private var draft: MonthSettingsDraft

    init(notebook: Notebook, month: MonthKey) {
        self.notebook = notebook
        self.month = month
        _draft = State(initialValue: notebook.monthSettingsDraft(for: month))
    }

    private var shownHex: String { draft.colorHex ?? MonthColors.defaultHex(forMonth: month.month) }

    private var color: Binding<Color> {
        Binding(
            get: { Color(hex: shownHex) },
            set: { draft.colorHex = $0.hexString }
        )
    }

    var body: some View {
        NavigationStack {
            Form {
                Section("Color") {
                    ColorPicker("Month color", selection: color, supportsOpacity: false)
                        .font(DayliFont.body())
                    if draft.colorHex != nil {
                        Button("Use default color") { draft.colorHex = nil }
                            .font(DayliFont.body(16, weight: .semibold))
                            .foregroundStyle(DayliColor.teal)
                    }
                }
                Section {
                    NavigationLink {
                        PageOrderList(notebook: notebook, month: month, draft: $draft)
                    } label: {
                        Text("Page order")
                            .font(DayliFont.body())
                    }
                } footer: {
                    Text("Drag pages to change the order they flip in.")
                }
                Section {
                    ForEach(Notebook.switchablePages, id: \.self) { kind in
                        Toggle(kind.title, isOn: binding(for: kind))
                            .font(DayliFont.body())
                            .tint(DayliColor.teal)
                    }
                } header: {
                    Text("Pages")
                } footer: {
                    Text("Turning a page off hides it. What you logged on it is kept and comes back if you turn it on again. Week pages are added from the plus button.")
                }
            }
            .scrollContentBackground(.hidden)
            .dayliBackground()
            .navigationTitle("\(month.name()) settings")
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

    private func binding(for kind: PageKind) -> Binding<Bool> {
        Binding(
            get: { draft.pages.contains(kind) },
            set: { isOn in
                if isOn { draft.pages.insert(kind) } else { draft.pages.remove(kind) }
            }
        )
    }

    private func save() {
        notebook.applyMonthSettings(draft, for: month, in: context)
        try? context.save()
        dismiss()
    }
}

/// The month's pages in the order they flip in, with drag handles. Edits
/// the settings draft, so nothing changes until ✓ on the settings sheet.
private struct PageOrderList: View {
    let notebook: Notebook
    let month: MonthKey
    @Binding var draft: MonthSettingsDraft

    /// Pages shown now (switched-off ones are hidden), in the draft's order.
    private var rows: [Page] {
        let rank = Dictionary(uniqueKeysWithValues: draft.order.enumerated().map { ($1, $0) })
        return notebook.pages(for: month)
            .filter { $0.kind == .week || $0.kind.map(draft.pages.contains) == true }
            .sorted { (rank[$0.id] ?? Int.max, $0.order) < (rank[$1.id] ?? Int.max, $1.order) }
    }

    var body: some View {
        List {
            ForEach(rows) { page in
                Text(title(for: page))
                    .font(DayliFont.body())
            }
            .onMove { from, to in
                var ids = rows.map(\.id)
                ids.move(fromOffsets: from, toOffset: to)
                draft.order = ids
            }
        }
        .environment(\.editMode, .constant(.active))
        .scrollContentBackground(.hidden)
        .dayliBackground()
        .navigationTitle("Page order")
        .navigationBarTitleDisplayMode(.inline)
    }

    private func title(for page: Page) -> String {
        if let start = page.weekStart {
            return "Week of " + start.date().formatted(.dateTime.month(.wide).day())
        }
        return page.kind?.title ?? "Unsupported page"
    }
}
