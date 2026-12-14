import SwiftUI
import SwiftData
import DayliCore
import DayliDesignSystem

/// A month's Finances page (designs: Finances, FinancesPhone): income, bills
/// with their repeat schedule, savings goals with amount saved, expenses, and
/// the total for the month.
///
/// View mode shows the numbers; the pencil switches to edit mode, where
/// changes go into a draft that ✓ saves and ✕ throws away.
struct FinancesPageView: View {
    @Environment(\.modelContext) private var context
    let notebook: Notebook
    let month: MonthKey

    @State private var isEditing = false
    @State private var draft = FinanceDraft()
    @State private var editingBill: BillSheetTarget?
    @State private var saveError: String?

    /// Live lines for this month, in order.
    private var items: [FinanceItem] {
        (notebook.financeItems ?? [])
            .filter { $0.deletedAt == nil && $0.monthRaw == month.rawValue }
            .sorted { ($0.order, $0.createdAt) < ($1.order, $1.createdAt) }
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                incomeSection
                billsSection
                savingsSection
                expensesSection
                totalRow
                if let saveError {
                    Label(saveError, systemImage: "exclamationmark.triangle")
                        .font(DayliFont.caption())
                        .foregroundStyle(DayliColor.danger)
                }
            }
            .padding(20)
        }
        .dayliBackground()
        .navigationBarTitleDisplayMode(.inline)
        .monthHeader("Finances", hex: notebook.colorHex(for: month))
        .toolbar { toolbar }
        .onAppear {
            BillCarryForward.addDueBills(for: month, in: notebook, context: context)
            try? context.save()
            draft = FinanceDraft(items: items)
        }
        .sheet(item: $editingBill) { target in
            BillEditorSheet(bill: target.bill, month: month, notebook: notebook) {
                // Bill sheets write straight to the store; refresh the bill
                // lines and keep the rest of the draft.
                draft.bills = FinanceDraft(items: items).bills
            }
        }
    }

    // MARK: Toolbar

    @Environment(\.isCurrentPage) private var isCurrentPage

    @ToolbarContentBuilder
    private var toolbar: some ToolbarContent {
        if isCurrentPage { pageToolbar }
    }

    @ToolbarContentBuilder
    private var pageToolbar: some ToolbarContent {
        if isEditing {
            ToolbarItem(placement: .cancellationAction) {
                Button {
                    draft = FinanceDraft(items: items)
                    saveError = nil
                    isEditing = false
                } label: { Label("Discard changes", systemImage: "xmark") }
            }
            ToolbarItem(placement: .confirmationAction) {
                Button(action: save) { Label("Save finances", systemImage: "checkmark") }
            }
        } else {
            ToolbarItem(placement: .primaryAction) {
                Button {
                    draft = FinanceDraft(items: items)
                    isEditing = true
                } label: { Label("Edit finances", systemImage: "pencil") }
            }
        }
    }

    // MARK: Sections

    private var incomeSection: some View {
        LabeledAmount(label: "Income", text: $draft.income, isEditing: isEditing)
            .paperCard(padding: 16)
    }

    private var billsSection: some View {
        FinanceSection(title: "Bills", columns: ["Item", "Cost"], isEditing: isEditing,
                       addLabel: "Add bill", onAdd: { editingBill = BillSheetTarget(bill: nil) }) {
            ForEach($draft.bills) { $line in
                VStack(alignment: .leading, spacing: 4) {
                    LineRow(line: $line, isEditing: isEditing, namePrompt: "Bill name", amountPrompt: "Bill cost") {
                        draft.bills.removeAll { $0.id == line.id }
                    }
                    if let bill = recurringBill(for: line) {
                        Button {
                            editingBill = BillSheetTarget(bill: bill)
                        } label: {
                            Text("Repeats: \(bill.recurrence.summary)")
                                .font(DayliFont.caption(14, weight: .semibold))
                                .foregroundStyle(DayliColor.teal)
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel("Edit \(line.title) schedule. Repeats \(bill.recurrence.summary)")
                    }
                }
            }
        }
    }

    private var savingsSection: some View {
        FinanceSection(title: "Savings", columns: ["Item", "Goal", "Saved"], isEditing: isEditing,
                       addLabel: "Add savings goal", onAdd: { draft.savings.append(.new()) }) {
            ForEach($draft.savings) { $line in
                SavingsRow(line: $line, isEditing: isEditing) {
                    draft.savings.removeAll { $0.id == line.id }
                }
            }
        }
    }

    private var expensesSection: some View {
        FinanceSection(title: "Expenses", columns: ["Item", "Cost"], isEditing: isEditing,
                       addLabel: "Add expense", onAdd: { draft.expenses.append(.new()) }) {
            ForEach($draft.expenses) { $line in
                LineRow(line: $line, isEditing: isEditing, namePrompt: "Expense name", amountPrompt: "Expense cost") {
                    draft.expenses.removeAll { $0.id == line.id }
                }
            }
        }
    }

    private var totalRow: some View {
        HStack {
            Text("Total for the month")
                .font(DayliFont.body(17, weight: .bold))
            Spacer()
            Text(MoneyText.display(draft.expensesTotal))
                .font(DayliFont.body(20, weight: .bold))
        }
        .foregroundStyle(DayliColor.ink)
        .paperCard(padding: 16)
        .accessibilityElement(children: .combine)
    }

    // MARK: Logic

    private func recurringBill(for line: FinanceDraft.Line) -> RecurringBill? {
        guard let id = line.recurringBillID else { return nil }
        var descriptor = FetchDescriptor<RecurringBill>(predicate: #Predicate<RecurringBill> { $0.id == id })
        descriptor.fetchLimit = 1
        return try? context.fetch(descriptor).first
    }

    private func save() {
        do {
            try draft.apply(to: items, month: month, notebook: notebook, context: context)
            try context.save()
            saveError = nil
            isEditing = false
            draft = FinanceDraft(items: items)
        } catch FinanceDraft.Problem.unreadableAmount(let name) {
            saveError = "Check the amount for \(name.isEmpty ? "a line" : name). Use numbers like 44.38."
        } catch {
            saveError = "Couldn't save your finances. Try again."
        }
    }
}

struct BillSheetTarget: Identifiable {
    let id = UUID()
    let bill: RecurringBill?
}

// MARK: - Draft

/// An editable copy of a month's finance lines. Amounts stay as typed text
/// until saved.
struct FinanceDraft {
    struct Line: Identifiable, Equatable {
        let id: UUID
        /// The stored line this came from; nil for a new one.
        var itemID: UUID?
        var title: String
        var amount: String
        var saved: String = ""
        var recurringBillID: UUID?

        static func new() -> Line { Line(id: UUID(), itemID: nil, title: "", amount: "") }

        init(id: UUID, itemID: UUID?, title: String, amount: String, saved: String = "", recurringBillID: UUID? = nil) {
            self.id = id
            self.itemID = itemID
            self.title = title
            self.amount = amount
            self.saved = saved
            self.recurringBillID = recurringBillID
        }

        init(_ item: FinanceItem) {
            self.init(id: item.id, itemID: item.id, title: item.title,
                      amount: MoneyText.editable(item.amountCents),
                      saved: MoneyText.editable(item.savedCents),
                      recurringBillID: item.recurringBillID)
        }

        var isBlank: Bool {
            title.trimmingCharacters(in: .whitespaces).isEmpty && amount.trimmingCharacters(in: .whitespaces).isEmpty
        }
    }

    enum Problem: Error { case unreadableAmount(String) }

    var income = ""
    var incomeItemID: UUID?
    var bills: [Line] = []
    var savings: [Line] = []
    var expenses: [Line] = []

    init() {}

    init(items: [FinanceItem]) {
        if let income = items.first(where: { $0.kind == .income }) {
            self.income = MoneyText.editable(income.amountCents)
            incomeItemID = income.id
        }
        bills = items.filter { $0.kind == .bill }.map { Line($0) }
        savings = items.filter { $0.kind == .savingsGoal }.map { Line($0) }
        expenses = items.filter { $0.kind == .expense }.map { Line($0) }
    }

    var expensesTotal: Money {
        Money(cents: expenses.compactMap { MoneyText.parse($0.amount)?.cents }.reduce(0, +))
    }

    /// Writes the draft back: updates changed lines, inserts new ones,
    /// tombstones removed ones. A hand edit to a recurring bill's line marks
    /// it `isEditedLocally`, so later bill-wide changes leave it alone.
    @MainActor
    func apply(to items: [FinanceItem], month: MonthKey, notebook: Notebook, context: ModelContext) throws {
        let byID = Dictionary(items.map { ($0.id, $0) }, uniquingKeysWith: { a, _ in a })
        var kept = Set<UUID>()

        func cents(_ text: String, for name: String, required: Bool) throws -> Int {
            if text.trimmingCharacters(in: .whitespaces).isEmpty, !required { return 0 }
            guard let money = MoneyText.parse(text) else { throw Problem.unreadableAmount(name) }
            return money.cents
        }

        func write(_ lines: [Line], kind: FinanceKind) throws {
            for (index, line) in lines.enumerated() where !line.isBlank {
                let title = line.title.trimmingCharacters(in: .whitespaces)
                let amount = try cents(line.amount, for: title, required: true)
                let saved = try (kind == .savingsGoal ? cents(line.saved, for: title, required: false) : 0)
                if let id = line.itemID, let item = byID[id] {
                    kept.insert(id)
                    let changed = item.title != title || item.amountCents != amount
                        || item.savedCents != saved || item.order != index
                    guard changed else { continue }
                    if item.recurringBillID != nil, item.title != title || item.amountCents != amount {
                        item.isEditedLocally = true
                    }
                    item.title = title
                    item.amountCents = amount
                    item.savedCents = saved
                    item.order = index
                    item.touch()
                } else {
                    let item = FinanceItem(month: month, kind: kind, title: title,
                                           amount: Money(cents: amount), order: index, notebook: notebook)
                    item.savedCents = saved
                    context.insert(item)
                }
            }
        }

        // Income is a single amount per month.
        let incomeText = income.trimmingCharacters(in: .whitespaces)
        if let id = incomeItemID, let item = byID[id] {
            if incomeText.isEmpty {
                item.markDeleted()
            } else {
                kept.insert(id)
                let amount = try cents(incomeText, for: "income", required: true)
                if item.amountCents != amount { item.amountCents = amount; item.touch() }
            }
        } else if !incomeText.isEmpty {
            let amount = try cents(incomeText, for: "income", required: true)
            context.insert(FinanceItem(month: month, kind: .income, title: "Income",
                                       amount: Money(cents: amount), notebook: notebook))
        }

        try write(bills, kind: .bill)
        try write(savings, kind: .savingsGoal)
        try write(expenses, kind: .expense)

        // Lines removed from the draft. Deleting a recurring bill's line here
        // removes it from this month only; it isn't re-added.
        for item in items where !kept.contains(item.id) && item.kind != .income {
            item.markDeleted()
        }
        notebook.touch()
    }
}

// MARK: - Rows

private struct FinanceSection<Rows: View>: View {
    let title: String
    let columns: [String]
    let isEditing: Bool
    let addLabel: String
    let onAdd: () -> Void
    @ViewBuilder var rows: Rows

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text(title).font(DayliFont.body(18, weight: .bold)).foregroundStyle(DayliColor.ink)
                Spacer()
                if isEditing {
                    Button(action: onAdd) { Image(systemName: "plus") }
                        .font(.title3.weight(.bold))
                        .foregroundStyle(DayliColor.teal)
                        .accessibilityLabel(addLabel)
                }
            }
            HStack {
                ForEach(Array(columns.enumerated()), id: \.offset) { index, column in
                    Text(column)
                        .frame(maxWidth: index == 0 ? .infinity : 90, alignment: index == 0 ? .leading : .trailing)
                }
                if isEditing { Spacer().frame(width: 28) }
            }
            .font(DayliFont.caption(14, weight: .bold))
            .foregroundStyle(DayliColor.mutedInk)
            rows
        }
        .paperCard(padding: 16)
    }
}

