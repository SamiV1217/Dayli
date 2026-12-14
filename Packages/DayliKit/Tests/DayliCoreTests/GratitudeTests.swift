import XCTest
import SwiftData
@testable import DayliCore

@MainActor
final class GratitudeTests: XCTestCase {
    private var container: ModelContainer!
    private var context: ModelContext { container.mainContext }
    private let october = MonthKey(year: 2026, month: 10)!

    override func setUp() async throws {
        container = try DayliStore.makeContainer(inMemory: true)
    }

    private func entry(_ day: Int, _ text: String, month: Int = 10, kind: JournalKind = .gratitude,
                       created: TimeInterval = 0, in notebook: Notebook) -> JournalEntry {
        let monthKey = MonthKey(year: 2026, month: month)!
        let entry = JournalEntry(kind: kind, month: monthKey, day: DayKey(year: 2026, month: month, day: day)!, notebook: notebook)
        entry.plainText = text
        entry.createdAt = Date(timeIntervalSince1970: created)
        context.insert(entry)
        return entry
    }

    func testEntriesAreThisMonthsGratitudeOnlyNewestDayFirst() throws {
        let notebook = DefaultContent.makeNotebook(title: "2026", year: 2026, in: context)
        _ = entry(3, "Rain on the roof", in: notebook)
        _ = entry(18, "Pancakes", in: notebook)
        _ = entry(10, "Tomatoes", in: notebook)
        _ = entry(5, "Not gratitude", kind: .thoughts, in: notebook)
        _ = entry(5, "Another month", month: 11, in: notebook)
        let deleted = entry(7, "Deleted", in: notebook)
        deleted.markDeleted()

        XCTAssertEqual(notebook.gratitudeEntries(for: october).map(\.plainText), ["Pancakes", "Tomatoes", "Rain on the roof"])
    }

    func testSeveralEntriesOnOneDayKeepTheOrderTheyWereWritten() throws {
        let notebook = DefaultContent.makeNotebook(title: "2026", year: 2026, in: context)
        _ = entry(12, "Second", created: 2_000, in: notebook)
        _ = entry(12, "First", created: 1_000, in: notebook)

        XCTAssertEqual(notebook.gratitudeEntries(for: october).map(\.plainText), ["First", "Second"])
        XCTAssertEqual(notebook.gratitudeDays(for: october), [12])
    }

    func testEntriesWithoutAValidDayAreLeftOut() throws {
        let notebook = DefaultContent.makeNotebook(title: "2026", year: 2026, in: context)
        let noDay = JournalEntry(kind: .gratitude, month: october, notebook: notebook)
        noDay.plainText = "No day"
        context.insert(noDay)

        XCTAssertTrue(notebook.gratitudeEntries(for: october).isEmpty)
    }

    func testDuplicateResolverLeavesSeveralGratitudeEntriesOnADayAlone() throws {
        let notebook = DefaultContent.makeNotebook(title: "2026", year: 2026, in: context)
        _ = entry(12, "One", in: notebook)
        _ = entry(12, "Two", in: notebook)

        XCTAssertEqual(DuplicateResolver.resolve(in: context), 0)
        XCTAssertEqual(notebook.gratitudeEntries(for: october).count, 2)
    }

    func testPromptIsStableForADayAndOffsetStepsAndWraps() {
        let day = DayKey(year: 2026, month: 10, day: 19)!
        let count = GratitudePrompts.all.count
        XCTAssertEqual(GratitudePrompts.prompt(for: day), GratitudePrompts.prompt(for: day))
        XCTAssertNotEqual(GratitudePrompts.prompt(for: day, offset: 0), GratitudePrompts.prompt(for: day, offset: 1))
        XCTAssertEqual(GratitudePrompts.prompt(for: day, offset: 0), GratitudePrompts.prompt(for: day, offset: count))
        XCTAssertTrue(GratitudePrompts.all.contains(GratitudePrompts.prompt(for: day, offset: -3)))
    }

    func testWeekdayIndexStartsOnMonday() {
        XCTAssertEqual(DayKey(year: 2026, month: 10, day: 19)!.weekdayIndex, 0) // Monday
        XCTAssertEqual(DayKey(year: 2026, month: 10, day: 1)!.weekdayIndex, 3)  // Thursday
        XCTAssertEqual(DayKey(year: 2026, month: 10, day: 18)!.weekdayIndex, 6) // Sunday
    }
}
