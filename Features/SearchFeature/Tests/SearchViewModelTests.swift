//
//  SearchViewModelTests.swift
//
//
//  Created by Mohamed Afifi on 2026-09-27.
//

import AnalyticsFake
import QuranResources
import QuranText
import QuranTextKit
import XCTest
@testable import SearchFeature

@MainActor
final class SearchViewModelTests: XCTestCase {
    // MARK: Internal

    override func setUp() async throws {
        try await super.setUp()
        SearchRecentsService.shared.reset()
        databasesURL = FileManager.default.temporaryDirectory
            .appendingPathComponent(UUID().uuidString, isDirectory: true)
        try FileManager.default.createDirectory(at: databasesURL, withIntermediateDirectories: true)
    }

    override func tearDown() async throws {
        SearchRecentsService.shared.reset()
        try? FileManager.default.removeItem(at: databasesURL)
        databasesURL = nil
        try await super.tearDown()
    }

    func test_start_keepsSearchResults_whenViewReappears() async {
        let term = "الرحمن"
        let sut = makeSUT()

        var task = Task { await sut.start() }
        await settle()
        sut.search(for: term)
        await waitUntil { sut.searchResults != nil }
        let results = sut.searchResults
        XCTAssertEqual(results?.isEmpty, false)

        // Leaving the screen cancels the view's task, and returning starts it again.
        task.cancel()
        await task.value
        task = Task { await sut.start() }
        defer { task.cancel() }
        await settle()

        XCTAssertEqual(sut.searchTerm, term)
        XCTAssertEqual(sut.searchResults, results)
    }

    func test_search_doesNotSendSearchTermToAnalytics() async {
        let term = "الرحمن"
        let analytics = AnalyticsLibrarySpy()
        let sut = makeSUT(analytics: analytics)

        let task = Task { await sut.start() }
        defer { task.cancel() }
        await settle()
        sut.search(for: term)
        await waitUntil { sut.searchResults != nil }

        XCTAssertEqual(sut.searchResults?.isEmpty, false)
        XCTAssertTrue(analytics.events.contains { $0.name == "SearchSections" })
        XCTAssertEqual(analytics.events.filter { $0.value.contains(term) }, [])
    }

    func test_search_retriesTheSameTermAfterAFailure() async throws {
        let term = "الرحمن"
        let quranFileURL = databasesURL.appendingPathComponent("quran.db")
        let sut = makeSUT(quranFileURL: quranFileURL)
        let task = Task { await sut.start() }
        defer { task.cancel() }
        await settle()

        // The Quran text file is missing.
        sut.search(for: term)
        await waitUntil { sut.hasFailed }
        try FileManager.default.copyItem(at: QuranResources.quranUthmaniV2Database, to: quranFileURL)
        sut.search(for: term)

        await waitUntil { sut.searchResults != nil }
        XCTAssertEqual(sut.searchResults?.isEmpty, false)
    }

    // MARK: Private

    private var databasesURL: URL!

    private func makeSUT(
        analytics: AnalyticsLibrarySpy = AnalyticsLibrarySpy(),
        quranFileURL: URL = QuranResources.quranUthmaniV2Database
    ) -> SearchViewModel {
        SearchViewModel(
            analytics: analytics,
            searchService: CompositeSearcher(
                databasesURL: databasesURL,
                quranFileURL: quranFileURL
            ),
            navigateTo: { _ in }
        )
    }

    private func settle(iterations: Int = 1000) async {
        for _ in 0 ..< iterations {
            await Task.yield()
        }
    }

    private func waitUntil(
        timeout: TimeInterval = 10,
        condition: @escaping @MainActor () -> Bool,
        file: StaticString = #filePath,
        line: UInt = #line
    ) async {
        let deadline = Date().addingTimeInterval(timeout)
        while Date() < deadline {
            if condition() {
                return
            }
            try? await Task.sleep(nanoseconds: 10_000_000)
        }
        XCTFail("Condition was not met in time", file: file, line: line)
    }
}

private extension SearchViewModel {
    var searchResults: [SearchResults]? {
        switch searchState {
        case .searching, .failed: nil
        case .searchResult(let results): results
        }
    }

    var hasFailed: Bool {
        if case .failed = searchState {
            true
        } else {
            false
        }
    }
}
