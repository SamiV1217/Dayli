import XCTest
@testable import DayliCore

final class BillScheduleTests: XCTestCase {
    private func m(_ year: Int, _ month: Int) -> MonthKey { MonthKey(year: year, month: month)! }
    private func usd(_ cents: Int) -> Money { Money(cents: cents, currencyCode: "USD") }

    func testOneTimeIsOnlyDueInItsStartMonth() {
        XCTAssertTrue(BillRecurrence.oneTime.isDue(in: m(2026, 10), startingFrom: m(2026, 10)))
        XCTAssertFalse(BillRecurrence.oneTime.isDue(in: m(2026, 11), startingFrom: m(2026, 10)))
        XCTAssertEqual(BillRecurrence.oneTime.summary, "One time")
    }

    func testNextDue() {
        let insurance = RecurringBill(title: "Car insurance", amount: usd(6_233), recurrence: .everyNMonths(6), start: m(2026, 4))
        XCTAssertEqual(insurance.nextDue(onOrAfter: m(2026, 10)), m(2026, 10))
        XCTAssertEqual(insurance.nextDue(onOrAfter: m(2026, 11)), m(2027, 4))
        XCTAssertEqual(insurance.nextDue(onOrAfter: m(2026, 1)), m(2026, 4)) // before it starts

        insurance.stop(after: m(2026, 12))
        XCTAssertNil(insurance.nextDue(onOrAfter: m(2026, 11)))

        let fee = RecurringBill(title: "Fee", amount: usd(100), recurrence: .oneTime, start: m(2026, 10))
        XCTAssertNil(fee.nextDue(onOrAfter: m(2026, 11)))
    }

    func testTotalsMatchTheDesignExample() {
        let month = m(2026, 10)
        func item(_ kind: FinanceKind, _ cents: Int, saved: Int = 0) -> FinanceItem {
            let item = FinanceItem(month: month, kind: kind, title: "", amount: usd(cents), notebook: nil)
            item.savedCents = saved
            return item
        }
        let items = [
            item(.income, 350_000),
            item(.bill, 40_000), item(.bill, 4_438), item(.bill, 6_233), item(.bill, 50_000),
            item(.savingsGoal, 50_000, saved: 15_000), item(.savingsGoal, 50_000, saved: 30_000),
            item(.expense, 30_000), item(.expense, 5_000), item(.expense, 3_500),
        ]
        let totals = FinanceTotals(items: items, currencyCode: "USD")
        XCTAssertEqual(totals.totalForMonth.cents, 38_500) // "$385"
        XCTAssertEqual(totals.bills.cents, 100_671)
        XCTAssertEqual(totals.saved.cents, 45_000)
        XCTAssertEqual(totals.remaining.cents, 350_000 - 100_671 - 38_500)
    }
}
