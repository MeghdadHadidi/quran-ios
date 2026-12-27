//
//  AudioBannerPlaybackTests.swift
//

import AdvancedAudioOptionsFeature
import AnalyticsFake
import BatchDownloaderFake
import NetworkSupport
import NetworkSupportFake
import QueuePlayer
import QuranAudio
import QuranKit
import ReciterListFeature
import ReciterService
import ReciterServiceFake
import SystemDependenciesFake
import Utilities
import XCTest
@testable import AudioBannerFeature
@testable import NoorUI
@testable import QuranAudioKit

@MainActor
final class AudioBannerPlaybackTests: XCTestCase {
    // MARK: Internal

    override func setUp() async throws {
        try await super.setUp()
        Reciter.cleanUpAudio()
        previousStreamingEnabled = AudioPreferences.shared.streamingEnabled
        AudioPreferences.shared.streamingEnabled = false
        ReciterPreferences.shared.reset()
        downloadsContext = BatchDownloaderFake.makeContext()
        player = QueuingPlayerSpy()
    }

    override func tearDown() async throws {
        AudioPreferences.shared.streamingEnabled = previousStreamingEnabled
        ReciterPreferences.shared.reset()
        Reciter.cleanUpAudio()
        player = nil
        session = nil
        downloadsContext = nil
        try await super.tearDown()
    }

    func test_play_playsOnceItsDownloadCompletes() async throws {
        let sut = await makeSUT(reciter: .gappedReciter)
        try createAudioFiles(for: quran.firstVerse)

        play(downloadedVerse, with: sut)
        let download = try await nextDownload()
        XCTAssertTrue(sut.isDownloading)
        XCTAssertEqual(player.requests, [])
        try await complete(download)

        await waitUntil { sut.isPlaying }
        XCTAssertEqual(player.requests.count, 1)
    }

    func test_play_duringAnotherDownloadPlaysOnlyTheNewerOne() async throws {
        let sut = await makeSUT(reciter: .gappedReciter)
        try createAudioFiles(for: quran.firstVerse)
        try createAudioFiles(for: newerVerse)

        play(downloadedVerse, with: sut)
        let download = try await nextDownload()
        play(newerVerse, with: sut)
        await waitUntil { sut.isPlaying }
        try await complete(download)
        // Long enough for the first download to have started playing.
        try await Task.sleep(nanoseconds: 300_000_000)

        XCTAssertTrue(sut.isPlaying)
        XCTAssertEqual(player.requests.count, 1)
        XCTAssertEqual(player.requests.last?.files.last?.url, localURL(of: newerVerse))
    }

    func test_cancelDownload_stopsWithoutPlayingOrShowingAnError() async throws {
        let sut = await makeSUT(reciter: .gappedReciter)
        try createAudioFiles(for: quran.firstVerse)

        play(downloadedVerse, with: sut)
        _ = try await nextDownload()
        await sut.cancelDownload()
        try await Task.sleep(nanoseconds: 300_000_000)

        XCTAssertTrue(sut.isStopped)
        XCTAssertNil(sut.error)
        XCTAssertEqual(player.requests, [])
    }

    func test_streaming_reportsAFailedTimingDownload() async throws {
        AudioPreferences.shared.streamingEnabled = true
        let sut = await makeSUT(reciter: .gaplessReciter)

        play(downloadedVerse, with: sut)
        let download = try await nextDownload()
        session.failDownloadTask(download, error: URLError(.notConnectedToInternet))

        await waitUntil { sut.error != nil }
        XCTAssertTrue(sut.error is NetworkError, "\(String(describing: sut.error))")
        XCTAssertTrue(sut.isStopped)
        XCTAssertEqual(player.requests, [])
    }

    // MARK: Private

    private let quran = Quran.hafsMadani1405
    private var previousStreamingEnabled = false
    private var downloadsContext: BatchDownloaderTestContext!
    private var session: NetworkSessionFake!
    private var player: QueuingPlayerSpy!

