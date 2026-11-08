import AppKit
import Foundation
import SwiftData
import Testing
@testable import Bezel

@MainActor
struct WatchDetailTests {
    // MARK: Helpers

    private func tempDirectory() -> URL {
        URL.temporaryDirectory.appending(path: "chrono-tests-\(UUID().uuidString)", directoryHint: .isDirectory)
    }

    private func pngData(width: Int, height: Int) throws -> Data {
        let rep = try #require(NSBitmapImageRep(
            bitmapDataPlanes: nil, pixelsWide: width, pixelsHigh: height, bitsPerSample: 8,
            samplesPerPixel: 4, hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB,
            bytesPerRow: 0, bitsPerPixel: 0))
        return try #require(rep.representation(using: .png, properties: [:]))
    }

    private func imageFile(in directory: URL, name: String, width: Int = 64, height: Int = 48) throws -> URL {
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        let url = directory.appending(path: name)
        try pngData(width: width, height: height).write(to: url)
        return url
    }

    private func makeWatch(_ context: ModelContext) throws -> Watch {
        var draft = WatchDraft(currency: "EUR")
        draft.brand = "Rolex"; draft.model = "Submariner"
        return try WatchEditor.create(from: draft, in: context)
    }

    // MARK: Image storage

    @Test func storageDownsamplesLargeImagesAndNeverEnlargesSmallOnes() throws {
        let directory = tempDirectory()
        defer { try? FileManager.default.removeItem(at: directory) }
        let storage = FileImageStorage(directory: directory)

        let large = try storage.store(imageData: pngData(width: 4000, height: 3000))
        let largeImage = try #require(storage.thumbnail(fileName: large, maxPixelSize: 10_000))
        #expect(max(largeImage.width, largeImage.height) == FileImageStorage.maxStoredPixelSize)

        let small = try storage.store(imageData: pngData(width: 100, height: 60))
        let smallImage = try #require(storage.thumbnail(fileName: small, maxPixelSize: 10_000))
        #expect(smallImage.width == 100 && smallImage.height == 60)

        let thumb = try #require(storage.thumbnail(fileName: large, maxPixelSize: 300))
        #expect(max(thumb.width, thumb.height) == 300)
    }

    @Test func storageRejectsNonImagesAndDeletes() throws {
        let directory = tempDirectory()
        defer { try? FileManager.default.removeItem(at: directory) }
        let storage = FileImageStorage(directory: directory)

        #expect(throws: ImageStorageError.self) { try storage.store(imageData: Data("not an image".utf8)) }

        let name = try storage.store(imageData: pngData(width: 20, height: 20))
        #expect(FileManager.default.fileExists(atPath: storage.fileURL(for: name).path))
        storage.delete(fileName: name)
        #expect(!FileManager.default.fileExists(atPath: storage.fileURL(for: name).path))
        #expect(storage.thumbnail(fileName: "missing.jpg", maxPixelSize: 100) == nil)
    }

    // MARK: Photo service

    @Test func importSetsPrimaryThenAddsAdditionalAndReportsFailures() throws {
        let directory = tempDirectory()
        defer { try? FileManager.default.removeItem(at: directory) }
        let storage = FileImageStorage(directory: directory.appending(path: "store"))
        let container = try PersistenceController.makeInMemoryContainer()
        let context = container.mainContext
        let watch = try makeWatch(context)

        let a = try imageFile(in: directory, name: "a.png")
        let b = try imageFile(in: directory, name: "b.png")
        let bad = directory.appending(path: "notes.txt")
        try Data("hello".utf8).write(to: bad)

        let result = try WatchPhotoService.importPhotos([a, b, bad], for: watch, makeFirstPrimary: false,
                                                        storage: storage, context: context)
        #expect(result.imported == 2)
        #expect(result.failures.count == 1)
        #expect(result.failureMessage?.contains("notes.txt") == true)
        #expect(watch.primaryImageFileName != nil)          // watch had none, so the first became primary
        #expect((watch.photos ?? []).count == 1)
    }

    @Test func replacingPrimaryDeletesOldFile() throws {
        let directory = tempDirectory()
        defer { try? FileManager.default.removeItem(at: directory) }
        let storage = FileImageStorage(directory: directory.appending(path: "store"))
        let container = try PersistenceController.makeInMemoryContainer()
        let context = container.mainContext
        let watch = try makeWatch(context)

        _ = try WatchPhotoService.importPhotos([imageFile(in: directory, name: "a.png")], for: watch,
                                               makeFirstPrimary: true, storage: storage, context: context)
        let first = try #require(watch.primaryImageFileName)
        _ = try WatchPhotoService.importPhotos([imageFile(in: directory, name: "b.png")], for: watch,
                                               makeFirstPrimary: true, storage: storage, context: context)
        let second = try #require(watch.primaryImageFileName)
        #expect(first != second)
        #expect(!FileManager.default.fileExists(atPath: storage.fileURL(for: first).path))
        #expect(FileManager.default.fileExists(atPath: storage.fileURL(for: second).path))
    }

    @Test func makePrimarySwapsAndRemoveDeletesFile() throws {
        let directory = tempDirectory()
        defer { try? FileManager.default.removeItem(at: directory) }
        let storage = FileImageStorage(directory: directory.appending(path: "store"))
        let container = try PersistenceController.makeInMemoryContainer()
        let context = container.mainContext
        let watch = try makeWatch(context)

        _ = try WatchPhotoService.importPhotos(
            [imageFile(in: directory, name: "a.png"), imageFile(in: directory, name: "b.png")],
            for: watch, makeFirstPrimary: true, storage: storage, context: context)
        let primary = try #require(watch.primaryImageFileName)
        let photo = try #require(watch.photos?.first)
        let other = photo.fileName

        try WatchPhotoService.makePrimary(photo, for: watch, context: context)
        #expect(watch.primaryImageFileName == other)
        #expect(watch.photos?.first?.fileName == primary)

        let remaining = try #require(watch.photos?.first)
        try WatchPhotoService.remove(remaining, storage: storage, context: context)
        #expect((watch.photos ?? []).isEmpty)
        #expect(!FileManager.default.fileExists(atPath: storage.fileURL(for: primary).path))

        try WatchPhotoService.removePrimary(for: watch, storage: storage, context: context)
        #expect(watch.primaryImageFileName == nil)
    }

    @Test func deletingWatchCascadesPhotoRecords() throws {
        let container = try PersistenceController.makeInMemoryContainer()
        let context = container.mainContext
        let watch = try makeWatch(context)
        let photo = WatchPhoto(fileName: "x.jpg")
        context.insert(photo)
        photo.watch = watch
        try context.save()
        try WatchEditor.delete([watch], in: context)
        #expect(try context.fetchCount(FetchDescriptor<WatchPhoto>()) == 0)
    }

    // MARK: Timeline

    @Test func timelineIsNewestFirstAndDerivedFromRecords() throws {
        let container = try PersistenceController.makeInMemoryContainer()
        try SampleData.populate(container.mainContext)
        let watches = try container.mainContext.fetch(FetchDescriptor<Watch>())
        let datejust = try #require(watches.first { $0.reference == "126334" })

        let events = WatchTimeline.events(for: datejust)
        #expect(events == events.sorted { $0.date > $1.date })
        #expect(events.contains { $0.kind == .service && $0.title == "Full Service" })
        #expect(events.contains { $0.kind == .purchased })
        #expect(events.contains { $0.kind == .timing })
        #expect(events.contains { $0.kind == .valuation })
        // The purchase price point is reported once, as "Purchased", not also as a valuation.
        #expect(events.filter { $0.kind == .valuation }.count == datejust.allPricePoints.filter { $0.source != .purchase }.count)

        let noWear = WatchTimeline.events(for: datejust, kinds: Set(WatchEvent.Kind.allCases).subtracting([.wear]))
        #expect(!noWear.contains { $0.kind == .wear })
        #expect(events.contains { $0.kind == .wear })

        let onlyService = WatchTimeline.events(for: datejust, kinds: [.service])
        #expect(onlyService.allSatisfy { $0.kind == .service })
    }

    @Test func estimatesAreLabelledAsEstimates() throws {
        let manual = PricePoint(date: .now, value: 1, currency: "EUR", source: .manual, isManual: true)
        let purchase = PricePoint(date: .now, value: 1, currency: "EUR", source: .purchase, isManual: true)
        #expect(PriceSourceLabel.text(for: manual).contains("estimate"))
        #expect(!PriceSourceLabel.text(for: purchase).contains("estimate"))
    }
}
