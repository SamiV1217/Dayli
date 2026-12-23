import XCTest
import SwiftData
@testable import DayliCore

@MainActor
final class TrackerTests: XCTestCase {
    private var container: ModelContainer!
    private var context: ModelContext!
    private var notebook: Notebook!
    private let day = DayKey(year: 2026, month: 3, day: 5)!

    override func setUpWithError() throws {
        container = try DayliStore.makeContainer(inMemory: true)
        context = container.mainContext
        notebook = DefaultContent.makeNotebook(title: "2026", year: 2026, in: context)
    }

    private func makeTracker(_ name: String = "Water", order: Int = 0) -> Tracker {
        let tracker = Tracker(name: name, levelColorHexes: TrackerPalette.all[0].hexes, order: order, notebook: notebook)
        context.insert(tracker)
        return tracker
    }

    func testTapsCycleThroughLevelsAndBackToNone() {
        var level = 0
        var seen: [Int] = []
        for _ in 0..<5 { level = TrackerLevel.next(after: level); seen.append(level) }
        XCTAssertEqual(seen, [1, 2, 3, 0, 1])
    }

    func testSettingAndClearingADay() {
        let tracker = makeTracker()
        XCTAssertEqual(tracker.level(on: day), 0)
        tracker.setLevel(2, on: day, in: context)
        XCTAssertEqual(tracker.level(on: day), 2)
        tracker.setLevel(3, on: day, in: context)
        XCTAssertEqual(tracker.level(on: day), 3)
        XCTAssertEqual((tracker.entries ?? []).filter { $0.deletedAt == nil }.count, 1)
        tracker.setLevel(0, on: day, in: context)
        XCTAssertEqual(tracker.level(on: day), 0)
    }

    func testDaysLoggedCountsMonthAndYear() {
        let tracker = makeTracker()
        tracker.setLevel(1, on: day, in: context)
        tracker.setLevel(1, on: DayKey(year: 2026, month: 3, day: 6)!, in: context)
        tracker.setLevel(1, on: DayKey(year: 2026, month: 4, day: 1)!, in: context)
        XCTAssertEqual(tracker.daysLogged(inMonth: MonthKey(year: 2026, month: 3)!), 2)
        XCTAssertEqual(tracker.daysLogged(inYear: 2026), 3)
        XCTAssertEqual(tracker.daysLogged(inYear: 2025), 0)
    }

    func testTrackersAreOrderedAndSkipDeleted() {
        let second = makeTracker("Reading", order: 1)
        let first = makeTracker("Water", order: 0)
        let removed = makeTracker("Gone", order: 2)
        removed.markDeleted()
        XCTAssertEqual(notebook.activeTrackers.map(\.id), [first.id, second.id])
    }

    func testSameDayEntriesFromTwoDevicesKeepTheLatest() {
        let tracker = makeTracker()
        let older = TrackerEntry(day: day, level: 1, tracker: tracker)
        older.updatedAt = Date(timeIntervalSince1970: 1_000)
        let newer = TrackerEntry(day: day, level: 3, tracker: tracker)
        newer.updatedAt = Date(timeIntervalSince1970: 2_000)
        [older, newer].forEach(context.insert)

        XCTAssertEqual(DuplicateResolver.resolve(in: context), 1)
        XCTAssertTrue(older.isTombstoned)
        XCTAssertEqual(tracker.level(on: day), 3)
    }

    func testKeyLabelsFallBackToLevelNumbers() {
        let tracker = Tracker(name: "Move", levelColorHexes: TrackerPalette.all[0].hexes, order: 0, notebook: nil)
        XCTAssertEqual(tracker.keyLabel(for: 2), "Level 2")

        tracker.setKeyLabels(["  Walked ", "", "Ran"])
        XCTAssertEqual(tracker.keyLabel(for: 1), "Walked")
        XCTAssertEqual(tracker.keyLabel(for: 2), "Level 2")
        XCTAssertEqual(tracker.keyLabel(for: 3), "Ran")
    }

    func testBannerStyleFallsBackToSwallowtail() {
        let tracker = Tracker(name: "Move", levelColorHexes: TrackerPalette.all[0].hexes, order: 0, notebook: nil)
        XCTAssertEqual(tracker.bannerStyle, .swallowtail)

        tracker.bannerStyle = .tape
        XCTAssertEqual(tracker.bannerStyleRaw, "tape")

        // A style from a newer version of the app must not break this one.
        tracker.bannerStyleRaw = "confetti"
        XCTAssertEqual(tracker.bannerStyle, .swallowtail)
        XCTAssertFalse(TrackerBannerStyle.templates.contains(.drawn))
    }

