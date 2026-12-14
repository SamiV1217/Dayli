import XCTest
import SwiftData
@testable import DayliCore

final class MonthColorTests: XCTestCase {
    private func month(_ number: Int) -> MonthKey { MonthKey(year: 2026, month: number)! }

    func testPickedColorAppliesToOneMonthOfOneNotebook() {
        let notebook = Notebook(title: "2026", year: 2026)
        let other = Notebook(title: "Other", year: 2026)

        notebook.setColorHex("#112233", for: month(3))

        XCTAssertEqual(notebook.colorHex(for: month(3)), "#112233")
        XCTAssertNil(notebook.pickedColorHex(for: month(4)))
        XCTAssertNil(other.pickedColorHex(for: month(3)))
    }

    func testClearingGoesBackToTheDefault() {
        let notebook = Notebook(title: "2026", year: 2026)
        notebook.setColorHex("#112233", for: month(12))

        notebook.setColorHex(nil, for: month(12))

        XCTAssertEqual(notebook.colorHex(for: month(12)), MonthColors.defaultHex(forMonth: 12))
    }

    func testEveryDefaultIsAHexColor() {
        for number in 1...12 {
            let hex = MonthColors.defaultHex(forMonth: number)
            XCTAssertTrue(hex.count == 7 && hex.hasPrefix("#") && UInt32(hex.dropFirst(), radix: 16) != nil, "month \(number): \(hex)")
        }
    }
}

@MainActor
final class MonthSettingsTests: XCTestCase {
    private let november = MonthKey(year: 2026, month: 11)!

    private func makeContext() throws -> ModelContext {
        ModelContext(try DayliStore.makeContainer(inMemory: true))
    }

    func testSwitchingPagesOffAndOn() throws {
        let context = try makeContext()
        let notebook = DefaultContent.makeNotebook(title: "2026", year: 2026, in: context)
        DefaultContent.addDefaultPages(for: november, to: notebook, in: context)

        var draft = notebook.monthSettingsDraft(for: november)
        XCTAssertFalse(draft.pages.contains(.week))
        draft.pages.remove(.workouts)
        draft.pages.insert(.goals)
        draft.colorHex = "#112233"
        notebook.applyMonthSettings(draft, for: november, in: context)

        let kinds = notebook.pages(for: november).compactMap(\.kind)
        XCTAssertFalse(kinds.contains(.workouts))
        XCTAssertTrue(kinds.contains(.goals))
        XCTAssertTrue(kinds.contains(.week), "Week pages are left alone")
        XCTAssertEqual(notebook.colorHex(for: november), "#112233")

        // Applying the same draft again adds nothing.
        let count = notebook.pages(for: november).count
        notebook.applyMonthSettings(draft, for: november, in: context)
        XCTAssertEqual(notebook.pages(for: november).count, count)
    }

    func testAMonthWithEverythingOffStaysEmpty() throws {
        let context = try makeContext()
        let notebook = DefaultContent.makeNotebook(title: "2026", year: 2026, in: context)
        DefaultContent.addDefaultPages(for: november, to: notebook, in: context)

        notebook.applyMonthSettings(MonthSettingsDraft(colorHex: nil, pages: []), for: november, in: context)
        for page in notebook.pages(for: november) { page.markDeleted() } // the Week page
        DefaultContent.addDefaultPages(for: november, to: notebook, in: context)

        XCTAssertTrue(notebook.pages(for: november).isEmpty)
    }

    @MainActor
    func testAddPageGoesWhereChosenAndRenumbers() throws {
        let context = try makeContext()
        let notebook = DefaultContent.makeNotebook(title: "2026", year: 2026, in: context)
        let month = november
        DefaultContent.addDefaultPages(for: month, to: notebook, in: context)

        notebook.addPage(.vacation, to: month, at: 1, in: context)
        let kinds = notebook.pages(for: month).map(\.kind)
        XCTAssertEqual(kinds.prefix(3), [.cover, .vacation, .mood])
        XCTAssertEqual(notebook.pages(for: month).map(\.order), Array(0..<kinds.count))

        notebook.addPage(.goals, to: month, at: 999, in: context)
        XCTAssertEqual(notebook.pages(for: month).last?.kind, .goals)
    }

    @MainActor
    func testSettingsReorderPages() throws {
        let context = try makeContext()
        let notebook = DefaultContent.makeNotebook(title: "2026", year: 2026, in: context)
        DefaultContent.addDefaultPages(for: november, to: notebook, in: context)

        var draft = notebook.monthSettingsDraft(for: november)
        draft.order = Array(draft.order.reversed())
        let expected = notebook.pages(for: november).map(\.kind).reversed().map { $0 }
        notebook.applyMonthSettings(draft, for: november, in: context)

        XCTAssertEqual(notebook.pages(for: november).map(\.kind), expected)
        XCTAssertEqual(notebook.pages(for: november).map(\.order), Array(0..<expected.count))
    }
}
