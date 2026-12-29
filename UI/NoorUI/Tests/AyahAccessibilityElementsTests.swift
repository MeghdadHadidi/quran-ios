//
//  AyahAccessibilityElementsTests.swift
//

import AccessibilityTestSupport
import Localization
import QuranAnnotations
import QuranKit
import QuranLocalization
import SwiftUI
import XCTest
@testable import NoorUI

@MainActor
final class AyahAccessibilityElementsTests: XCTestCase {
    // MARK: Internal

    func test_elements_nameTheAyahsInReadingOrder() {
        XCTAssertEqual(labels(bookmarks: [:]), ayahs.map(\.localizedName))
    }

    func test_elements_includeReadingBookmarks() {
        let bookmark = ReadingBookmarkIndicator(.teal)

        let labels = labels(bookmarks: [ayahs[1]: [bookmark]])

        XCTAssertEqual(labels, [
            ayahs[0].localizedName,
            [ayahs[1].localizedName, AyahIndicator.readingBookmark(bookmark).accessibilityLabel]
                .joined(separator: l("list.separator")),
        ])
    }

    func test_activatingAnElement_opensItsAyah() {
        var activated: [AyahNumber] = []
        let host = HostedAccessibilityElements(view(bookmarks: [:]) { activated.append($0) })
        defer { host.close() }

        XCTAssertEqual(host.elements.last?.accessibilityActivate(), true)

        XCTAssertEqual(activated, [ayahs[1]])
    }

    // MARK: Private

    private let ayahs = Array(Quran.hafsMadani1405.suras[1].verses.prefix(2))

    private func labels(bookmarks: [AyahNumber: [ReadingBookmarkIndicator]]) -> [String?] {
        let host = HostedAccessibilityElements(view(bookmarks: bookmarks) { _ in })
        defer { host.close() }
        return host.elements.map(\.accessibilityLabel)
    }

    /// Two ayahs that share a line, the first on its right half.
    private func view(
        bookmarks: [AyahNumber: [ReadingBookmarkIndicator]],
        onActivate: @escaping (AyahNumber) -> Void
    ) -> some View {
        AyahAccessibilityElements(
            placements: [
                AyahAccessibilityPlacement(ayah: ayahs[0], lineRects: [CGRect(x: 150, y: 0, width: 150, height: 40)]),
                AyahAccessibilityPlacement(ayah: ayahs[1], lineRects: [CGRect(x: 0, y: 0, width: 150, height: 40)]),
            ],
            bookmarks: bookmarks,
            onActivate: onActivate
        )
        .frame(width: 300, height: 40)
    }
}
