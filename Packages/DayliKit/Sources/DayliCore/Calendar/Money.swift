import Foundation

/// An amount of money in minor units (cents). Never use `Double` for money.
public struct Money: Hashable, Codable, Sendable, Comparable {
    public var cents: Int
    public var currencyCode: String

    public init(cents: Int, currencyCode: String = Money.defaultCurrencyCode) {
        self.cents = cents
        self.currencyCode = currencyCode
    }

    /// Parses user input such as "12.50" or "12,50" using `locale`.
    public init?(string: String, currencyCode: String = Money.defaultCurrencyCode, locale: Locale = .current) {
        let formatter = NumberFormatter()
        formatter.locale = locale
        formatter.numberStyle = .decimal
        formatter.generatesDecimalNumbers = true
        let trimmed = string.trimmingCharacters(in: .whitespaces)
        guard let number = formatter.number(from: trimmed) as? NSDecimalNumber else { return nil }
        let scaled = number.multiplying(byPowerOf10: 2)
        let rounded = scaled.rounding(accordingToBehavior: NSDecimalNumberHandler(
            roundingMode: .plain, scale: 0,
            raiseOnExactness: false, raiseOnOverflow: false,
            raiseOnUnderflow: false, raiseOnDivideByZero: false
        ))
        self.init(cents: rounded.intValue, currencyCode: currencyCode)
    }

    public static var defaultCurrencyCode: String {
        Locale.current.currency?.identifier ?? "USD"
    }

    public var decimal: Decimal { Decimal(cents) / 100 }

    public func formatted(locale: Locale = .current) -> String {
        decimal.formatted(.currency(code: currencyCode).locale(locale))
    }

    public static func + (lhs: Money, rhs: Money) -> Money {
        precondition(lhs.currencyCode == rhs.currencyCode, "Cannot add different currencies")
        return Money(cents: lhs.cents + rhs.cents, currencyCode: lhs.currencyCode)
    }

    public static func - (lhs: Money, rhs: Money) -> Money {
        precondition(lhs.currencyCode == rhs.currencyCode, "Cannot subtract different currencies")
        return Money(cents: lhs.cents - rhs.cents, currencyCode: lhs.currencyCode)
    }

    public static func < (lhs: Money, rhs: Money) -> Bool { lhs.cents < rhs.cents }
}
