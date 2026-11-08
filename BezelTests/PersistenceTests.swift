import Foundation
import SwiftData
import Testing
@testable import Bezel

@MainActor
struct PersistenceTests {
    /// The container must outlive its context, so both are returned.
    private func makeSample() throws -> (container: ModelContainer, context: ModelContext) {
        let container = try PersistenceController.makeInMemoryContainer()
        try SampleData.populate(container.mainContext)
        return (container, container.mainContext)
    }

    @Test func sampleDataPopulatesEveryEntity() throws {
        let sample = try makeSample()
        let context = sample.context
        defer { withExtendedLifetime(sample.container) {} }
        let watches = try context.fetch(FetchDescriptor<Watch>())
        #expect(watches.filter { $0.ownershipStatus == .owned }.count == 7)
        #expect(watches.filter { $0.ownershipStatus == .dream }.count == 2)
        #expect(try context.fetchCount(FetchDescriptor<PricePoint>()) > 100)
        #expect(try context.fetchCount(FetchDescriptor<TimingSession>()) == 35)
        #expect(try context.fetchCount(FetchDescriptor<TimingMeasurement>()) > 50)
        #expect(try context.fetchCount(FetchDescriptor<ServiceRecord>()) == 3)
        #expect(try context.fetchCount(FetchDescriptor<WearLog>()) > 100)
        #expect(try context.fetchCount(FetchDescriptor<DreamWatchMetadata>()) == 2)
    }

    @Test func deletingAWatchRemovesItsRecords() throws {
        let sample = try makeSample()
        let context = sample.context
        defer { withExtendedLifetime(sample.container) {} }
        let watches = try context.fetch(FetchDescriptor<Watch>())
        let target = try #require(watches.first { $0.reference == "126610LV" })
        context.delete(target)
        try context.save()
        #expect(try context.fetch(FetchDescriptor<Watch>()).count == 8)
        #expect(try context.fetch(FetchDescriptor<TimingSession>()).count == 30)
        #expect(try context.fetch(FetchDescriptor<WatchNote>()).isEmpty)
    }

    @Test func searchMatchesServiceProviderAndReference() throws {
        let sample = try makeSample()
        let context = sample.context
        defer { withExtendedLifetime(sample.container) {} }
        let watches = try context.fetch(FetchDescriptor<Watch>())
        #expect(GlobalSearch.results(in: watches, query: "126610").watches.count == 1)
        #expect(!GlobalSearch.results(in: watches, query: "Sample Service Centre").services.isEmpty)
        #expect(GlobalSearch.results(in: watches, query: "").isEmpty)
    }

    @Test func mockProviderIsDeterministicAndLabelled() async throws {
        let provider = MockMarketDataProvider()
        let identity = WatchIdentity(brand: "Rolex", model: "Submariner Date", reference: "126610LV")
        let first = try await provider.currentValue(for: identity)
        let second = try await provider.currentValue(for: identity)
        #expect(first?.value == second?.value)
        #expect(first?.source == .mock)
        #expect(try await provider.marketMetadata(for: identity)?.isLive == false)
    }
}