    func testBannerDrawingIDsAreStableAndPerTracker() {
        let a = UUID(), b = UUID()
        let drawingA = AssetIDs.trackerBannerDrawingID(forTracker: a)
        XCTAssertEqual(drawingA, AssetIDs.trackerBannerDrawingID(forTracker: a))
        XCTAssertNotEqual(drawingA, AssetIDs.trackerBannerDrawingID(forTracker: b))
        XCTAssertNotEqual(drawingA, AssetIDs.thumbnailID(forDrawing: drawingA))
    }

    func testMonthPageDaysStayApartFromTheYearGrid() {
        let tracker = makeTracker()
        let day = DayKey(year: 2027, month: 3, day: 9)!
        let pageA = UUID(), pageB = UUID()

        tracker.setLevel(2, on: day, in: context)
        tracker.setLevel(3, on: day, page: pageA, in: context)

        XCTAssertEqual(tracker.level(on: day), 2)
        XCTAssertEqual(tracker.level(on: day, page: pageA), 3)
        XCTAssertEqual(tracker.level(on: day, page: pageB), 0)
        // Only the year grid counts toward the year total.
        XCTAssertEqual(tracker.daysLogged(inYear: 2027), 1)

        tracker.setLevel(0, on: day, page: pageA, in: context)
        XCTAssertEqual(tracker.level(on: day, page: pageA), 0)
        XCTAssertEqual(tracker.level(on: day), 2)
    }

    func testResolverKeepsYearAndMonthPageEntriesForTheSameDay() {
        let tracker = makeTracker()
        let day = DayKey(year: 2027, month: 3, day: 9)!
        let yearEntry = TrackerEntry(day: day, level: 1, tracker: tracker)
        let pageEntry = TrackerEntry(day: day, level: 2, tracker: tracker, pageID: UUID())
        [yearEntry, pageEntry].forEach(context.insert)

        XCTAssertEqual(DuplicateResolver.resolve(in: context), 0)
        XCTAssertFalse(yearEntry.isTombstoned)
        XCTAssertFalse(pageEntry.isTombstoned)
    }

    func testPageLookOverridesOnlyWhatItSets() throws {
        let tracker = makeTracker()
        tracker.setKeyLabels(["Walked", "Ran", ""])
        var settings = TrackersPageSettings()

        // Nothing set: the page follows the tracker.
        XCTAssertEqual(settings.colorHexes(for: tracker), tracker.levelColorHexes)
        XCTAssertEqual(settings.keyLabel(for: 1, tracker: tracker), "Walked")

        settings.setLook(TrackerLook(levelColorHexes: TrackerPalette.all[1].hexes, labels: [" ", "Sprint", ""]), for: tracker)
        XCTAssertEqual(settings.colorHexes(for: tracker), TrackerPalette.all[1].hexes)
        XCTAssertEqual(settings.keyLabel(for: 1, tracker: tracker), "Walked")   // blank follows the tracker
        XCTAssertEqual(settings.keyLabel(for: 2, tracker: tracker), "Sprint")
        XCTAssertEqual(settings.keyLabel(for: 3, tracker: tracker), "Level 3")
        // The tracker itself is untouched.
        XCTAssertEqual(tracker.levelColorHexes, TrackerPalette.all[0].hexes)

        // A look that matches the tracker is forgotten rather than stored.
        settings.setLook(TrackerLook(), for: tracker)
        XCTAssertTrue(settings.looks.isEmpty)
    }

    func testPageSettingsRoundTripThroughThePayload() throws {
        let tracker = makeTracker()
        let page = Page(kind: .trackers, month: MonthKey(year: 2027, month: 1)!, order: 0, notebook: notebook)
        context.insert(page)
        var settings = page.trackersSettings
        settings.setLook(TrackerLook(levelColorHexes: TrackerPalette.all[3].hexes, labels: ["", "Hard", ""]), for: tracker)
        try page.setPayload(settings)

        XCTAssertEqual(page.trackersSettings.colorHexes(for: tracker), TrackerPalette.all[3].hexes)
        XCTAssertEqual(page.trackersSettings.keyLabel(for: 2, tracker: tracker), "Hard")
    }

    func testPaletteNamesMatchStoredColors() {
        XCTAssertEqual(TrackerPalette.named(for: TrackerPalette.all[2].hexes)?.name, "Pink")
        XCTAssertNil(TrackerPalette.named(for: ["#000000", "#111111", "#222222"]))
    }
}
