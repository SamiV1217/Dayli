import XCTest
import SwiftData
@testable import DayliCore

@MainActor
final class CycleTests: XCTestCase {
    private var container: ModelContainer!
    private var context: ModelContext!
    private var notebook: Notebook!

    override func setUpWithError() throws {
        container = try DayliStore.makeContainer(inMemory: true)
        context = container.mainContext
        notebook = DefaultContent.makeNotebook(title: "2026", year: 2026, in: context)
    }

    private func key(_ month: Int, _ day: Int) -> DayKey { DayKey(year: 2026, month: month, day: day)! }

    private func log(_ month: Int, _ days: ClosedRange<Int>, _ flow: CycleFlow = .medium) {
        for d in days { notebook.setCycle(flow, on: key(month, d), in: context) }
    }

    func testFlowCyclesThroughEveryLevelAndBackToNone() {
        var flow: CycleFlow? = nil
        var seen: [CycleFlow?] = []
        for _ in 0..<6 { flow = CycleFlow.next(after: flow); seen.append(flow) }
        XCTAssertEqual(seen, [.spotting, .light, .medium, .heavy, nil, .spotting])
    }

    func testDaysUntilCountsAcrossMonths() {
        XCTAssertEqual(key(1, 30).days(until: key(2, 2)), 3)
        XCTAssertEqual(key(3, 1).days(until: key(1, 1)), -59)
    }

    func testSettingChangingAndClearingADay() {
        notebook.setCycle(.light, note: "cramps", on: key(1, 5), in: context)
        XCTAssertEqual(notebook.cycleDay(on: key(1, 5))?.flow, .light)
        XCTAssertEqual(notebook.cycleDay(on: key(1, 5))?.note, "cramps")
        notebook.setCycle(.heavy, on: key(1, 5), in: context)
        XCTAssertEqual(notebook.activeCycleDays.count, 1)
        XCTAssertEqual(notebook.cycleDay(on: key(1, 5))?.flow, .heavy)
        notebook.setCycle(nil, on: key(1, 5), in: context)
        XCTAssertNil(notebook.cycleDay(on: key(1, 5)))
        XCTAssertTrue((notebook.cycleDays ?? []).allSatisfy { $0.deletedAt != nil })
    }

    func testConsecutiveDaysFormOnePeriodAndASkippedDayDoesNotSplitIt() {
        log(1, 3...4)
        log(1, 6...7, .heavy)   // the 5th was skipped
        let periods = notebook.cycleSummary.periods
        XCTAssertEqual(periods.count, 1)
        XCTAssertEqual(periods[0].start, key(1, 3))
        XCTAssertEqual(periods[0].end, key(1, 7))
        XCTAssertEqual(periods[0].length, 5)
        XCTAssertEqual(periods[0].loggedDays, 4)
        XCTAssertEqual(periods[0].peak, .heavy)
    }

    func testAveragesAndNextPeriodNeedHistory() {
        XCTAssertNil(notebook.cycleSummary.averageCycleLength)
        log(1, 1...5)
        var summary = notebook.cycleSummary
        XCTAssertEqual(summary.averagePeriodLength, 5)
        XCTAssertNil(summary.averageCycleLength)
        XCTAssertNil(summary.nextStart)

        log(1, 29...31)          // starts 28 days after Jan 1
        summary = notebook.cycleSummary
        XCTAssertEqual(summary.periods.count, 2)
        XCTAssertEqual(summary.averageCycleLength, 28)
        XCTAssertEqual(summary.averagePeriodLength, 4)   // (5 + 3) / 2
        XCTAssertEqual(summary.nextStart, key(2, 26))
        XCTAssertEqual(summary.predictedDays.count, 4)
        XCTAssertEqual(summary.predictedDays.first, key(2, 26))
    }

    func testResolverKeepsOneMarkPerDay() throws {
        notebook.setCycle(.light, on: key(1, 5), in: context)
        let twin = CycleDay(day: key(1, 5), flow: .heavy, notebook: notebook)
        twin.updatedAt = Date().addingTimeInterval(60)
        context.insert(twin)
        XCTAssertEqual(notebook.activeCycleDays.count, 2)
        DuplicateResolver.resolve(in: context)
        XCTAssertEqual(notebook.activeCycleDays.count, 1)
        XCTAssertEqual(notebook.cycleDay(on: key(1, 5))?.flow, .heavy)
    }
}
