import SwiftUI
import SwiftData
import DayliCore
import DayliDesignSystem

/// New bill / Edit bill (designs: BillNew, BillEdit, BillScope).
///
/// Bills are set up once, outside notebooks. Saving an edit asks how far the
/// change reaches ("This month and later" or "All months") before applying.
struct BillEditorSheet: View {
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss

    /// Nil for a new bill.
    let bill: RecurringBill?
    /// The month the person is looking at; new bills start here.
    let month: MonthKey
    let notebook: Notebook
    /// Called after a successful save.
    var onSaved: () -> Void = {}

    @State private var draft: BillDraft
    @State private var original: BillDraft
    @State private var isAskingScope = false
    @State private var error: String?

    init(bill: RecurringBill?, month: MonthKey, notebook: Notebook, onSaved: @escaping () -> Void = {}) {
        self.bill = bill
        self.month = month
        self.notebook = notebook
        self.onSaved = onSaved
        let initial = BillDraft(bill: bill, month: month)
        _draft = State(initialValue: initial)
        _original = State(initialValue: initial)
    }

    private var monthName: String { month.name() }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    details
                    repeats
                    Text("Next due: \(nextDueText)")
                        .font(DayliFont.body(16, weight: .semibold))
                        .foregroundStyle(DayliColor.ink)
                    Text(draft.choice == .oneTime
                         ? "A one-time bill stays in \(monthName) only. It isn't copied into other months."
                         : "Bills are set up once and carry into every notebook, including next year.")
                        .font(DayliFont.caption())
                        .foregroundStyle(DayliColor.mutedInk)