private struct LineRow: View {
    @Binding var line: FinanceDraft.Line
    let isEditing: Bool
    let namePrompt: String
    let amountPrompt: String
    let onDelete: () -> Void

    var body: some View {
        HStack(spacing: 8) {
            if isEditing {
                TextField(namePrompt, text: $line.title)
                    .accessibilityLabel(namePrompt)
                TextField("0", text: $line.amount)
                    .keyboardType(.decimalPad)
                    .multilineTextAlignment(.trailing)
                    .frame(width: 90)
                    .accessibilityLabel(amountPrompt)
                DeleteLineButton(name: line.title, action: onDelete)
            } else {
                Text(line.title).frame(maxWidth: .infinity, alignment: .leading)
                Text(MoneyText.parse(line.amount).map(MoneyText.display) ?? "")
                    .frame(width: 90, alignment: .trailing)
            }
        }
        .font(DayliFont.body(16))
        .foregroundStyle(DayliColor.ink)
    }
}

private struct SavingsRow: View {
    @Binding var line: FinanceDraft.Line
    let isEditing: Bool
    let onDelete: () -> Void

    private var percent: Int {
        guard let goal = MoneyText.parse(line.amount)?.cents, goal > 0 else { return 0 }
        let saved = MoneyText.parse(line.saved)?.cents ?? 0
        return Int((Double(saved) / Double(goal) * 100).rounded())
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 8) {
                if isEditing {
                    TextField("Savings goal name", text: $line.title)
                        .accessibilityLabel("Savings goal name")
                    TextField("Goal", text: $line.amount)
                        .keyboardType(.decimalPad).multilineTextAlignment(.trailing).frame(width: 90)
                        .accessibilityLabel("Savings goal amount")
                    TextField("Saved", text: $line.saved)
                        .keyboardType(.decimalPad).multilineTextAlignment(.trailing).frame(width: 90)
                        .accessibilityLabel("Amount saved for \(line.title)")
                    DeleteLineButton(name: line.title, action: onDelete)
                } else {
                    Text(line.title).frame(maxWidth: .infinity, alignment: .leading)
                    Text(MoneyText.parse(line.amount).map(MoneyText.display) ?? "").frame(width: 90, alignment: .trailing)
                    Text(MoneyText.parse(line.saved).map(MoneyText.display) ?? "$0").frame(width: 90, alignment: .trailing)
                }
            }
            HStack(spacing: 8) {
                ProgressView(value: Double(min(percent, 100)), total: 100)
                    .tint(DayliColor.teal)
                Text("\(percent)%")
                    .font(DayliFont.caption(14, weight: .bold))
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("\(line.title): \(percent) percent saved")
        }
        .font(DayliFont.body(16))
        .foregroundStyle(DayliColor.ink)
    }
}

private struct DeleteLineButton: View {
    let name: String
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Image(systemName: "minus.circle.fill").foregroundStyle(DayliColor.danger)
        }
        .buttonStyle(.plain)
        .frame(width: 28)
        .accessibilityLabel("Remove \(name.isEmpty ? "line" : name)")
    }
}

private struct LabeledAmount: View {
    let label: String
    @Binding var text: String
    let isEditing: Bool

    var body: some View {
        HStack {
            Text(label).font(DayliFont.body(18, weight: .bold))
            Spacer()
            if isEditing {
                TextField("0", text: $text)
                    .keyboardType(.decimalPad)
                    .multilineTextAlignment(.trailing)
                    .frame(width: 140)
                    .padding(8)
                    .background(RoundedRectangle(cornerRadius: 10).fill(Color.white))
                    .overlay(RoundedRectangle(cornerRadius: 10).strokeBorder(DayliColor.border, lineWidth: 1.5))
                    .accessibilityLabel(label)
            } else {
                Text(MoneyText.parse(text).map(MoneyText.display) ?? "—")
                    .font(DayliFont.body(18, weight: .semibold))
            }
        }
        .foregroundStyle(DayliColor.ink)
    }
}
