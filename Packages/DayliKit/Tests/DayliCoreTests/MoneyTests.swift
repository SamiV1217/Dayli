import XCTest
@testable import DayliCore

final class MoneyTests: XCTestCase {
    func testParsesLocalizedInputIntoCents() {
        XCTAssertEqual(Money(string: "12.50", currencyCode: "USD", locale: Locale(identifier: "en_US"))?.cents, 1250)
        XCTAssertEqual(Money(string: "12,50", currencyCode: "EUR", locale: Locale(identifier: "pt_PT"))?.cents, 1250)
        XCTAssertEqual(Money(string: "0.1", currencyCode: "USD", locale: Locale(identifier: "en_US"))?.cents, 10)
        XCTAssertNil(Money(string: "abc", currencyCode: "USD", locale: Locale(identifier: "en_US")))
    }

    func testArithmeticIsExact() {
        // 0.1 + 0.2 in Double is 0.30000000000000004; in cents it's exact.
        let total = Money(cents: 10, currencyCode: "USD") + Money(cents: 20, currencyCode: "USD")
        XCTAssertEqual(total.cents, 30)
        XCTAssertEqual(total.decimal, Decimal(string: "0.3"))
    }
}
