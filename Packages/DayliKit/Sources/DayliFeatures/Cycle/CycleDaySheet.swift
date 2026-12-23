import SwiftUI
import SwiftData
import DayliCore
import DayliDesignSystem

/// One day on the cycle page: pick a flow (or none) and add a note. Edits a
/// draft; writes on the checkmark, drops on the cross.
struct CycleDaySheet: View {
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @AppStorage(AppSettings.showColorNumbersKey) private var showNumbers = false

    let notebook: Notebook
    let day: DayKey

    @State private var flow: CycleFlow?
    @State private var note: String
    @State private var saveFailed = false

    init(notebook: Notebook, day: DayKey) {
        self.notebook = notebook
        self.day = day
        let existing = notebook.cycleDay(on: day)
        _flow = State(initialValue: existing?.flow)
        _note = State(initialValue: existing?.note ?? "")
    }

    var body: some View {
        NavigationStack {
            Form {
                Section("Flow") {
                    flowRow(nil)
                    ForEach(CycleFlow.allCases, id: \.self) { flowRow($0) }
                }
                Section("Note") {
                    TextField("How are you feeling?", text: $note, axis: .vertical)
                        .lineLimit(3...6)
                        .font(DayliFont.handwriting(22))
                }
                if saveFailed {
                    Label("Couldn't save this day. Try again.", systemImage: "exclamationmark.triangle")
                        .foregroundStyle(DayliColor.danger)
                }
            }
            .font(DayliFont.body())
            .scrollContentBackground(.hidden)
            .dayliBackground()
            .navigationTitle(day.date().formatted(.dateTime.weekday(.wide).month(.abbreviated).day()))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button { dismiss() } label: { Label("Discard changes", systemImage: "xmark") }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button(action: save) { Label("Save day", systemImage: "checkmark") }
                }
            }
        }
        .presentationDetents([.medium, .large])
    }

    private func flowRow(_ option: CycleFlow?) -> some View {
        let isSelected = flow == option
        return Button { flow = option } label: {
            HStack(spacing: 12) {
                RoundedRectangle(cornerRadius: 4, style: .continuous)
                    .fill(option.map(CycleColors.color(for:)) ?? DayliColor.paper)
                    .overlay(RoundedRectangle(cornerRadius: 4, style: .continuous).strokeBorder(DayliColor.border, lineWidth: 0.75))
                    .overlay {
                        if showNumbers, let option {
                            Text("\(option.strength)")
                                .font(DayliFont.caption(10))
                                .foregroundStyle(CycleColors.text(on: option))
                        }
                    }
                    .frame(width: 34, height: 25)
                Text(option?.title ?? "Not logged").foregroundStyle(DayliColor.ink)
                Spacer()
                if isSelected { Image(systemName: "checkmark").foregroundStyle(DayliColor.teal) }
            }
        }
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }

    private func save() {
        notebook.setCycle(flow, note: note.trimmingCharacters(in: .whitespacesAndNewlines), on: day, in: context)
        do {
            try context.save()
            dismiss()
        } catch {
            saveFailed = true
        }
    }
}
