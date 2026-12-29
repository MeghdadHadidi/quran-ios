//
//  TranslationSearcher.swift
//
//
//  Created by Mohamed Afifi on 2021-11-17.
//

import QuranKit
import QuranText
import TranslationService
import VerseTextPersistence
import VLogging

struct TranslationSearcher: Searcher {
    // MARK: Internal

    let localTranslationRetriever: LocalTranslationsRetriever
    let versePersistenceBuilder: (Translation) -> any TranslationVerseTextPersistence

    func autocomplete(term: SearchTerm, quran: Quran) async throws -> [SearchText] {
        let translations = try await getDownloadedTranslations()
        for translation in translations {
            let persistence = versePersistenceBuilder(translation)
            let persistenceSearcher = PersistenceSearcher<String>(
                versePersistence: persistence,
                source: .translation(translation)
            )
            do {
                let results = try await persistenceSearcher.autocomplete(term: term, quran: quran)
                if !results.isEmpty {
                    return results
                }
            } catch {
                try Task.checkCancellation()
                logFailure(of: translation)
            }
        }
        return []
    }

    func prepareSearch() async {
        // One at a time, to keep memory low.
        for translation in (try? await getDownloadedTranslations()) ?? [] {
            try? await versePersistenceBuilder(translation).prepareSearch()
        }
    }

    /// Skips translations that can't be searched, such as ones with a corrupt file, and throws only if all of them can't.
    func search(for term: SearchTerm, quran: Quran) async throws -> [SearchResults] {
        let translations = try await getDownloadedTranslations()
        let results = await withTaskGroup(of: IndexedResult.self) { group in
            for (index, translation) in translations.enumerated() {
                let persistence = versePersistenceBuilder(translation)
                group.addTask {
                    let persistenceSearcher = PersistenceSearcher<String>(
                        versePersistence: persistence,
                        source: .translation(translation)
                    )
                    do {
                        return (index, .success(try await persistenceSearcher.search(for: term, quran: quran)))
                    } catch {
                        return (index, .failure(error))
                    }
                }
            }
            var results = [Result<[SearchResults], Error>](repeating: .success([]), count: translations.count)
            for await (index, translationResults) in group {
                results[index] = translationResults
            }
            return results
        }
        try Task.checkCancellation()

        var searchResults: [SearchResults] = []
        var firstError: Error?
        var failures = 0
        for (translation, result) in zip(translations, results) {
            switch result {
            case .success(let translationResults):
                searchResults += translationResults
            case .failure(let error):
                logFailure(of: translation)
                firstError = firstError ?? error
                failures += 1
            }
        }
        if let firstError, failures == translations.count {
            throw firstError
        }
        return searchResults
    }

    // MARK: Private

    private typealias IndexedResult = (index: Int, result: Result<[SearchResults], Error>)

    /// Leaves out the error, which could carry the search text.
    private func logFailure(of translation: Translation) {
        logger.error("Search: couldn't search translation \(translation.id)")
    }

    private func getDownloadedTranslations() async throws -> [Translation] {
        let translations = try await localTranslationRetriever.getLocalTranslations()
        return translations.filter(\.isDownloaded)
    }
}