    /// A verse that needs a download before it plays.
    private var downloadedVerse: AyahNumber { quran.suras[0].verses[1] }
    private var newerVerse: AyahNumber { quran.suras[111].verses[0] }

    private func makeSUT(reciter: Reciter) async -> AudioBannerViewModel {
        let (downloadManager, session) = await downloadsContext.makeDownloader()
        self.session = session
        let bundle = SystemBundleFake()
        bundle.arrays["reciters.plist"] = [reciter.toPlistDictionary()] as NSArray
        ReciterPreferences.shared.lastSelectedReciterId = reciter.id
        let icon = AppIconOption(
            id: "primary",
            alternateIconName: nil,
            name: "primary",
            previewImageName: "primary",
            artworkImageName: "primary",
            accent: AppIconAccent(light: .black, dark: .white, onDark: .black)
        )
        let sut = AudioBannerViewModel(
            analytics: AnalyticsLibrarySpy(),
            reciterRetreiver: ReciterDataRetriever(bundle: bundle),
            recentRecitersService: RecentRecitersService(),
            audioPlayer: QuranAudioPlayer(player: player),
            appIconService: AppIconService(
                catalog: AppIconCatalog(sections: [.init(id: "all", title: "All", previewSize: .large, options: [icon])]),
                iconAccess: AlternateIconAccessFake(),
                bundle: SystemBundleFake()
            ),
            downloader: QuranAudioDownloader(baseURL: baseURL, downloader: downloadManager),
            reciterListBuilder: ReciterListBuilder(),
            advancedAudioOptionsBuilder: AdvancedAudioOptionsBuilder()
        )
        await sut.start()
        return sut
    }

    private let baseURL = URL(string: "http://example.com")!

    private func play(_ verse: AyahNumber, with sut: AudioBannerViewModel) {
        sut.play(from: verse, to: verse, repeatVerses: false)
    }

    private func localURL(of verse: AyahNumber) -> URL? {
        Reciter.gappedReciter
            .audioFiles(baseURL: baseURL, from: verse, to: verse)
            .map(\.local.url)
            .first { $0.lastPathComponent == "\(verse.sura.suraNumber.as3DigitString())\(verse.ayah.as3DigitString()).mp3" }
    }

    /// Creates the gapped reciter's files for `verse`, which include the first verse of the Quran.
    private func createAudioFiles(for verse: AyahNumber) throws {
        for file in Reciter.gappedReciter.audioFiles(baseURL: baseURL, from: verse, to: verse) {
            let url = file.local.url
            try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
            try Data().write(to: url)
        }
    }

    private func nextDownload() async throws -> SessionTask {
        await waitUntil { !self.session.downloads.isEmpty }
        return try XCTUnwrap(session.downloads.first)
    }

    private func complete(_ download: SessionTask) async throws {
        let location = try downloadsContext.createTextFile(at: "audio.mp3", content: "audio")
        await session.completeDownloadTask(download, location: location, totalBytes: 100, progressLoops: 2)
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

/// Records the requests it's asked to play, without playing audio.
@MainActor
private final class QueuingPlayerSpy: QueuingPlayer {
    var actions: QueuePlayerActions?
    private(set) var requests: [AudioRequest] = []

    func play(request: AudioRequest, rate: Float) {
        requests.append(request)
    }

    func pause() { }
    func resume() { }
    func stop() { }
    func stepForward() { }
    func stepBackward() { }
    func setRate(_ rate: Float) { }
}

private extension AudioBannerViewModel {
    var isPlaying: Bool {
        if case .playing(paused: false, _) = audioBannerState {
            true
        } else {
            false
        }
    }

    var isDownloading: Bool {
        if case .downloading = audioBannerState {
            true
        } else {
            false
        }
    }

    var isStopped: Bool {
        if case .readyToPlay = audioBannerState {
            true
        } else {
            false
        }
    }
}
