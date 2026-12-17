import XCTest
@testable import DayliCore

final class CoverTests: XCTestCase {
    func testUnknownChoicesFallBack() throws {
        let json = Data(#"{"letteringRaw":"neon","guideRaw":"dragon"}"#.utf8)
        let settings = try JSONDecoder().decode(CoverPageSettings.self, from: json)
        XCTAssertEqual(settings.lettering, .script)
        XCTAssertEqual(settings.guide, .off)
        XCTAssertNil(settings.paperHex)
    }

    func testBlankTitlePrintsTheMonth() {
        let march = MonthKey(rawValue: "2027-03")!
        XCTAssertEqual(CoverPageSettings().title(for: march), march.name())
        var settings = CoverPageSettings()
        settings.customTitle = "   "
        XCTAssertEqual(settings.title(for: march), march.name())
        settings.customTitle = " Spring! "
        XCTAssertEqual(settings.title(for: march), "Spring!")
    }

    func testDrawingIDIsPerNotebookAndMonth() {
        let notebook = UUID()
        let march = AssetIDs.coverDrawingID(forNotebook: notebook, month: MonthKey(rawValue: "2027-03")!)
        XCTAssertEqual(march, AssetIDs.coverDrawingID(forNotebook: notebook, month: MonthKey(rawValue: "2027-03")!))
        XCTAssertNotEqual(march, AssetIDs.coverDrawingID(forNotebook: notebook, month: MonthKey(rawValue: "2027-04")!))
    }

    func testPageKeepsItsShapeAndIsCentered() {
        for size in [CGSize(width: 361, height: 600), CGSize(width: 1000, height: 1100), CGSize(width: 900, height: 500)] {
            let rect = CoverLayout.pageRect(in: size)
            XCTAssertEqual(rect.width / rect.height, CoverLayout.designSize.width / CoverLayout.designSize.height, accuracy: 0.001)
            XCTAssertEqual(rect.midX, size.width / 2, accuracy: 0.5)
            XCTAssertEqual(rect.midY, size.height / 2, accuracy: 0.5)
        }
    }
}
