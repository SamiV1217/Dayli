import Foundation
import DayliCore

/// Turning typed amounts into `Money` and back, for the finance fields.
enum MoneyText {
    /// Accepts "44.38", "$44.38", "1,250" or "1 250,50" (locale-aware).
    /// Empty or unreadable input gives nil.
    static func parse(_ text: String, currencyCode: String = Money.defaultCurrencyCode) -> Money? {
        let allowed = Set("0123456789.,-")
        let cleaned = String(text.filter { allowed.contains($0) })
        guard !cleaned.isEmpty else { return nil }
        return Money(string: cleaned, currencyCode: currencyCode)
    }

    /// For editing: plain number, no currency symbol ("44.38").
    static func editable(_ cents: Int) -> String {
        guard cents != 0 else { return "" }
        return (Decimal(cents) / 100).formatted(.number.precision(.fractionLength(0...2)))
    }

    /// For display: "$44.38", or "$400" for whole amounts.
    static func display(_ money: Money) -> String {
        let whole = money.cents % 100 == 0
        return money.decimal.formatted(
            .currency(code: money.currencyCode).precision(.fractionLength(whole ? 0 : 2))
        )
    }
}
