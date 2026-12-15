import SwiftUI
import SwiftData
import DayliCore
import DayliDesignSystem

/// Add or edit a tracker: a name and a named color set. Edits a draft;
/// writes on the checkmark.
struct TrackerEditorSheet: View {
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss

    let notebook: Notebook
    let tracker: Tracker?

    @State private var name: String
    @State private var paletteName: String
    @State private var labels: [String]
    @AppStorage(AppSettings.showColorNumbersKey) private var showNumbers = false
    @State private var saveFailed = false
    @State private var confirmingDelete = false

    init(notebook: Notebook, tracker: Tracker?) {
        self.notebook = notebook
        self.tracker = tracker
        _name = State(initialValue: tracker?.name ?? "")
        _labels = State(initialValue: [tracker?.level1Label ?? "", tracker?.level2Label ?? "", tracker?.level3Label ?? ""])
        let current = tracker.flatMap { TrackerPalette.named(for: $0.levelColorHexes) }
        _paletteName = State(initialValue: (current ?? TrackerPalette.all[0]).name)
    }

    private var trimmedName: String { name.trimmingCharacters(in: .whitespaces) }

    var body: some View {
        NavigationStack {
            Form {
                TextField("Name, like Water or Reading", text: $name)
                Section("Colors") {
                    ForEach(TrackerPalette.all) { palette in
                        Button {
                            paletteName = palette.name
                        } label: {
                            HStack(spacing: 12) {
                                HStack(spacing: 4) {
                                    ForEach(palette.hexes, id: \.self) { hex in
                                        Circle()
                                            .fill(Color(hex: hex))
                                            .overlay(Circle().strokeBorder(DayliColor.sand))
                                            .frame(width: 26, height: 26)
                                    }
                                }
                                Text(palette.name).foregroundStyle(DayliColor.ink)
                                Spacer()
                                if palette.name == paletteName {
                                    Image(systemName: "checkmark").foregroundStyle(DayliColor.teal)
                                }
                            }
                        }
                        .accessibilityAddTraits(palette.name == paletteName ? .isSelected : [])
                    }
                }
                Section("Key") {
                    ForEach(0..<3, id: \.self) { index in
                        HStack(spacing: 12) {
                            RoundedRectangle(cornerRadius: 4, style: .continuous)
                                .fill(Color(hex: chosenHexes[index]))
                                .overlay(RoundedRectangle(cornerRadius: 4, style: .continuous).strokeBorder(DayliColor.sand, lineWidth: 0.5))
                                .overlay {
                                    if showNumbers {
                                        Text("\(index + 1)")
                                            .font(DayliFont.caption(10))
                                            .foregroundStyle(index == 2 ? DayliColor.creamLight : DayliColor.ink)
                                    }
                                }
                                .frame(width: 34, height: 25)
                                .accessibilityHidden(true)
                            TextField("Level \(index + 1)", text: $labels[index])
                        }
                    }
                }
                if tracker != nil {
                    Button("Delete tracker", role: .destructive) { confirmingDelete = true }
                        .foregroundStyle(DayliColor.danger)
                }
                if saveFailed {
                    Label("Couldn't save this tracker. Try again.", systemImage: "exclamationmark.triangle")
                        .foregroundStyle(DayliColor.danger)
                }
            }
            .font(DayliFont.body())
            .scrollContentBackground(.hidden)
            .dayliBackground()
            .navigationTitle(tracker == nil ? "New tracker" : "Edit tracker")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button { dismiss() } label: { Label("Discard changes", systemImage: "xmark") }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button(action: save) { Label("Save tracker", systemImage: "checkmark") }
                        .disabled(trimmedName.isEmpty)
                }
            }
            .confirmationDialog("Delete this tracker and everything logged on it?", isPresented: $confirmingDelete, titleVisibility: .visible) {
                Button("Delete tracker", role: .destructive, action: delete)
            }
        }
    }

    private var chosenHexes: [String] {
        (TrackerPalette.all.first { $0.name == paletteName } ?? TrackerPalette.all[0]).hexes
    }

    private func save() {
        if let tracker {
            tracker.name = trimmedName
            tracker.levelColorHexes = chosenHexes
            tracker.setKeyLabels(labels)
            tracker.touch()
        } else {
            let order = (notebook.activeTrackers.last?.order ?? -1) + 1
            let created = Tracker(name: trimmedName, levelColorHexes: chosenHexes, order: order, notebook: notebook)
            created.setKeyLabels(labels)
            context.insert(created)
        }
        finish()
    }

    private func delete() {
        guard let tracker else { return }
        tracker.markDeleted()
        (tracker.entries ?? []).forEach { $0.markDeleted() }
        finish()
    }

    private func finish() {
        do {
            try context.save()
            dismiss()
        } catch {
            saveFailed = true
        }
    }
}