                    if let bill, bill.endMonth == nil, draft.choice != .oneTime {
                        Button("Stop this bill after \(monthName)", role: .destructive) { stop(bill) }
                            .font(DayliFont.button())
                            .foregroundStyle(DayliColor.danger)
                    }
                    if let error {
                        Label(error, systemImage: "exclamationmark.triangle")
                            .font(DayliFont.caption())
                            .foregroundStyle(DayliColor.danger)
                    }
                }
                .padding(20)
            }
            .dayliBackground()
            .navigationTitle(bill == nil ? "New bill" : "Edit bill")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button { dismiss() } label: { Label("Discard changes", systemImage: "xmark") }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button(action: save) { Label(bill == nil ? "Add bill" : "Save bill", systemImage: "checkmark") }
                        .disabled(!draft.isValid)
                }
            }
            .sheet(isPresented: $isAskingScope) {
                BillScopeSheet(changeSummary: changeSummary, month: month) { scope in
                    apply(scope: scope)
                }
                .presentationDetents([.medium])
            }
        }
    }

    // MARK: Sections

    private var details: some View {
        VStack(spacing: 12) {
            LabeledField(label: "Name") {
                TextField("Rent", text: $draft.title)
            }
            LabeledField(label: "Cost") {
                TextField("0.00", text: $draft.cost)
                    .keyboardType(.decimalPad)
            }
        }
        .paperCard(padding: 16)
        .accessibilityElement(children: .contain)
        .accessibilityLabel("Bill details")
    }

    private var repeats: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Repeats")
                .font(DayliFont.body(17, weight: .bold))
                .foregroundStyle(DayliColor.ink)

            RepeatOption(title: "One time", detail: "Only in \(monthName). It won't carry into other months.",
                         isSelected: draft.choice == .oneTime) { draft.choice = .oneTime }
            RepeatOption(title: "Every month", detail: "Rent, phone, subscriptions.",
                         isSelected: draft.choice == .monthly) { draft.choice = .monthly }
            RepeatOption(title: "Every few months", detail: "Pick how many months between bills.",
                         isSelected: draft.choice == .everyFew) { draft.choice = .everyFew }
            if draft.choice == .everyFew {
                HStack(spacing: 16) {
                    Button { draft.everyN = max(2, draft.everyN - 1) } label: { Image(systemName: "minus") }
                        .accessibilityLabel("Fewer months between bills")
                    Text(draft.everyN == 12 ? "Every 12 months (yearly)" : "Every \(draft.everyN) months")
                        .font(DayliFont.body(16, weight: .semibold))
                        .frame(minWidth: 200)
                    Button { draft.everyN = min(24, draft.everyN + 1) } label: { Image(systemName: "plus") }
                        .accessibilityLabel("More months between bills")
                }
                .buttonStyle(.dayliSecondary)
                .padding(.leading, 32)
            }
            RepeatOption(title: "Specific months", detail: "Pick the months it is due. Yearly bills are every 12 months.",
                         isSelected: draft.choice == .specific) { draft.choice = .specific }
            if draft.choice == .specific {
                MonthChips(selection: $draft.months)
                    .padding(.leading, 32)
            }
        }
        .paperCard(padding: 16)
    }

    // MARK: Logic

    /// Where the schedule counts from: this month for a new bill; for an
    /// edit, the bill's own start, unless the schedule changed, in which case
    /// the new schedule counts from this month (one-time bills pin here too).
    private var scheduleStart: MonthKey {
        guard let bill, let start = bill.startMonth else { return month }
        if draft.recurrence == original.recurrence { return start }
        return (month > start || draft.choice == .oneTime) ? month : start
    }

    private var nextDueText: String {
        let end = draft.recurrence == original.recurrence ? bill?.endMonth : nil
        guard let next = draft.recurrence.nextDue(onOrAfter: month, startingFrom: scheduleStart, endingAt: end) else {
            return "not again"
        }
        return next.year == month.year ? next.name() : "\(next.name()) \(next.year)"
    }

    private var changeSummary: String {
        var parts: [String] = []
        if draft.trimmedTitle != original.trimmedTitle { parts.append("the name") }
        if draft.costCents != original.costCents { parts.append("the cost") }
        if draft.recurrence != original.recurrence { parts.append("when this bill repeats") }
        return "You changed " + ListFormatter.localizedString(byJoining: parts) + "."
    }

    private func save() {
        guard let cost = MoneyText.parse(draft.cost) else {
            error = "Enter a cost, like 44.38."
            return
        }
        if bill != nil {
            guard draft.hasChanges(from: original) else { dismiss(); return }
            isAskingScope = true
        } else {
            let newBill = RecurringBill(title: draft.trimmedTitle, amount: cost, recurrence: draft.recurrence, start: month)
            context.insert(newBill)
            BillCarryForward.addDueBills(for: month, in: notebook, context: context)
            finish()
        }
    }

    private func apply(scope: BillChangeScope) {
        guard let bill, let cost = MoneyText.parse(draft.cost) else { return }
        var changes = BillEditor.Changes()
        if draft.trimmedTitle != original.trimmedTitle { changes.title = draft.trimmedTitle }
        if draft.costCents != original.costCents { changes.amount = cost }
        if draft.recurrence != original.recurrence {
            changes.recurrence = draft.recurrence
            changes.scheduleStart = scheduleStart
        }
        BillEditor.apply(changes, to: bill, scope: scope, today: month, context: context)
        BillCarryForward.addDueBills(for: month, in: notebook, context: context)
        finish()
    }

    private func stop(_ bill: RecurringBill) {
        BillEditor.stop(bill, after: month, context: context)
        finish()
    }

    private func finish() {
        do {
            try context.save()
            onSaved()
            dismiss()
        } catch {
            self.error = "Couldn't save this bill. Try again."
        }
    }
}

/// The editable copy of a bill.
struct BillDraft: Equatable {
    enum Choice: Hashable { case oneTime, monthly, everyFew, specific }

    var title: String
    var cost: String
    var choice: Choice
    var everyN: Int
    var months: Set<Int>

    init(bill: RecurringBill?, month: MonthKey) {
        title = bill?.title ?? ""
        cost = bill.map { MoneyText.editable($0.amountCents) } ?? ""
        everyN = 2
        months = [month.month]
        switch bill?.recurrence ?? .monthly {
        case .oneTime: choice = .oneTime
        case .monthly, .everyNMonths(1): choice = .monthly
        case .everyNMonths(let n): choice = .everyFew; everyN = n
        case .specificMonths(let list): choice = .specific; months = Set(list)
        }
    }

    var recurrence: BillRecurrence {
        switch choice {
        case .oneTime: .oneTime
        case .monthly: .monthly
        case .everyFew: .everyNMonths(everyN)
        case .specific: .specificMonths(months.sorted())
        }
    }

    var trimmedTitle: String { title.trimmingCharacters(in: .whitespaces) }
    var costCents: Int? { MoneyText.parse(cost)?.cents }

    func hasChanges(from other: BillDraft) -> Bool {
        trimmedTitle != other.trimmedTitle || costCents != other.costCents || recurrence != other.recurrence
    }

