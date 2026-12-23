import XCTest
import SwiftData
@testable import DayliCore

final class BillRecurrenceTests: XCTestCase {
    private func m(_ year: Int, _ month: Int) -> MonthKey { MonthKey(year: year, month: month)! }

    func testMonthlyIsDueEveryMonthFromStart() {
        XCTAssertFalse(BillRecurrence.monthly.isDue(in: m(2026, 2), startingFrom: m(2026, 3)))
        XCTAssertTrue(BillRecurrence.monthly.isDue(in: m(2026, 3), startingFrom: m(2026, 3)))
        XCTAssertTrue(BillRecurrence.monthly.isDue(in: m(2027, 1), startingFrom: m(2026, 3)))
    }

    func testEveryTwoMonthsSkipsAlternateMonthsAcrossYears() {
        let water = BillRecurrence.everyNMonths(2)
        let start = m(2026, 11)
        XCTAssertTrue(water.isDue(in: m(2026, 11), startingFrom: start))
        XCTAssertFalse(water.isDue(in: m(2026, 12), startingFrom: start))
        XCTAssertTrue(water.isDue(in: m(2027, 1), startingFrom: start))
        XCTAssertFalse(water.isDue(in: m(2027, 2), startingFrom: start))
    }

    func testYearlyIsDueOnlyInItsAnniversaryMonth() {
        let start = m(2026, 4)
        XCTAssertTrue(BillRecurrence.yearly.isDue(in: m(2027, 4), startingFrom: start))
        XCTAssertFalse(BillRecurrence.yearly.isDue(in: m(2027, 5), startingFrom: start))
    }

    func testSpecificMonths() {
        let tax = BillRecurrence.specificMonths([4, 10])
        XCTAssertTrue(tax.isDue(in: m(2026, 10), startingFrom: m(2026, 1)))
        XCTAssertFalse(tax.isDue(in: m(2026, 9), startingFrom: m(2026, 1)))
        XCTAssertEqual(tax.summary(locale: Locale(identifier: "en_US")), "Apr, Oct")
        XCTAssertNotEqual(tax.summary, "M04, M10", "month names must come from a locale, not the root fallback")
    }

    func testRecurrenceRoundTripsThroughJSON() throws {
        for rule in [BillRecurrence.monthly, .everyNMonths(3), .specificMonths([1, 7])] {
            let data = try JSONEncoder().encode(rule)
            XCTAssertEqual(try JSONDecoder().decode(BillRecurrence.self, from: data), rule)
        }
    }
}

@MainActor
final class BillCarryForwardTests: XCTestCase {
    private var container: ModelContainer!
    private var context: ModelContext { container.mainContext }

    override func setUp() async throws {
        container = try DayliStore.makeContainer(inMemory: true)
    }

    private func month(_ year: Int, _ month: Int) -> MonthKey { MonthKey(year: year, month: month)! }
    private func usd(_ cents: Int) -> Money { Money(cents: cents, currencyCode: "USD") }

    @discardableResult
    private func bill(_ title: String, _ cents: Int, _ rule: BillRecurrence = .monthly, start: MonthKey? = nil) -> RecurringBill {
        let bill = RecurringBill(title: title, amount: usd(cents), recurrence: rule, start: start ?? month(2026, 1))
        context.insert(bill)
        return bill
    }

    func testCarriesForwardOnlyDueBillsAndOnlyOnce() throws {
        let notebook = DefaultContent.makeNotebook(title: "2026", year: 2026, in: context)
        bill("Rent", 150_000)
        bill("Water", 6_000, .everyNMonths(2))
        try context.save()

        let added = BillCarryForward.addDueBills(for: month(2026, 2), in: notebook, context: context)
        XCTAssertEqual(added.map(\.title), ["Rent"])
        XCTAssertTrue(BillCarryForward.addDueBills(for: month(2026, 2), in: notebook, context: context).isEmpty)
        XCTAssertEqual(Set(BillCarryForward.addDueBills(for: month(2026, 3), in: notebook, context: context).map(\.title)),
                       ["Rent", "Water"])
    }

