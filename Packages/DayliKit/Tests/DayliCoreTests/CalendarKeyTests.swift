import XCTest
@testable import DayliCore

final class CalendarKeyTests: XCTestCase {
    func testDayKeyRoundTripsThroughRawValue() {
        let key = DayKey(year: 2026, month: 3, day: 7)!
        XCTAssertEqual(key.rawValue, "2026-03-07")
        XCTAssertEqual(DayKey(rawValue: "2026-03-07"), key)
    }

    func testDayKeyRejectsImpossibleDates() {
        XCTAssertNil(DayKey(year: 2026, month: 2, day: 30))
        XCTAssertNil(DayKey(rawValue: "2026-13-01"))
        XCTAssertNil(DayKey(rawValue: "2026-1-01"))
        XCTAssertNil(DayKey(rawValue: "nonsense"))
        XCTAssertNotNil(DayKey(year: 2028, month: 2, day: 29)) // leap year
    }

    func testDayKeyUsesTheCalendarsTimeZone() {
        // 2026-11-23 02:00 UTC is still the 22nd in New York.
        let instant = Date(timeIntervalSince1970: 1_795_399_200)
        var newYork = Calendar(identifier: .gregorian)
        newYork.timeZone = TimeZone(identifier: "America/New_York")!
        var utc = Calendar(identifier: .gregorian)
        utc.timeZone = TimeZone(identifier: "UTC")!
        XCTAssertEqual(DayKey(instant, calendar: utc).rawValue, "2026-11-23")
        XCTAssertEqual(DayKey(instant, calendar: newYork).rawValue, "2026-11-22")
    }

    func testDayKeyOrderingMatchesStringOrdering() {
        let a = DayKey(year: 2026, month: 9, day: 30)!
        let b = DayKey(year: 2026, month: 10, day: 1)!
        XCTAssertLessThan(a, b)
        XCTAssertLessThan(a.rawValue, b.rawValue)
    }

    func testAddingDaysCrossesMonthAndYear() {
        XCTAssertEqual(DayKey(year: 2026, month: 12, day: 31)!.adding(days: 1).rawValue, "2027-01-01")
        XCTAssertEqual(DayKey(year: 2026, month: 3, day: 1)!.adding(days: -1).rawValue, "2026-02-28")
    }

    func testDayKeyCodableUsesRawString() throws {
        let data = try JSONEncoder().encode([DayKey(year: 2026, month: 1, day: 2)!])
        XCTAssertEqual(String(data: data, encoding: .utf8), "[\"2026-01-02\"]")
        XCTAssertEqual(try JSONDecoder().decode([DayKey].self, from: data).first?.day, 2)
    }

    func testMonthKeyDaysAndNavigation() {
        let feb = MonthKey(year: 2026, month: 2)!
        XCTAssertEqual(feb.numberOfDays, 28)
        XCTAssertEqual(feb.days.last?.rawValue, "2026-02-28")
        XCTAssertEqual(MonthKey(year: 2026, month: 12)!.next.rawValue, "2027-01")
        XCTAssertEqual(MonthKey(year: 2026, month: 1)!.previous.rawValue, "2025-12")
        XCTAssertEqual(MonthKey.months(of: 2026).count, 12)
        XCTAssertNil(MonthKey(year: 2026, month: 0))
    }

    func testDayKeyMonthKey() {
        XCTAssertEqual(DayKey(year: 2026, month: 11, day: 23)!.monthKey.rawValue, "2026-11")
    }
}
