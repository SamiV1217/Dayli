import XCTest
import SwiftData
@testable import DayliCore

final class VacationTests: XCTestCase {
    private func day(_ y: Int, _ m: Int, _ d: Int) -> DayKey { DayKey(year: y, month: m, day: d)! }

    func testDaysRunFromStartToEnd() {
        let trip = VacationPageSettings(place: "Lisbon", start: day(2027, 1, 30), end: day(2027, 2, 2))
        XCTAssertEqual(trip.days, [day(2027, 1, 30), day(2027, 1, 31), day(2027, 2, 1), day(2027, 2, 2)])
    }

    func testBackwardsAndMissingDates() {
        XCTAssertEqual(VacationPageSettings(start: day(2027, 3, 5), end: day(2027, 3, 1)).days, [day(2027, 3, 5)])
        XCTAssertTrue(VacationPageSettings(start: day(2027, 3, 5)).days.isEmpty)
        XCTAssertFalse(VacationPageSettings().isPlanned)
    }

    func testLongTripIsCapped() {
        let trip = VacationPageSettings(start: day(2027, 1, 1), end: day(2028, 1, 1))
        XCTAssertEqual(trip.days.count, VacationPageSettings.maxDays)
    }

    func testTicksRoundTrip() {
        var trip = VacationPageSettings()
        trip.setDone("a", true)
        trip.setDone("b", true)
        trip.setDone("a", false)
        XCTAssertEqual(trip.doneEventKeys, ["b"])
        let data = try! JSONEncoder().encode(trip)
        XCTAssertEqual(try JSONDecoder().decode(VacationPageSettings.self, from: data), trip)
    }

    @MainActor
    func testNotesBelongToTheirPageOnly() throws {
        let context = ModelContext(try DayliStore.makeContainer(inMemory: true))
        let notebook = DefaultContent.makeNotebook(title: "2027", year: 2027, in: context)
        let trip = UUID(), week = UUID()
        let monday = day(2027, 1, 4)

        let tripNote = JournalEntry(kind: .vacation, month: monday.monthKey, day: monday, pageID: trip, notebook: notebook)
        let weekNote = JournalEntry(kind: .note, month: monday.monthKey, day: monday, pageID: week, notebook: notebook)
        let journal = JournalEntry(kind: .vacation, month: monday.monthKey, pageID: trip, notebook: notebook)
        [tripNote, weekNote, journal].forEach(context.insert)

        XCTAssertEqual(notebook.tripDayNotes(for: monday, on: trip).map(\.id), [tripNote.id])
        XCTAssertTrue(notebook.tripDayNotes(for: monday, on: week).isEmpty)
        XCTAssertTrue(notebook.dayNote(for: monday) === weekNote) // Week still sees only its own
        XCTAssertTrue(notebook.tripJournal(on: trip) === journal)
    }

    @MainActor
    func testADayHoldsSeveralEntriesOldestFirst() throws {
        let context = ModelContext(try DayliStore.makeContainer(inMemory: true))
        let notebook = DefaultContent.makeNotebook(title: "2027", year: 2027, in: context)
        let trip = UUID(), monday = day(2027, 1, 4)
        let first = JournalEntry(kind: .vacation, month: monday.monthKey, day: monday, pageID: trip, notebook: notebook)
        let second = JournalEntry(kind: .vacation, month: monday.monthKey, day: monday, pageID: trip, notebook: notebook)
        first.createdAt = Date(timeIntervalSince1970: 100)
        second.createdAt = Date(timeIntervalSince1970: 200)
        context.insert(second)
        context.insert(first)

        XCTAssertEqual(notebook.tripDayNotes(for: monday, on: trip).map(\.id), [first.id, second.id])
        // Two entries on one day are not duplicates.
        XCTAssertEqual(DuplicateResolver.resolveTrips(in: notebook), 0)
    }

    @MainActor
    func testDuplicateTripJournalsAreCleaned() throws {
        let context = ModelContext(try DayliStore.makeContainer(inMemory: true))
        let notebook = DefaultContent.makeNotebook(title: "2027", year: 2027, in: context)
        let trip = UUID(), monday = day(2027, 1, 4)
        for _ in 0..<2 {
            context.insert(JournalEntry(kind: .vacation, month: monday.monthKey, pageID: trip, notebook: notebook))
        }
        context.insert(JournalEntry(kind: .vacation, month: monday.monthKey, day: monday, pageID: trip, notebook: notebook))
        XCTAssertEqual(DuplicateResolver.resolveTrips(in: notebook), 1)
        XCTAssertEqual((notebook.journalEntries ?? []).filter { $0.deletedAt == nil }.count, 2)
    }
}
