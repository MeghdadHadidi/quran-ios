//
//  AyahAccessibilityElementsTests.swift
//

import Localization
import QuranAnnotations
import QuranKit
import QuranLocalization
import SwiftUI
import XCTest
@testable import NoorUI

final class AyahAccessibilityElementsTests: XCTestCase {
    func test_description_readsTheTextInArabicThenTheName() {
        let description = AyahAccessibilityDescription(ayah: ayah, text: "الٓمٓ", bookmarks: [])

        XCTAssertEqual(String(description.label.characters), "الٓمٓ")
        XCTAssertEqual(description.label.languageIdentifier, "ar")
        XCTAssertEqual(description.value, ayah.localizedName)
    }

    func test_description_withoutText_readsTheName() {
        let description = AyahAccessibilityDescription(ayah: ayah, text: nil, bookmarks: [])

        XCTAssertEqual(String(description.label.characters), ayah.localizedName)
        XCTAssertNil(description.label.languageIdentifier)
        XCTAssertEqual(description.value, "")
    }

    func test_description_includesReadingBookmarks() {
        let bookmark = ReadingBookmarkIndicator(.teal)
        let description = AyahAccessibilityDescription(ayah: ayah, text: "الٓمٓ", bookmarks: [bookmark])

        XCTAssertEqual(
            description.value,
            [ayah.localizedName, AyahIndicator.readingBookmark(bookmark).accessibilityLabel]
                .joined(separator: l("list.separator"))
        )
    }

    // MARK: Private

    private let ayah = Quran.hafsMadani1405.suras[1].verses[0]
}