    var isValid: Bool {
        !trimmedTitle.isEmpty && costCents != nil && (choice != .specific || !months.isEmpty)
    }
}

/// "Apply this change to…" (design: BillScope).
struct BillScopeSheet: View {
    @Environment(\.dismiss) private var dismiss
    let changeSummary: String
    let month: MonthKey
    let onApply: (BillChangeScope) -> Void

    @State private var allMonths = false

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("Apply this change to…")
                .font(DayliFont.body(20, weight: .bold))
                .foregroundStyle(DayliColor.ink)
            Text(changeSummary)
                .font(DayliFont.body(16))
                .foregroundStyle(DayliColor.mutedInk)

            VStack(spacing: 10) {
                RepeatOption(title: "This month and later",
                             detail: "\(month.name()) and every month after. Earlier months stay as they are.",
                             isSelected: !allMonths) { allMonths = false }
                RepeatOption(title: "All months",
                             detail: "Every month this bill appears in, past and future.",
                             isSelected: allMonths) { allMonths = true }
            }
            .accessibilityElement(children: .contain)
            .accessibilityLabel("How far the change reaches")

            Text("Months you edited by hand keep your edits. Changing when a bill repeats never rewrites past months.")
                .font(DayliFont.caption())
                .foregroundStyle(DayliColor.mutedInk)

            HStack {
                Button("Cancel") { dismiss() }
                    .buttonStyle(.dayliSecondary)
                Spacer()
                Button("Apply") {
                    dismiss()
                    onApply(allMonths ? .allMonths : .fromMonth(month))
                }
                .buttonStyle(.dayliPrimary)
            }
        }
        .padding(24)
        .dayliBackground()
    }
}

// MARK: - Small pieces

/// A radio-style choice row with a title and a short explanation.
struct RepeatOption: View {
    let title: String
    let detail: String
    let isSelected: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(alignment: .top, spacing: 12) {
                Image(systemName: isSelected ? "largecircle.fill.circle" : "circle")
                    .foregroundStyle(isSelected ? DayliColor.teal : DayliColor.border)
                    .font(.title3)
                VStack(alignment: .leading, spacing: 2) {
                    Text(title).font(DayliFont.body(16, weight: .bold)).foregroundStyle(DayliColor.ink)
                    Text(detail).font(DayliFont.caption()).foregroundStyle(DayliColor.mutedInk)
                }
                Spacer(minLength: 0)
            }
            .padding(12)
            .background(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .fill(isSelected ? DayliColor.mintTint : Color.clear)
            )
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}

/// Twelve month chips for "Specific months".
struct MonthChips: View {
    @Binding var selection: Set<Int>
    private let columns = Array(repeating: GridItem(.flexible(), spacing: 8), count: 4)

    var body: some View {
        let calendar = {
            var calendar = Calendar(identifier: .gregorian)
            calendar.locale = .current
            return calendar
        }()
        LazyVGrid(columns: columns, spacing: 8) {
            ForEach(1...12, id: \.self) { month in
                let selected = selection.contains(month)
                Button {
                    if selected { selection.remove(month) } else { selection.insert(month) }
                } label: {
                    Text(calendar.shortMonthSymbols[month - 1])
                        .font(DayliFont.body(15, weight: .semibold))
                        .foregroundStyle(selected ? .white : DayliColor.ink)
                        .frame(maxWidth: .infinity, minHeight: 40)
                        .background(Capsule().fill(selected ? DayliColor.teal : DayliColor.paper))
                        .overlay(Capsule().strokeBorder(selected ? DayliColor.teal : DayliColor.border, lineWidth: 1.5))
                }
                .buttonStyle(.plain)
                .accessibilityLabel(calendar.monthSymbols[month - 1])
                .accessibilityAddTraits(selected ? .isSelected : [])
            }
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel("Months this bill is due")
    }
}

/// A label above an outlined input.
struct LabeledField<Field: View>: View {
    let label: String
    @ViewBuilder var field: Field

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(label).font(DayliFont.caption(14, weight: .bold)).foregroundStyle(DayliColor.mutedInk)
            field
                .font(DayliFont.body())
                .padding(12)
                .background(RoundedRectangle(cornerRadius: 12).fill(Color.white))
                .overlay(RoundedRectangle(cornerRadius: 12).strokeBorder(DayliColor.border, lineWidth: 1.5))
        }
    }
}
