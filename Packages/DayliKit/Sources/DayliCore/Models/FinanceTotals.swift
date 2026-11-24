import Foundation

/// The numbers on a month's Finances page. All computed, never stored.
public struct FinanceTotals: Equatable, Sendable {
    public var income: Money
    public var bills: Money
    public var expenses: Money
    public var savingsGoal: Money
    public var saved: Money

    /// "Total for the month" on the Finances page: what was spent on expenses.
    public var totalForMonth: Money { expenses }

    /// Income left after bills and expenses.
    public var remaining: Money { income - bills - expenses }

    public init(items: [FinanceItem], currencyCode: String = Money.defaultCurrencyCode) {
        func sum(_ kind: FinanceKind, _ value: (FinanceItem) -> Int) -> Money {
            Money(cents: items.filter { $0.deletedAt == nil && $0.kind == kind }.reduce(0) { $0 + value($1) },
                  currencyCode: currencyCode)
        }
        income = sum(.income) { $0.amountCents }
        bills = sum(.bill) { $0.amountCents }
        expenses = sum(.expense) { $0.amountCents }
        savingsGoal = sum(.savingsGoal) { $0.amountCents }
        saved = sum(.savingsGoal) { $0.savedCents }
    }
}