    func testBillsLiveOutsideNotebooksAndCarryIntoNextYear() throws {
        let this = DefaultContent.makeNotebook(title: "2026", year: 2026, in: context)
        let next = DefaultContent.makeNotebook(title: "2027", year: 2027, in: context)
        bill("Rent", 150_000, start: month(2026, 6))
        try context.save()

        XCTAssertEqual(BillCarryForward.addDueBills(for: month(2026, 12), in: this, context: context).count, 1)
        XCTAssertEqual(BillCarryForward.addDueBills(for: month(2027, 1), in: next, context: context).first?.notebook?.id, next.id)
    }

    func testDeletedLineIsNotReaddedAndStoppedBillEnds() throws {
        let notebook = DefaultContent.makeNotebook(title: "2026", year: 2026, in: context)
        let gym = bill("Gym", 4_000)
        let may = month(2026, 5)
        BillCarryForward.addDueBills(for: may, in: notebook, context: context).first?.markDeleted()
        XCTAssertTrue(BillCarryForward.addDueBills(for: may, in: notebook, context: context).isEmpty)

        gym.stop(after: may)
        XCTAssertTrue(BillCarryForward.addDueBills(for: may.next, in: notebook, context: context).isEmpty)
    }

    func testFromMonthScopeLeavesEarlierMonthsAlone() throws {
        let notebook = DefaultContent.makeNotebook(title: "2026", year: 2026, in: context)
        let phone = bill("Phone", 3_000)
        let jan = BillCarryForward.addDueBills(for: month(2026, 1), in: notebook, context: context)[0]
        let feb = BillCarryForward.addDueBills(for: month(2026, 2), in: notebook, context: context)[0]
        try context.save()

        BillEditor.apply(.init(amount: usd(3_500)), to: phone, scope: .fromMonth(month(2026, 2)), context: context)
        XCTAssertEqual(jan.amountCents, 3_000)
        XCTAssertEqual(feb.amountCents, 3_500)
        XCTAssertEqual(BillCarryForward.addDueBills(for: month(2026, 3), in: notebook, context: context)[0].amountCents, 3_500)
    }

    func testAllMonthsScopeUpdatesEveryLineExceptHandEditedOnes() throws {
        let notebook = DefaultContent.makeNotebook(title: "2026", year: 2026, in: context)
        let rent = bill("Rent", 150_000)
        let jan = BillCarryForward.addDueBills(for: month(2026, 1), in: notebook, context: context)[0]
        let feb = BillCarryForward.addDueBills(for: month(2026, 2), in: notebook, context: context)[0]
        feb.amountCents = 160_000
        feb.isEditedLocally = true
        try context.save()

        BillEditor.apply(.init(title: "Rent (new lease)"), to: rent, scope: .allMonths, context: context)
        XCTAssertEqual(jan.title, "Rent (new lease)")
        XCTAssertEqual(feb.title, "Rent")
        XCTAssertEqual(feb.amountCents, 160_000)
    }

    func testScheduleChangeRemovesFutureLinesNoLongerDueButKeepsThePast() throws {
        let notebook = DefaultContent.makeNotebook(title: "2026", year: 2026, in: context)
        let water = bill("Water", 6_000)
        let lines = (1...4).map { BillCarryForward.addDueBills(for: month(2026, $0), in: notebook, context: context)[0] }
        try context.save()

        // From March on it's every two months (March, May...). January and February stay.
        BillEditor.apply(.init(recurrence: .everyNMonths(2), scheduleStart: month(2026, 3)),
                         to: water, scope: .fromMonth(month(2026, 3)), context: context)
        XCTAssertFalse(lines[0].isTombstoned)
        XCTAssertFalse(lines[1].isTombstoned)
        XCTAssertFalse(lines[2].isTombstoned)
        XCTAssertTrue(lines[3].isTombstoned)
    }

    func testSavingsProgress() {
        let goal = FinanceItem(month: month(2026, 1), kind: .savingsGoal, title: "Trip", amount: usd(100_000), notebook: nil)
        goal.savedCents = 25_000
        XCTAssertEqual(goal.savingsProgress, 0.25)
        goal.savedCents = 150_000
        XCTAssertEqual(goal.savingsProgress, 1)
    }
}

