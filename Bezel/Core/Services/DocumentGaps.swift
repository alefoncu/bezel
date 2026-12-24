import Foundation

/// Which owned watches lack the two papers that prove they're yours: the purchase invoice and the warranty card.
@MainActor
enum DocumentGaps {
    static let essential: [DocumentType] = [.purchaseInvoice, .warrantyCard]

    struct Gap: Identifiable {
        let watch: Watch
        let missing: [DocumentType]
        var id: UUID { watch.id }
    }

    static func gaps(in watches: [Watch]) -> [Gap] {
        watches.filter { $0.ownershipStatus == .owned }.compactMap { watch in
            let present = Set(watch.allDocuments.map(\.type))
            let missing = essential.filter { !present.contains($0) }
            return missing.isEmpty ? nil : Gap(watch: watch, missing: missing)
        }
        .sorted { $0.watch.displayName.localizedStandardCompare($1.watch.displayName) == .orderedAscending }
    }
}
