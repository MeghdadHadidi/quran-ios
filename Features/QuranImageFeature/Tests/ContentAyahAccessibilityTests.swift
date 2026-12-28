//
//  ContentAyahAccessibilityTests.swift
//

import AnnotationsService
import ImageService
import QuranKit
import TestResources
import XCTest
@testable import QuranImageFeature

@MainActor
final class ContentAyahAccessibilityTests: XCTestCase {
    func test_pageImage_loadsTheTextOfEveryAyah() async {
        let page = Reading.hafs_1405.quran.pages[603]
        let sut = ContentImageViewModel(
            reading: .hafs_1405,
            page: page,
            imageDataService: ImageDataService(
                ayahInfoDatabase: TestResources.resourceURL("hafs_1405_ayahinfo.db"),
                imagesURL: TestResources.testDataURL.appendingPathComponent("images"),
                ayahMarkerURL: nil
            ),
            overlayService: VerseOverlayService(),
            textService: makeTextService()
        )

        await sut.loadAyahTexts()

        XCTAssertEqual(Set(sut.ayahTexts.keys), Set(page.verses))
        XCTAssertFalse(sut.ayahTexts.values.contains(""))
    }

    func test_linePage_loadsTheTextAndPlacesUnhighlightedAyahs() async throws {
        let reading = Reading.hafs_1441
        let page = reading.quran.pages[0]
        let metrics = try XCTUnwrap(reading.linePageMetrics)
        let root = try makeLinePageFiles(metrics: metrics)
        defer { try? FileManager.default.removeItem(at: root) }
        let sut = ContentLineViewModel(
            reading: reading,
            page: page,
            linePageAssetService: LinePageAssetService(
                readingDirectory: root, metrics: metrics, quran: reading.quran, ayahMarkerURL: nil
            ),
            overlayService: VerseOverlayService(),
            textService: makeTextService()
        )

        await sut.loadLinePage()
        await sut.loadAyahTexts()

        let layout = try XCTUnwrap(sut.layout(for: CGSize(width: 400, height: 800), showHeaderFooter: false))
        XCTAssertTrue(layout.highlightRects.isEmpty)
        XCTAssertEqual(Set(layout.verseRects.map(\.ayah)), Set(sut.geometryData.highlightSpans.map(\.ayah)))
        XCTAssertFalse(layout.verseRects.isEmpty)
        XCTAssertEqual(Set(sut.ayahTexts.keys), Set(page.verses))
    }

    func test_failedTexts_leaveThePageWithoutThem() async {
        let missingFile = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        let sut = ContentImageViewModel(
            reading: .hafs_1405,
            page: Reading.hafs_1405.quran.pages[603],
            imageDataService: ImageDataService(
                ayahInfoDatabase: TestResources.resourceURL("hafs_1405_ayahinfo.db"),
                imagesURL: TestResources.testDataURL.appendingPathComponent("images"),
                ayahMarkerURL: nil
            ),
            overlayService: VerseOverlayService(),
            textService: makeTextService(quranFileURL: missingFile)
        )

        await sut.loadAyahTexts()

        XCTAssertTrue(sut.ayahTexts.isEmpty)
        XCTAssertFalse(sut.loadFailed)
    }
}