@MainActor
final class BillStopTests: XCTestCase {
    func testStopRemovesLaterLinesOnly() throws {
        let container = try DayliStore.makeContainer(inMemory: true)
        let context = container.mainContext
        let notebook = DefaultContent.makeNotebook(title: "2026", year: 2026, in: context)
        let gym = RecurringBill(title: "Gym", amount: Money(cents: 4_000, currencyCode: "USD"),
                                recurrence: .monthly, start: MonthKey(year: 2026, month: 9)!)
        context.insert(gym)
        let lines = (9...12).map { BillCarryForward.addDueBills(for: MonthKey(year: 2026, month: $0)!, in: notebook, context: context)[0] }

        BillEditor.stop(gym, after: MonthKey(year: 2026, month: 10)!, context: context)
        XCTAssertEqual(lines.map(\.isTombstoned), [false, false, true, true])
    }

    /// A bill from September on, with `opened` months already on Finances
    /// pages, stopped after October.
    private func stoppedGym(opened: ClosedRange<Int>) throws -> (gym: RecurringBill, notebook: Notebook, context: ModelContext) {
        container = try DayliStore.makeContainer(inMemory: true)
        let context = container.mainContext
        let notebook = DefaultContent.makeNotebook(title: "2026", year: 2026, in: context)
        let gym = RecurringBill(title: "Gym", amount: Money(cents: 4_000, currencyCode: "USD"),
                                recurrence: .monthly, start: month(9))
        context.insert(gym)
        for number in opened { BillCarryForward.addDueBills(for: month(number), in: notebook, context: context) }
        BillEditor.stop(gym, after: month(10), context: context)
        return (gym, notebook, context)
    }

    private var container: ModelContainer!
    private func month(_ number: Int) -> MonthKey { MonthKey(year: 2026, month: number)! }

    func testNewScheduleRestartsAStoppedBill() throws {
        let (gym, notebook, context) = try stoppedGym(opened: 9...10)

        BillEditor.apply(.init(recurrence: .everyNMonths(2), scheduleStart: month(10)),
                         to: gym, scope: .fromMonth(month(10)), context: context)
        XCTAssertEqual(gym.nextDue(onOrAfter: month(11)), month(12))
        XCTAssertTrue(BillCarryForward.addDueBills(for: month(11), in: notebook, context: context).isEmpty)
        XCTAssertEqual(BillCarryForward.addDueBills(for: month(12), in: notebook, context: context).map(\.title), ["Gym"])
    }

    func testRestartedBillReturnsToMonthsAlreadyOpened() throws {
        let (gym, notebook, context) = try stoppedGym(opened: 9...12)

        BillEditor.apply(.init(recurrence: .everyNMonths(2), scheduleStart: month(10)),
                         to: gym, scope: .fromMonth(month(10)), context: context)
        XCTAssertEqual(BillCarryForward.addDueBills(for: month(12), in: notebook, context: context).map(\.title), ["Gym"])
        XCTAssertTrue(BillCarryForward.addDueBills(for: month(12), in: notebook, context: context).isEmpty)
    }

    func testRestartKeepsALineThePersonDeletedAway() throws {
        let (gym, notebook, context) = try stoppedGym(opened: 9...10)
        let october = (notebook.financeItems ?? []).first { $0.monthRaw == month(10).rawValue }
        october?.markDeleted()

        BillEditor.apply(.init(recurrence: .everyNMonths(2), scheduleStart: month(10)),
                         to: gym, scope: .fromMonth(month(10)), context: context)
        XCTAssertTrue(BillCarryForward.addDueBills(for: month(10), in: notebook, context: context).isEmpty)
    }

    func testRenamingAStoppedBillLeavesItStopped() throws {
        let (gym, notebook, context) = try stoppedGym(opened: 9...10)

        BillEditor.apply(.init(title: "Old gym"), to: gym, scope: .allMonths, context: context)
        XCTAssertEqual(gym.endMonth, month(10))
        XCTAssertTrue(BillCarryForward.addDueBills(for: month(11), in: notebook, context: context).isEmpty)
    }
}
