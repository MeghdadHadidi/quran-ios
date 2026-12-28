//
//  ContentLoadFailureTests.swift
//

import AnnotationsService
import ImageService
import QuranKit
import ReadingService
import TestResources
import XCTest
@testable import QuranImageFeature

@MainActor
final class ContentLoadFailureTests: XCTestCase {
    // MARK: Internal

    override func setUp() async throws {
        try await super.setUp()
        previousReading = ReadingPreferences.shared.reading
        directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
    }

    override func tearDown() async throws {
        ReadingPreferences.shared.reading = previousReading
        try? FileManager.default.removeItem(at: directory)
        try await super.tearDown()
    }

    func test_pageImage_failsUntilItsImageLoads() async throws {
        let reading = Reading.hafs_1405
        ReadingPreferences.shared.reading = reading
        let sut = ContentImageViewModel(
            reading: reading,
            page: reading.quran.pages[603],
            imageDataService: ImageDataService(
                ayahInfoDatabase: TestResources.resourceURL("hafs_1405_ayahinfo.db"),
                imagesURL: directory,
                ayahMarkerURL: nil
            ),
            overlayService: VerseOverlayService(),
            textService: makeTextService()
        )

        await sut.loadImagePage()
        XCTAssertTrue(sut.loadFailed)

        try FileManager.default.copyItem(
            at: TestResources.testDataURL.appendingPathComponent("images/page604.png"),
            to: directory.appendingPathComponent("page604.png")
        )
        await sut.loadImagePage()

        XCTAssertFalse(sut.loadFailed)
        XCTAssertNotNil(sut.imagePage)
    }

    func test_linePage_failsWithoutItsAssets() async throws {
        let reading = Reading.hafs_1441
        let metrics = try XCTUnwrap(reading.linePageMetrics)
        let sut = ContentLineViewModel(
            reading: reading,
            page: reading.quran.pages[0],
            linePageAssetService: LinePageAssetService(
                readingDirectory: directory, metrics: metrics, quran: reading.quran, ayahMarkerURL: nil
            ),
            overlayService: VerseOverlayService(),
            textService: makeTextService()
        )

        await sut.loadLinePage()

        XCTAssertTrue(sut.loadFailed)
    }

    // MARK: Private

    private var previousReading = Reading.hafs_1405
    private var directory: URL!
}
