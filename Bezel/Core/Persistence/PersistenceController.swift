import Foundation
import SwiftData

/// Builds `ModelContainer`s. Local-first: CloudKit is explicitly disabled until the user can opt in.
enum PersistenceController {
    static let schema = Schema([
        Watch.self,
        PurchaseRecord.self,
        PricePoint.self,
        TimingSession.self,
        TimingMeasurement.self,
        ServiceRecord.self,
        ServiceTask.self,
        WatchDocument.self,
        WearLog.self,
        DreamWatchMetadata.self,
        WatchPhoto.self,
        WatchNote.self,
    ])

    static func makeInMemoryContainer() throws -> ModelContainer {
        let configuration = ModelConfiguration(
            schema: schema,
            isStoredInMemoryOnly: true,
            cloudKitDatabase: .none
        )
        return try ModelContainer(for: schema, configurations: [configuration])
    }

    static func makeOnDiskContainer(at url: URL? = nil) throws -> ModelContainer {
        let configuration: ModelConfiguration
        if let url {
            configuration = ModelConfiguration(schema: schema, url: url, cloudKitDatabase: .none)
        } else {
            configuration = ModelConfiguration(schema: schema, cloudKitDatabase: .none)
        }
        return try ModelContainer(for: schema, configurations: [configuration])
    }

    /// The container the running app uses.
    ///
    /// Release builds open the user's real store. Debug builds use a separate
    /// `Development.store` seeded once with sample data, so demo watches can never
    /// end up in production storage.
    @MainActor
    static func makeAppContainer() throws -> ModelContainer {
        #if DEBUG
        let directory = URL.applicationSupportDirectory.appending(path: "Chronocomparador", directoryHint: .isDirectory)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        let container = try makeOnDiskContainer(at: directory.appending(path: "Development.store"))

        let seedKey = "debug.didSeedSampleData"
        if !UserDefaults.standard.bool(forKey: seedKey) {
            try SampleData.populate(
                container.mainContext,
                documentStorage: FileDocumentStorage(directory: FileDocumentStorage.defaultDirectory)
            )
            UserDefaults.standard.set(true, forKey: seedKey)
        }
        return container
        #else
        return try makeOnDiskContainer()
        #endif
    }
}

#if DEBUG
extension PersistenceController {
    /// In-memory container pre-filled with sample data for SwiftUI previews and tests.
    @MainActor
    static func makePreviewContainer() -> ModelContainer {
        do {
            let container = try makeInMemoryContainer()
            try SampleData.populate(container.mainContext)
            return container
        } catch {
            fatalError("Preview container failed: \(error)")
        }
    }
}
#endif
