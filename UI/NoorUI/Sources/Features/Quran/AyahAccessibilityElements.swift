//
//  AyahAccessibilityElements.swift
//

import Localization
import QuranAnnotations
import QuranGeometry
import QuranKit
import QuranLocalization
import SwiftUI
import UIx

/// Lets VoiceOver read a page drawn as images ayah by ayah, and open an ayah's menu.
///
/// Put it above the page image or lines, and hide those and their markers from accessibility.
public struct AyahAccessibilityElements: View {
    // MARK: Lifecycle

    /// - Parameters:
    ///   - texts: The Arabic text of the ayahs. An ayah without one is read by its name.
    ///   - onActivate: Called with the ayah and its center in global coordinates.
    public init(
        placements: [AyahAccessibilityPlacement],
        texts: [AyahNumber: String],
        bookmarks: [AyahNumber: [ReadingBookmarkIndicator]],
        onActivate: @escaping (AyahNumber, CGPoint) -> Void
    ) {
        self.placements = placements
        self.texts = texts
        self.bookmarks = bookmarks
        self.onActivate = onActivate
    }

    // MARK: Public

    public var body: some View {
        ZStack(alignment: .topLeading) {
            ForEach(Array(placements.enumerated()), id: \.element.ayah) { index, placement in
                let ayah = placement.ayah
                AyahAccessibilityElement(
                    placement: placement,
                    description: AyahAccessibilityDescription(
                        ayah: ayah,
                        text: texts[ayah],
                        bookmarks: bookmarks[ayah, default: []]
                    ),
                    onActivate: { onActivate(ayah, $0) }
                )
                // Reading order, as ayahs that share a line can't be ordered by their frames.
                .accessibilitySortPriority(Double(placements.count - index))
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .accessibilityElement(children: .contain)
        .environment(\.layoutDirection, .leftToRight)
    }

    // MARK: Private

    private let placements: [AyahAccessibilityPlacement]
    private let texts: [AyahNumber: String]
    private let bookmarks: [AyahNumber: [ReadingBookmarkIndicator]]
    private let onActivate: (AyahNumber, CGPoint) -> Void
}

/// Where an ayah is in the page's local coordinate space.
public struct AyahAccessibilityPlacement: Equatable {
    // MARK: Lifecycle

    init(ayah: AyahNumber, lineRects: [CGRect]) {
        self.ayah = ayah
        self.lineRects = lineRects
    }

    // MARK: Public

    /// The placement of each ayah on a line page, in reading order.
    public static func placements(in layout: LinePageLayout) -> [Self] {
        Dictionary(grouping: layout.verseRects, by: \.ayah)
            .sorted { $0.key < $1.key }
            .map { Self(ayah: $0.key, lineRects: $0.value.map(\.rect)) }
    }

    // MARK: Internal

    let ayah: AyahNumber
    let lineRects: [CGRect]

    var frame: CGRect {
        lineRects.reduce(CGRect.null) { $0.union($1) }
    }
}

/// What VoiceOver says for an ayah.
struct AyahAccessibilityDescription: Equatable {
    // MARK: Lifecycle

    init(ayah: AyahNumber, text: String?, bookmarks: [ReadingBookmarkIndicator]) {
        let name = bookmarks.accessibilityLabel(prefixedBy: ayah.localizedName)
        if let text {
            var arabicText = AttributedString(text)
            // Reads it with an Arabic voice in any app language.
            arabicText.languageIdentifier = "ar"
            label = arabicText
            value = name
        } else {
            label = AttributedString(name)
            value = ""
        }
    }

    // MARK: Internal

    let label: AttributedString
    let value: String
}

private struct AyahAccessibilityElement: View {
    let placement: AyahAccessibilityPlacement
    let description: AyahAccessibilityDescription
    let onActivate: (CGPoint) -> Void

    var body: some View {
        let frame = placement.frame
        // Reads the global frame only when activated, so scrolling doesn't redraw the elements.
        GeometryReader { geometry in
            let activate: () -> Void = {
                let globalFrame = geometry.frame(in: .global)
                onActivate(CGPoint(x: globalFrame.midX, y: globalFrame.midY))
            }
            Color.clear
                .contentShape(.accessibility, AyahLinesShape(lineRects: placement.lineRects.map {
                    $0.offsetBy(dx: -frame.minX, dy: -frame.minY)
                }))
                .accessibilityElement()
                .accessibilityLabel(Text(description.label))
                .accessibilityValue(Text(description.value))
                .accessibilityAction { activate() }
                .accessibilityAction(named: Text(l("button.more"))) { activate() }
        }
        .placed(in: frame)
    }
}

/// Outlines only the ayah's own part of its lines, as ayahs often share them.
private struct AyahLinesShape: Shape {
    let lineRects: [CGRect]

    func path(in _: CGRect) -> Path {
        Path { path in
            path.addRects(lineRects)
        }
    }
}
