import XCTest
import SwiftData
@testable import DayliCore

@MainActor
final class PersistenceTests: XCTestCase {
    private var container: ModelContainer!
    private var context: ModelContext { container.mainContext }

    override func setUp() async throws {
        container = try DayliStore.makeContainer(inMemory: true)
    }

    func testEachNotebookGetsItsOwnMoodPalette() throws {
        let a = DefaultContent.makeNotebook(title: "2026", year: 2026, in: context)
        let b = DefaultContent.makeNotebook(title: "2027", year: 2027, in: context)
        DefaultContent.seedMoodsIfNeeded(for: a, in: context)
        try context.save()

        XCTAssertEqual(a.activeMoods.map(\.name), DefaultContent.moods.map(\.name))
        XCTAssertEqual(try context.fetchCount(FetchDescriptor<Mood>()), DefaultContent.moods.count * 2)

        // Recoloring one notebook's mood leaves the other notebook alone.
        a.activeMoods[0].colorHex = "#000000"
        XCTAssertEqual(b.activeMoods[0].colorHex, DefaultContent.moods[0].hex)
    }

    func testSoftDeletedMoodStillResolvesForOldEntries() throws {
        let notebook = DefaultContent.makeNotebook(title: "2026", year: 2026, in: context)
        let mood = notebook.activeMoods[1]
        mood.markDeleted()
        XCTAssertFalse(notebook.activeMoods.contains { $0.id == mood.id })
        XCTAssertEqual(notebook.mood(withID: mood.id)?.name, mood.name)
    }

    func testDefaultPagesAreCreatedOncePerMonth() throws {
        let notebook = Notebook(title: "2026", year: 2026)
        context.insert(notebook)
        let november = MonthKey(year: 2026, month: 11)!

        DefaultContent.addDefaultPages(for: november, to: notebook, in: context)
        DefaultContent.addDefaultPages(for: november, to: notebook, in: context)
        try context.save()

        let pages = notebook.pages(for: november)
        XCTAssertEqual(pages.compactMap(\.kind), PageKind.defaultMonthPages)
        XCTAssertTrue(notebook.pages(for: november.next).isEmpty)
    }

    func testSoftDeletedPagesAreHidden() throws {
        let notebook = Notebook(title: "2026", year: 2026)
        context.insert(notebook)
        let month = MonthKey(year: 2026, month: 1)!
        let pages = DefaultContent.addDefaultPages(for: month, to: notebook, in: context)

        pages[0].markDeleted()
        XCTAssertTrue(pages[0].isTombstoned)
        XCTAssertEqual(notebook.pages(for: month).count, PageKind.defaultMonthPages.count - 1)
    }

    func testDeletingNotebookCascades() throws {
        let notebook = Notebook(title: "2026", year: 2026)
        context.insert(notebook)
        let day = DayKey(year: 2026, month: 5, day: 4)!
        context.insert(MoodEntry(day: day, moodID: nil, notebook: notebook))
        try context.save()

        context.delete(notebook)
        try context.save()
        XCTAssertEqual(try context.fetchCount(FetchDescriptor<MoodEntry>()), 0)
    }

    func testPagePayloadRoundTrips() throws {
        struct VacationInfo: Codable, Equatable { var place: String; var start: DayKey }
        let page = Page(kind: .vacation, month: MonthKey(year: 2026, month: 7)!, order: 6, notebook: nil)
        context.insert(page)
        let info = VacationInfo(place: "Lisbon", start: DayKey(year: 2026, month: 7, day: 12)!)
        try page.setPayload(info)
        XCTAssertEqual(page.decodePayload(VacationInfo.self), info)
    }

    func testUnknownPageKindIsTolerated() {
        let page = Page(kind: .cover, month: MonthKey(year: 2026, month: 1)!, order: 0, notebook: nil)
        page.kindRaw = "somethingFromTheFuture"
        XCTAssertNil(page.kind)
    }

    func testDayKeyQueriesMatchByString() throws {
        let notebook = Notebook(title: "2026", year: 2026)
        context.insert(notebook)
        for day in MonthKey(year: 2026, month: 3)!.days.prefix(5) {
            context.insert(MoodEntry(day: day, moodID: nil, notebook: notebook))
        }
        try context.save()

        let from = "2026-03-02", to = "2026-03-04"
        let descriptor = FetchDescriptor<MoodEntry>(
            predicate: #Predicate<MoodEntry> { $0.dayRaw >= from && $0.dayRaw <= to && $0.deletedAt == nil }
        )
        XCTAssertEqual(try context.fetchCount(descriptor), 3)
    }

    func testAssetStoreSavesLoadsAndDeletes() throws {
        let store = try AssetStore.inMemory(container: container)
        let id = try store.save(Data([1, 2, 3]), kind: .drawing)
        XCTAssertEqual(store.load(id, kind: .drawing), Data([1, 2, 3]))
        store.delete(id, kind: .drawing)
        XCTAssertFalse(store.exists(id, kind: .drawing))
    }
}

@MainActor
final class CalendarVisibilityTests: XCTestCase {
    func testHidingIsPerNotebook() throws {
        let container = try DayliStore.makeContainer(inMemory: true)
        let context = container.mainContext
        let work = CalendarKey(sourceTitle: "iCloud", calendarTitle: "Work")
        let a = DefaultContent.makeNotebook(title: "2026", year: 2026, in: context)
        let b = DefaultContent.makeNotebook(title: "Travel", year: 2026, in: context)

        a.setCalendar(work, hidden: true)
        XCTAssertTrue(a.isCalendarHidden(work))
        XCTAssertFalse(b.isCalendarHidden(work))
        XCTAssertFalse(a.isCalendarHidden(CalendarKey(sourceTitle: "Gmail", calendarTitle: "Work")))

        a.setCalendar(work, hidden: false)
        XCTAssertFalse(a.isCalendarHidden(work))
    }
}
