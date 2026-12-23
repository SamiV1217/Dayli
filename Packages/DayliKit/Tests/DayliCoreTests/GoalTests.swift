import XCTest
import SwiftData
@testable import DayliCore

@MainActor
final class GoalTests: XCTestCase {
    func testGoalsAreOrderedPerPageAndSkipDeleted() throws {
        let container = try DayliStore.makeContainer(inMemory: true)
        let context = container.mainContext
        let notebook = DefaultContent.makeNotebook(title: "2026", year: 2026, in: context)
        let month = MonthKey(year: 2026, month: 11)!
        let pageA = UUID(), pageB = UUID()
        let second = GoalItem(month: month, pageID: pageA, title: "Run 5k", order: 1, notebook: notebook)
        let first = GoalItem(month: month, pageID: pageA, title: "Read two books", order: 0, notebook: notebook)
        let removed = GoalItem(month: month, pageID: pageA, title: "Dropped", order: 2, notebook: notebook)
        removed.markDeleted()
        let other = GoalItem(month: month, pageID: pageB, title: "Elsewhere", notebook: notebook)
        [second, first, removed, other].forEach(context.insert)

        XCTAssertEqual(notebook.goals(on: pageA).map(\.title), ["Read two books", "Run 5k"])
        XCTAssertEqual(DuplicateResolver.resolve(in: context), 0)
    }
}
