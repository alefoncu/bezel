import Foundation
import SwiftData
import Testing
@testable import Bezel

@MainActor
struct QuickActionsTests {
    private func make() throws -> (ModelContainer, AppRouter, [Watch]) {
        let container = try PersistenceController.makeInMemoryContainer()
        try SampleData.populate(container.mainContext)
        let watches = try container.mainContext.fetch(FetchDescriptor<Watch>())
        let router = AppRouter(section: .overview)
        router.modelContext = container.mainContext
        return (container, router, watches)
    }

    private func titles(_ actions: [QuickAction]) -> [String] { actions.map(\.title) }

    @Test func offersOnlyActionsThatApplyToTheCurrentContext() throws {
        let (container, router, watches) = try make()
        let none = titles(QuickActionCatalog.actions(router: router, watches: watches) {})
        #expect(none.contains("Add Watch") && none.contains("Add Dream Watch") && none.contains("Export Collection"))
        #expect(none.contains("Import Document"))
        #expect(!none.contains("Edit Watch") && !none.contains("Record Valuation") && !none.contains("Log Wear Today"))   // no watch selected
        #expect(!none.contains("Open Overview"))                                                                          // already there

        let submariner = try #require(watches.first { $0.reference == "126610LV" })
        router.selectedWatchIDs = [submariner.id]
        let selected = titles(QuickActionCatalog.actions(router: router, watches: watches) {})
        #expect(selected.contains("Edit Watch") && selected.contains("Record Valuation") && selected.contains("Log Wear Today"))
        #expect(selected.contains("Start Timing Session") && selected.contains("Add Service Record"))
        #expect(selected.contains("Add Measurement"))                        // the sample Submariner has a session in progress

        let datejust = try #require(watches.first { $0.reference == "126334" })
        router.selectedWatchIDs = [datejust.id]
        #expect(!titles(QuickActionCatalog.actions(router: router, watches: watches) {}).contains("Add Measurement"))   // no active session
        router.selectedWatchIDs = [submariner.id]

        router.section = .myWatches
        #expect(titles(QuickActionCatalog.actions(router: router, watches: watches) {}).contains("Gallery View"))
        router.section = .timing
        router.timingWatchID = submariner.id
        #expect(titles(QuickActionCatalog.actions(router: router, watches: watches) {}).contains("Add Measurement"))
        _ = container
    }

    @Test func sectionsAndSettingsAndEveryWatchAreReachable() throws {
        let (container, router, watches) = try make()
        let all = QuickActionCatalog.actions(router: router, watches: watches) {}
        let names = titles(all)
        for section in AppSection.allCases where section != router.section { #expect(names.contains("Open \(section.title)")) }
        #expect(names.contains("Open Settings"))
        #expect(all.filter { $0.id.hasPrefix("watch-") }.count == watches.count)          // owned and dream watches
        #expect(all.map(\.id).count == Set(all.map(\.id)).count)                          // unique ids
        _ = container
    }

    @Test func runningAnActionPerformsIt() async throws {
        let (container, router, watches) = try make()
        var settingsOpened = false
        let all = QuickActionCatalog.actions(router: router, watches: watches) { settingsOpened = true }

        all.first { $0.id == "go-maintenance" }?.perform()
        #expect(router.section == .maintenance)
        all.first { $0.id == "action-addDreamWatch" }?.perform()
        #expect(router.activeSheet == .addDream)
        all.first { $0.id == "settings" }?.perform()
        #expect(settingsOpened)

        let dream = try #require(watches.first { $0.ownershipStatus == .dream })
        all.first { $0.id == "watch-\(dream.id)" }?.perform()
        #expect(router.section == .dreamCollection && router.selectedWatchID == dream.id)

        all.first { $0.id == "action-exportCollection" }?.perform()
        #expect(router.section == .reports && router.isExportingBackup)
        _ = container
    }

    @Test func filteringMatchesEveryWordAndRanksTitlesFirst() throws {
        let (container, router, watches) = try make()
        let all = QuickActionCatalog.actions(router: router, watches: watches) {}

        #expect(QuickActionCatalog.filter(all, query: "").count == min(all.count, 40))
        let sub = QuickActionCatalog.filter(all, query: "submariner")
        #expect(sub.count == 1 && sub.first?.title == "Open Rolex Submariner Date")
        #expect(QuickActionCatalog.filter(all, query: "126610").first?.title == "Open Rolex Submariner Date")      // by reference
        #expect(QuickActionCatalog.filter(all, query: "rolex 41").first?.title == "Open Rolex Datejust 41")         // several words, any order
        #expect(QuickActionCatalog.filter(all, query: "41 rolex").first?.title == "Open Rolex Datejust 41")
        #expect(QuickActionCatalog.filter(all, query: "ADD").first?.title.hasPrefix("Add") == true)                // case-insensitive, title prefix first
        #expect(QuickActionCatalog.filter(all, query: "zzzzqq").isEmpty)
        #expect(QuickActionCatalog.filter(all, query: "  ").count == min(all.count, 40))
        #expect(QuickActionCatalog.filter(all, query: "preferences").first?.id == "settings")                     // hidden keyword
        #expect(QuickActionCatalog.filter(all, query: "e", limit: 3).count == 3)
        _ = container
    }

    @Test func diacriticsAndSerialNumbersMatch() throws {
        let (container, router, watches) = try make()
        let watch = try #require(watches.first { $0.reference == "126334" })
        watch.nickname = "Año Nuevo"
        watch.serialNumber = "ZX-4471"
        let all = QuickActionCatalog.actions(router: router, watches: watches) {}
        #expect(QuickActionCatalog.filter(all, query: "ano").contains { $0.id == "watch-\(watch.id)" })
        #expect(QuickActionCatalog.filter(all, query: "4471").first?.id == "watch-\(watch.id)")
        _ = container
    }

    @Test func exportActionAndReportsRouting() {
        let router = AppRouter(section: .overview)
        #expect(router.canPerform(.exportCollection))
        router.perform(.exportCollection)
        #expect(router.section == .reports && router.isExportingBackup)
        #expect(AppSection.allCases.count == 8)                                          // every sidebar section has a real screen
    }
}
