import Foundation
import SwiftData
import Testing
@testable import Bezel

@MainActor
struct RedesignTests {
    @Test func sellingKeepsTheWatchAndRestoringBringsItBack() throws {
        let container = try PersistenceController.makeInMemoryContainer()
        let watch = Watch(brand: "Omega", model: "Speedmaster", reference: "1")
        container.mainContext.insert(watch)
        try WatchEditor.markSold([watch], in: container.mainContext)
        #expect(watch.ownershipStatus == .sold)
        #expect(watch.archivedAt != nil)
        try WatchEditor.setArchived(false, for: [watch], in: container.mainContext)
        #expect(watch.ownershipStatus == .owned)
        #expect(watch.archivedAt == nil)
    }

    @Test func newRecordFromADueReminderCompletesIt() throws {
        let container = try PersistenceController.makeInMemoryContainer()
        let watch = Watch(brand: "Omega", model: "Speedmaster", reference: "1")
        container.mainContext.insert(watch)
        let task = ServiceTask(kind: .fullService, title: "Full service", dueDate: .now.addingTimeInterval(20 * 86_400))
        container.mainContext.insert(task)
        task.watch = watch
        let draft = ServiceRecordDraft(for: watch)
        #expect(draft.serviceType == .fullService)
        #expect(ServiceRecordEditor.matchingOpenReminders(for: draft, on: watch).count == 1)
    }

    @Test func farOffReminderDoesNotChangeTheDefaultType() throws {
        let container = try PersistenceController.makeInMemoryContainer()
        let watch = Watch(brand: "Omega", model: "Speedmaster", reference: "1")
        container.mainContext.insert(watch)
        let task = ServiceTask(kind: .fullService, title: "Full service", dueDate: .now.addingTimeInterval(700 * 86_400))
        container.mainContext.insert(task)
        task.watch = watch
        #expect(ServiceRecordDraft(for: watch).serviceType == .inspection)
    }

    @Test func dialTakesTheRecordedColour() {
        #expect(WatchDial.dialColor("Green sunray").isLight == false)
        #expect(WatchDial.dialColor("Blanca").isLight)
    }
}
