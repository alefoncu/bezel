import Foundation

struct ServiceHit: Identifiable {
    let watch: Watch
    let record: ServiceRecord
    var id: UUID { record.id }
}

struct DocumentHit: Identifiable {
    let watch: Watch
    let document: WatchDocument
    var id: UUID { document.id }
}

struct SearchResults {
    var watches: [Watch] = []
    var services: [ServiceHit] = []
    var documents: [DocumentHit] = []

    var isEmpty: Bool { watches.isEmpty && services.isEmpty && documents.isEmpty }
}

/// Searches watches and the records that belong to them, grouped by kind.
enum GlobalSearch {
    static func results(in watches: [Watch], query: String) -> SearchResults {
        let query = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !query.isEmpty else { return SearchResults() }
        var results = SearchResults()

        for watch in watches {
            let fields = [watch.brand, watch.model, watch.reference, watch.serialNumber, watch.nickname, watch.notes]
            if fields.contains(where: { $0?.localizedStandardContains(query) == true }) {
                results.watches.append(watch)
            }
            for record in watch.allServiceRecords
            where record.serviceProvider.localizedStandardContains(query)
                || record.descriptionText.localizedStandardContains(query)
                || record.notes.localizedStandardContains(query) {
                results.services.append(ServiceHit(watch: watch, record: record))
            }
            for document in watch.allDocuments
            where document.name.localizedStandardContains(query) || document.notes.localizedStandardContains(query) {
                results.documents.append(DocumentHit(watch: watch, document: document))
            }
        }
        return results
    }
}
