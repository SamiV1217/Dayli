import XCTest
import SwiftData
@testable import DayliCore

@MainActor
final class WeekTests: XCTestCase {
    private func day(_ y: Int, _ m: Int, _ d: Int) -> DayKey { DayKey(year: y, month: m, day: d)! }

    func testWeekdayAndStartOfWeek() {
        XCTAssertEqual(day(2026, 10, 19).weekday, 2) // a Monday
        XCTAssertEqual(day(2026, 10, 25).weekday, 1) // a Sunday
        XCTAssertEqual(day(2026, 10, 19).startOfWeek(), day(2026, 10, 19))
        XCTAssertEqual(day(2026, 10, 25).startOfWeek(), day(2026, 10, 19))
        // Crosses a month and a year boundary.
        XCTAssertEqual(day(2027, 1, 1).startOfWeek(), day(2026, 12, 28))
        XCTAssertEqual(day(2026, 10, 19).weekDays.last, day(2026, 10, 25))
    }

    func testWeekStartsCoverTheWholeMonth() {
        let october = MonthKey(year: 2026, month: 10)!
        // October 2026 starts on a Thursday and ends on a Saturday.
        XCTAssertEqual(october.weekStarts(), [
            day(2026, 9, 28), day(2026, 10, 5), day(2026, 10, 12), day(2026, 10, 19), day(2026, 10, 26),
        ])
        // February 2027 starts on a Monday: exactly four weeks.
        XCTAssertEqual(MonthKey(year: 2027, month: 2)!.weekStarts().count, 4)
    }

    func testInitialWeekIsTodaysWeekOnlyInsideTheMonth() {
        let october = MonthKey(year: 2026, month: 10)!
        XCTAssertEqual(october.initialWeekStart(today: day(2026, 10, 22)), day(2026, 10, 19))
        XCTAssertEqual(october.initialWeekStart(today: day(2026, 12, 11)), day(2026, 9, 28))
    }

    func testDoneMarksAndEventKeys() {
        let d = day(2026, 10, 19)
        let recurring = WeekPageSettings.eventKey(day: d, externalID: "ABC", title: "Stand-up", startMinute: 540)
        let nextDay = WeekPageSettings.eventKey(day: d.adding(days: 1), externalID: "ABC", title: "Stand-up", startMinute: 540)
        XCTAssertNotEqual(recurring, nextDay)
        XCTAssertEqual(WeekPageSettings.eventKey(day: d, externalID: nil, title: "Yoga", startMinute: 1110), "2026-10-19|1110|Yoga")

        var settings = WeekPageSettings(weekStart: d)
        settings.setDone(recurring, true)
        settings.setDone(recurring, true)
        XCTAssertTrue(settings.isDone(recurring))
        XCTAssertFalse(settings.isDone(nextDay))
        XCTAssertEqual(settings.doneEventKeys.count, 1)
        settings.setDone(recurring, false)
        XCTAssertFalse(settings.isDone(recurring))
    }

    func testWeekPagesInOneMonthAreOnlyDuplicatesForTheSameWeek() throws {
        let container = try DayliStore.makeContainer(inMemory: true)
        let context = container.mainContext
        let notebook = DefaultContent.makeNotebook(title: "2026", year: 2026, in: context)
        let october = MonthKey(year: 2026, month: 10)!
        let defaults = DefaultContent.addDefaultPages(for: october, to: notebook, in: context, today: day(2026, 10, 22))
        let defaultWeek = try XCTUnwrap(defaults.first { $0.kind == .week })
        XCTAssertEqual(defaultWeek.weekStart, day(2026, 10, 19))

        // Another week added by hand stays.
        let other = Page(kind: .week, month: october, order: 6, notebook: notebook)
        try other.setPayload(WeekPageSettings(weekStart: day(2026, 10, 5)))
        // The same week added on another device is a duplicate.
        let copy = Page(kind: .week, month: october, order: 7, notebook: notebook)
        copy.createdAt = Date().addingTimeInterval(5)
        try copy.setPayload(WeekPageSettings(weekStart: day(2026, 10, 19)))
        context.insert(other)
        context.insert(copy)

        XCTAssertEqual(DuplicateResolver.resolve(in: context), 1)
        XCTAssertTrue(copy.isTombstoned)
        XCTAssertFalse(other.isTombstoned || defaultWeek.isTombstoned)
    }

    func testOneDayNotePerDay() throws {
        let container = try DayliStore.makeContainer(inMemory: true)
        let context = container.mainContext
        let notebook = DefaultContent.makeNotebook(title: "2026", year: 2026, in: context)
        let d = day(2026, 10, 19)
        let older = JournalEntry(kind: .note, month: d.monthKey, day: d, notebook: notebook)
        older.updatedAt = Date(timeIntervalSince1970: 1_000)
        let newer = JournalEntry(kind: .note, month: d.monthKey, day: d, notebook: notebook)
        newer.updatedAt = Date(timeIntervalSince1970: 2_000)
        let otherDay = JournalEntry(kind: .note, month: d.monthKey, day: d.adding(days: 1), notebook: notebook)
        context.insert(older)
        context.insert(newer)
        context.insert(otherDay)

        XCTAssertEqual(notebook.dayNote(for: d)?.id, newer.id)
        XCTAssertEqual(DuplicateResolver.resolve(in: context), 1)
        XCTAssertTrue(older.isTombstoned)
        XCTAssertFalse(otherDay.isTombstoned)
    }

    func testDerivedThumbnailIDIsStableAndDistinct() {
        let drawing = UUID()
        XCTAssertEqual(AssetIDs.thumbnailID(forDrawing: drawing), AssetIDs.thumbnailID(forDrawing: drawing))
        XCTAssertNotEqual(AssetIDs.thumbnailID(forDrawing: drawing), drawing)
        XCTAssertNotEqual(AssetIDs.thumbnailID(forDrawing: drawing), AssetIDs.thumbnailID(forDrawing: UUID()))
    }
}
