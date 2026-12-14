import XCTest
@testable import DayliCore

@MainActor
final class BirthdayTests: XCTestCase {
    private func day(_ y: Int, _ m: Int, _ d: Int) -> DayKey { DayKey(year: y, month: m, day: d)! }

    func testLaterThisYear() {
        let sam = Birthday(name: "Sam", month: 12, day: 12)
        XCTAssertEqual(sam.nextOccurrence(onOrAfter: day(2026, 12, 11)), day(2026, 12, 12))
        XCTAssertEqual(sam.daysUntilNext(from: day(2026, 12, 11)), 1)
    }

    func testTodayCounts() {
        let sam = Birthday(name: "Sam", month: 12, day: 12)
        XCTAssertEqual(sam.nextOccurrence(onOrAfter: day(2026, 12, 12)), day(2026, 12, 12))
    }

    func testAlreadyPassedRollsToNextYear() {
        let rose = Birthday(name: "Rose", month: 1, day: 8)
        XCTAssertEqual(rose.nextOccurrence(onOrAfter: day(2026, 12, 11)), day(2027, 1, 8))
    }

    /// Either 28 February or 1 March is a fair choice outside leap years.
    func testLeapDayBirthday() {
        let leap = Birthday(name: "Leap", month: 2, day: 29)
        let next = leap.nextOccurrence(onOrAfter: day(2027, 1, 1))
        XCTAssertTrue([day(2027, 2, 28), day(2027, 3, 1)].contains(next))
        XCTAssertEqual(leap.nextOccurrence(onOrAfter: day(2028, 1, 1)), day(2028, 2, 29))
    }
}
