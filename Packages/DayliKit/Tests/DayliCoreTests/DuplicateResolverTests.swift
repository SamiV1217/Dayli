import XCTest
import SwiftData
@testable import DayliCore

/// Simulates two devices creating the same records offline, then syncing.
@MainActor
final class DuplicateResolverTests: XCTestCase {
    private var container: ModelContainer!
    private var context: ModelContext { container.mainContext }

    override func setUp() async throws {
        container = try DayliStore.makeContainer(inMemory: true)
    }

    func testDuplicateDefaultPagesKeepTheFirstSet() throws {
        let notebook = DefaultContent.makeNotebook(title: "2026", year: 2026, in: context)
        let november = MonthKey(year: 2026, month: 11)!
        let first = DefaultContent.addDefaultPages(for: november, to: notebook, in: context)
        // The other device's copies, created a moment later.
        for (index, kind) in PageKind.defaultMonthPages.enumerated() {
            let page = Page(kind: kind, month: november, order: index, notebook: notebook)
            page.createdAt = Date().addingTimeInterval(5)
            context.insert(page)
        }
        try context.save()

        XCTAssertEqual(DuplicateResolver.resolve(in: context), PageKind.defaultMonthPages.count)
        XCTAssertEqual(Set(notebook.pages(for: november).map(\.id)), Set(first.map(\.id)))
        XCTAssertEqual(DuplicateResolver.resolve(in: context), 0) // idempotent
    }

    func testSameDayMoodKeepsTheLatestEdit() throws {
        let notebook = DefaultContent.makeNotebook(title: "2026", year: 2026, in: context)
        let day = DayKey(year: 2026, month: 11, day: 12)!
        let older = MoodEntry(day: day, moodID: notebook.activeMoods[0].id, notebook: notebook)
        older.updatedAt = Date(timeIntervalSince1970: 1_000)
        let newer = MoodEntry(day: day, moodID: notebook.activeMoods[1].id, notebook: notebook)
        newer.updatedAt = Date(timeIntervalSince1970: 2_000)
        context.insert(older)
        context.insert(newer)

        XCTAssertEqual(DuplicateResolver.resolve(in: context), 1)
        XCTAssertTrue(older.isTombstoned)
        XCTAssertFalse(newer.isTombstoned)
    }

    func testDuplicateBillLinesPreferTheHandEditedOne() throws {
        let notebook = DefaultContent.makeNotebook(title: "2026", year: 2026, in: context)
        let rent = RecurringBill(title: "Rent", amount: Money(cents: 150_000, currencyCode: "USD"),
                                 recurrence: .monthly, start: MonthKey(year: 2026, month: 1)!)
        context.insert(rent)
        let month = MonthKey(year: 2026, month: 3)!
        let a = BillCarryForward.addDueBills(for: month, in: notebook, context: context)[0]
        let b = FinanceItem(month: month, kind: .bill, title: "Rent", amount: rent.amount, notebook: notebook)
        b.recurringBillID = rent.id
        b.isEditedLocally = true
        b.createdAt = Date().addingTimeInterval(10)
        context.insert(b)

        XCTAssertEqual(DuplicateResolver.resolve(in: context), 1)
        XCTAssertTrue(a.isTombstoned)
        XCTAssertFalse(b.isTombstoned)
    }

    func testSameMonthThoughtsKeepTheLatestEdit() throws {
        let notebook = DefaultContent.makeNotebook(title: "2026", year: 2026, in: context)
        let month = MonthKey(year: 2026, month: 11)!
        let older = JournalEntry(kind: .thoughts, month: month, notebook: notebook)
        older.plainText = "From the iPad"
        older.updatedAt = Date(timeIntervalSince1970: 1_000)
        let newer = JournalEntry(kind: .thoughts, month: month, notebook: notebook)
        newer.plainText = "From the iPhone"
        newer.updatedAt = Date(timeIntervalSince1970: 2_000)
        // Another month and another kind are left alone.
        let december = JournalEntry(kind: .thoughts, month: MonthKey(year: 2026, month: 12)!, notebook: notebook)
        let gratitude = JournalEntry(kind: .gratitude, month: month, notebook: notebook)
        [older, newer, december, gratitude].forEach(context.insert)

        XCTAssertEqual(notebook.thoughtsEntry(for: month)?.id, newer.id)
        XCTAssertEqual(DuplicateResolver.resolve(in: context), 1)
        XCTAssertTrue(older.isTombstoned)
        XCTAssertFalse(newer.isTombstoned || december.isTombstoned || gratitude.isTombstoned)
        XCTAssertEqual(notebook.thoughtsEntry(for: month)?.id, newer.id)
    }

    func testGratitudeLinesAreOrderedAndNeverDuplicates() throws {
        let notebook = DefaultContent.makeNotebook(title: "2026", year: 2026, in: context)
        let month = MonthKey(year: 2026, month: 11)!
        let second = JournalEntry(kind: .gratitude, month: month, notebook: notebook)
        second.order = 1
        let first = JournalEntry(kind: .gratitude, month: month, notebook: notebook)
        first.order = 0
        let removed = JournalEntry(kind: .gratitude, month: month, notebook: notebook)
        removed.markDeleted()
        let otherMonth = JournalEntry(kind: .gratitude, month: MonthKey(year: 2026, month: 12)!, notebook: notebook)
        [second, first, removed, otherMonth].forEach(context.insert)

        XCTAssertEqual(notebook.gratitudeItems(for: month).map(\.id), [first.id, second.id])
        XCTAssertEqual(DuplicateResolver.resolve(in: context), 0)
    }

    func testDifferentDaysAndKindsAreNotDuplicates() throws {
        let notebook = DefaultContent.makeNotebook(title: "2026", year: 2026, in: context)
        DefaultContent.addDefaultPages(for: MonthKey(year: 2026, month: 1)!, to: notebook, in: context)
        DefaultContent.addDefaultPages(for: MonthKey(year: 2026, month: 2)!, to: notebook, in: context)
        context.insert(MoodEntry(day: DayKey(year: 2026, month: 1, day: 1)!, moodID: nil, notebook: notebook))
        context.insert(MoodEntry(day: DayKey(year: 2026, month: 1, day: 2)!, moodID: nil, notebook: notebook))
        XCTAssertEqual(DuplicateResolver.resolve(in: context), 0)
    }
}
