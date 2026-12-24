import Foundation
import SwiftData
import Testing
@testable import Bezel

@MainActor
struct DocumentGapsTests {
    @Test func listsOnlyOwnedWatchesLackingInvoiceOrWarranty() throws {
        let container = try PersistenceController.makeInMemoryContainer()
        let complete = Watch(brand: "A", model: "Complete")
        let half = Watch(brand: "B", model: "Half")
        let wanted = Watch(brand: "C", model: "Wanted", ownershipStatus: .dream)
        [complete, half, wanted].forEach { container.mainContext.insert($0) }
        for (watch, type) in [(complete, DocumentType.purchaseInvoice), (complete, .warrantyCard), (half, .warrantyCard)] {
            let document = WatchDocument(name: "d", type: type, date: .now)
            container.mainContext.insert(document)
            document.watch = watch
        }
        try container.mainContext.save()
        let gaps = DocumentGaps.gaps(in: [complete, half, wanted])
        #expect(gaps.map(\.watch.model) == ["Half"])
        #expect(gaps.first?.missing == [.purchaseInvoice])
    }
}
