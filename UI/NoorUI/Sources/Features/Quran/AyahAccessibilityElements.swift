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

/// Lets VoiceOver name the ayahs of a page drawn as images, and open an ayah's menu.
///
/// It says each ayah's name and bookmarks, not its text: the Quran is heard through the audio.
/// Put it above the page image or lines, and hide those and their markers from accessibility.
public struct AyahAccessibilityElements: View {
    // MARK: Lifecycle

    /// - Parameter onActivate: Called with the ayah to open its menu.
    public init(
        placements: [AyahAccessibilityPlacement],
        bookmarks: [AyahNumber: [ReadingBookmarkIndicator]],
        onActivate: @escaping (AyahNumber) -> Void
    ) {
        self.placements = placements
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
                    label: bookmarks[ayah, default: []].accessibilityLabel(prefixedBy: ayah.localizedName),
                    onActivate: { onActivate(ayah) }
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
    private let bookmarks: [AyahNumber: [ReadingBookmarkIndicator]]
    private let onActivate: (AyahNumber) -> Void
}

/// Where an ayah is in the page's local coordinate space.
public struct AyahAccessibilityPlacement: Equatable {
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

private struct AyahAccessibilityElement: View {
    let placement: AyahAccessibilityPlacement
    let label: String
    let onActivate: () -> Void

    var body: some View {
        let frame = placement.frame
        Color.clear
            .contentShape(.accessibility, AyahLinesShape(lineRects: placement.lineRects.map {
                $0.offsetBy(dx: -frame.minX, dy: -frame.minY)
            }))
            .accessibilityElement()
            .accessibilityLabel(label)
            .accessibilityAction { onActivate() }
            .accessibilityAction(named: Text(l("button.more"))) { onActivate() }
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
