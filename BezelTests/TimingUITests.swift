import Foundation
import SwiftData
import Testing
@testable import Bezel

@MainActor
struct TimingUITests {
    private let t0 = Date(timeIntervalSince1970: 1_700_000_000)

    private func makeWatch(_ context: ModelContext) throws -> Watch {
        var draft = WatchDraft(currency: "EUR")
        draft.brand = "Omega"; draft.model = "Speedmaster"
        return try WatchEditor.create(from: draft, in: context)
    }

    @Test func elapsedFormatting() {
        #expect(ElapsedFormatter.string(seconds: 0) == "0 min")
        #expect(ElapsedFormatter.string(seconds: 45 * 60) == "45 min")
        #expect(ElapsedFormatter.string(seconds: 3_600) == "1 h")
        #expect(ElapsedFormatter.string(seconds: 3_600 * 2 + 1_800) == "2 h 30 min")
        #expect(ElapsedFormatter.string(seconds: 14 * 3_600 + 1_800) == "14 h")
        #expect(ElapsedFormatter.string(seconds: 86_400 * 2 + 12 * 3_600) == "2 d 12 h")
        #expect(ElapsedFormatter.string(seconds: 86_400 * 3) == "3 d")
    }

    @Test func measurementRowsFlagOutliersAndHideShortIntervalRates() throws {
        let container = try PersistenceController.makeInMemoryContainer()
        let context = container.mainContext
        let watch = try makeWatch(context)
        let session = try TimingService.startSession(for: watch, in: context, now: t0)
        // +2 s/day, with one mistimed press at hour 60 and one reading only 30 minutes after another.
        for (hours, offset) in [(0.0, 0.0), (0.5, 0.04), (12.0, 1.0), (36.0, 3.0), (60.0, 11.0), (84.0, 7.0), (108.0, 9.0)] {
            try TimingService.addMeasurement(to: session, referenceTimestamp: t0.addingTimeInterval(hours * 3600),
                                             watchOffsetSeconds: offset, in: context)
        }
        let rows = TimingDashboard.rows(for: session)
        #expect(rows.count == 7)
        #expect(rows.first?.elapsed == 0)
        #expect(rows[1].intervalRate == nil)                       // 30 minutes after the first: too short to quote
        #expect(rows[3].intervalRate != nil)
        #expect(rows.filter(\.isExcluded).map(\.offset) == [11.0])
        #expect(TimingDashboard.measurementRows(for: watch, limit: 3).count == 3)
        #expect(TimingDashboard.measurementRows(for: watch).first?.date == rows.last?.date)    // newest first
    }

    @Test func routerTimingActionsFollowTheWatchAndSessionState() throws {
        let container = try PersistenceController.makeInMemoryContainer()
        let context = container.mainContext
        let watch = try makeWatch(context)
        let router = AppRouter(section: .timing)
        router.modelContext = context

        #expect(!router.canPerform(.startTimingSession))           // no watch chosen yet
        router.timingWatchID = watch.id
        #expect(router.canPerform(.startTimingSession))
        #expect(!router.canPerform(.addMeasurement))               // nothing active
        #expect(!router.canPerform(.endTimingSession))

        router.perform(.startTimingSession)
        #expect(router.activeSheet == .timing(watch.id))

        let session = try TimingService.startSession(for: watch, in: context)
        try TimingService.addMeasurement(to: session, referenceTimestamp: t0, watchOffsetSeconds: 0.1, in: context)
        #expect(router.canPerform(.addMeasurement))
        router.perform(.endTimingSession)
        #expect(session.status == .completed)
        #expect(!router.canPerform(.endTimingSession))

        // Outside the Timing section the selected watch is the target.
        let other = AppRouter(section: .myWatches)
        other.modelContext = context
        #expect(!other.canPerform(.startTimingSession))
        other.selectedWatchIDs = [watch.id]
        #expect(other.canPerform(.startTimingSession))
    }

    @Test func endingAnEmptySessionReportsAnErrorInsteadOfFaking() throws {
        let container = try PersistenceController.makeInMemoryContainer()
        let context = container.mainContext
        let watch = try makeWatch(context)
        let router = AppRouter(section: .timing)
        router.modelContext = context
        router.timingWatchID = watch.id
        _ = try TimingService.startSession(for: watch, in: context)
        router.perform(.endTimingSession)
        #expect(router.errorMessage != nil)
        #expect(watch.allTimingSessions.first?.status == .active)
    }

    @Test func sampleCollectionRaisesTimingAttentionOnlyForTheDriftingWatch() throws {
        let container = try PersistenceController.makeInMemoryContainer()
        try SampleData.populate(container.mainContext)
        let watches = try container.mainContext.fetch(FetchDescriptor<Watch>())
        let items = AttentionService.items(for: watches).filter { $0.kind == .timingChange }
        let hublot = try #require(watches.first { $0.brand == "Hublot" })
        #expect(items.map(\.watchID) == [hublot.id])
        #expect(items.first?.message.contains("Consider checking the watch") == true)
        #expect(WatchHealthService.assess(hublot).status == .attention)
        let datejust = try #require(watches.first { $0.reference == "126334" })
        #expect(WatchHealthService.assess(datejust).status == .excellent)
    }
}
