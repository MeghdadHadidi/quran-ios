import Foundation
import QuranResources
import QuranTextKit

/// Reads the bundled Quran text, or the file at `quranFileURL`.
func makeTextService(quranFileURL: URL = QuranResources.quranUthmaniV2Database) -> QuranTextDataService {
    QuranTextDataService(databasesURL: FileManager.default.temporaryDirectory, quranFileURL: quranFileURL)
}
