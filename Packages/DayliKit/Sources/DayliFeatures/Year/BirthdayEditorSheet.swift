import SwiftUI
import SwiftData
import DayliCore
import DayliDesignSystem

/// Add or edit a birthday. Edits a draft; writes on the checkmark.
struct BirthdayEditorSheet: View {
    private struct Draft {
        var name: String
        var month: Int
        var day: Int
        var birthYear: String
        var note: String
    }

    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss

    private let birthday: Birthday?
    @State private var draft: Draft
    @State private var saveFailed = false

    init(birthday: Birthday?, month: Int) {
        self.birthday = birthday
        _draft = State(initialValue: Draft(
            name: birthday?.name ?? "",
            month: birthday?.month ?? month,
            day: birthday?.day ?? 1,
            birthYear: birthday?.birthYear.map(String.init) ?? "",
            note: birthday?.note ?? ""
        ))
    }

    private var trimmedName: String { draft.name.trimmingCharacters(in: .whitespaces) }

    /// Days in the draft's month, counting 29 February.
    private var dayCount: Int { MonthKey(year: 2024, month: draft.month)?.numberOfDays ?? 31 }

    var body: some View {
        NavigationStack {
            Form {
                TextField("Name", text: $draft.name)
                Picker("Month", selection: $draft.month) {
                    ForEach(1...12, id: \.self) { Text(Calendar.current.standaloneMonthSymbols[$0 - 1]).tag($0) }
                }
                Picker("Day", selection: $draft.day) {
                    ForEach(1...dayCount, id: \.self) { Text("\($0)").tag($0) }
                }
                TextField("Birth year (optional)", text: $draft.birthYear)
                    .keyboardType(.numberPad)
                TextField("Gift idea or note", text: $draft.note)

                if birthday != nil {
                    Button("Delete birthday", role: .destructive, action: delete)
                        .foregroundStyle(DayliColor.danger)
                }
                if saveFailed {
                    Label("Couldn't save this birthday. Try again.", systemImage: "exclamationmark.triangle")
                        .foregroundStyle(DayliColor.danger)
                }
            }
            .font(DayliFont.body())
            .scrollContentBackground(.hidden)
            .dayliBackground()
            .onChange(of: draft.month) { draft.day = min(draft.day, dayCount) }
            .navigationTitle(birthday == nil ? "New birthday" : "Edit birthday")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button { dismiss() } label: { Label("Discard changes", systemImage: "xmark") }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button(action: save) { Label("Save birthday", systemImage: "checkmark") }
                        .disabled(trimmedName.isEmpty)
                }
            }
        }
    }

    private func save() {
        let record = birthday ?? Birthday(name: trimmedName, month: draft.month, day: draft.day)
        if birthday == nil { context.insert(record) }
        record.name = trimmedName
        record.month = draft.month
        record.day = draft.day
        record.birthYear = Int(draft.birthYear).flatMap { (1900...DayKey.today().year).contains($0) ? $0 : nil }
        record.note = draft.note
        record.touch()
        finish()
    }

    private func delete() {
        birthday?.markDeleted()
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
