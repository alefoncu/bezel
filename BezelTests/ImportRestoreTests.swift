import Foundation
import SwiftData
import Testing
@testable import Bezel

@MainActor
struct ImportRestoreTests {
    private func counts(_ context: ModelContext) throws -> [Int] {
        [try context.fetchCount(FetchDescriptor<Watch>()), try context.fetchCount(FetchDescriptor<PricePoint>()),
         try context.fetchCount(FetchDescriptor<TimingSession>()), try context.fetchCount(FetchDescriptor<TimingMeasurement>()),
         try context.fetchCount(FetchDescriptor<ServiceRecord>()), try context.fetchCount(FetchDescriptor<ServiceTask>()),
         try context.fetchCount(FetchDescriptor<WatchDocument>()), try context.fetchCount(FetchDescriptor<WearLog>()),
         try context.fetchCount(FetchDescriptor<PurchaseRecord>()), try context.fetchCount(FetchDescriptor<DreamWatchMetadata>())]
    }

    // MARK: Restore

    @Test func restoreRebuildsAnEmptyCollectionExactly() throws {
        let source = try PersistenceController.makeInMemoryContainer()
        try SampleData.populate(source.mainContext)
        let watches = try source.mainContext.fetch(FetchDescriptor<Watch>())
        let data = try CollectionBackup.make(from: watches).encoded()

        let target = try PersistenceController.makeInMemoryContainer()
        let summary = try CollectionRestore.restore(try CollectionRestore.load(data), into: target.mainContext)
        #expect(summary.restored == watches.count && summary.skipped == 0)
        #expect(try counts(target.mainContext) == (try counts(source.mainContext)))

        let restored = try target.mainContext.fetch(FetchDescriptor<Watch>())
        let a = try #require(watches.first { $0.reference == "126610LV" })
        let b = try #require(restored.first { $0.reference == "126610LV" })
        #expect(a.id == b.id && a.purchasePrice == b.purchasePrice && a.currentEstimatedValue == b.currentEstimatedValue)
        #expect(a.allPricePoints.count == b.allPricePoints.count && a.allTimingSessions.count == b.allTimingSessions.count)
        #expect(a.allTimingSessions.flatMap(\.allMeasurements).count == b.allTimingSessions.flatMap(\.allMeasurements).count)
        // Every measurement is linked to both its session and its watch.
        #expect(b.allTimingSessions.flatMap(\.allMeasurements).allSatisfy { $0.watch?.id == b.id })
        let again = try CollectionBackup.make(from: restored).encoded()
        #expect(try CollectionBackup.decode(again).watches.map(\.id).sorted { $0.uuidString < $1.uuidString }
                == (try CollectionBackup.decode(data)).watches.map(\.id).sorted { $0.uuidString < $1.uuidString })
    }

    @Test func restoreRecalculatesTimingResults() throws {
        let source = try PersistenceController.makeInMemoryContainer()
        try SampleData.populate(source.mainContext)
        let watches = try source.mainContext.fetch(FetchDescriptor<Watch>())
        let target = try PersistenceController.makeInMemoryContainer()
        let data = try CollectionBackup.make(from: watches).encoded()
        try CollectionRestore.restore(try CollectionRestore.load(data), into: target.mainContext)
        let restored = try target.mainContext.fetch(FetchDescriptor<Watch>())
        #expect(watches.contains { $0.latestTimingRate != nil })
        for watch in watches {
            let copy = try #require(restored.first { $0.id == watch.id })
            #expect(abs((copy.latestTimingRate ?? 0) - (watch.latestTimingRate ?? 0)) < 0.001)
            #expect((copy.latestTimingRate == nil) == (watch.latestTimingRate == nil))
            for session in watch.allTimingSessions {
                let twin = try #require(copy.allTimingSessions.first { $0.id == session.id })
                #expect(twin.measurementCount == session.measurementCount)
                #expect(twin.confidenceLevel == session.confidenceLevel && twin.trend == session.trend)
            }
        }
    }

    @Test func restoreKeepsTheServiceDocumentLinkAndDreams() throws {
        let source = try PersistenceController.makeInMemoryContainer()
        let dir = URL.temporaryDirectory.appending(path: "restore-\(UUID().uuidString)", directoryHint: .isDirectory)
        defer { try? FileManager.default.removeItem(at: dir) }
        try SampleData.populate(source.mainContext, documentStorage: FileDocumentStorage(directory: dir))
        let data = try CollectionBackup.make(from: try source.mainContext.fetch(FetchDescriptor<Watch>())).encoded()
        let target = try PersistenceController.makeInMemoryContainer()
        try CollectionRestore.restore(try CollectionRestore.load(data), into: target.mainContext)
        let datejust = try #require(try target.mainContext.fetch(FetchDescriptor<Watch>()).first { $0.reference == "126334" })
        let doc = try #require(datejust.allDocuments.first)
        #expect(doc.serviceRecord?.id == datejust.allServiceRecords.first?.id)
        let dreams = try target.mainContext.fetch(FetchDescriptor<Watch>()).filter { $0.ownershipStatus == .dream }
        #expect(dreams.count == 2 && dreams.allSatisfy { $0.dreamMetadata != nil })
    }

    @Test func restoringTwiceNeverDuplicates() throws {
        let source = try PersistenceController.makeInMemoryContainer()
        try SampleData.populate(source.mainContext)
        let data = try CollectionBackup.make(from: try source.mainContext.fetch(FetchDescriptor<Watch>())).encoded()
        let target = try PersistenceController.makeInMemoryContainer()
        let backup = try CollectionRestore.load(data)
        try CollectionRestore.restore(backup, into: target.mainContext)
        let before = try counts(target.mainContext)
        let second = try CollectionRestore.restore(backup, into: target.mainContext)
        #expect(second.restored == 0 && second.skipped == backup.watches.count)
        #expect(try counts(target.mainContext) == before)
    }

    @Test func restoreAddsOnlyMissingWatchesAndLeavesExistingOnesAlone() throws {
        let source = try PersistenceController.makeInMemoryContainer()
        try SampleData.populate(source.mainContext)
        let data = try CollectionBackup.make(from: try source.mainContext.fetch(FetchDescriptor<Watch>())).encoded()
        let target = try PersistenceController.makeInMemoryContainer()
        try CollectionRestore.restore(try CollectionRestore.load(data), into: target.mainContext)
        let one = try #require(try target.mainContext.fetch(FetchDescriptor<Watch>()).first)
        one.notes = "edited after the backup"
        let gone = try #require(try target.mainContext.fetch(FetchDescriptor<Watch>()).first { $0.id != one.id })
        let goneID = gone.id
        try WatchEditor.delete([gone], in: target.mainContext)
        let summary = try CollectionRestore.restore(try CollectionRestore.load(data), into: target.mainContext)
        #expect(summary.restored == 1)
        #expect(one.notes == "edited after the backup")
        #expect(try target.mainContext.fetch(FetchDescriptor<Watch>()).contains { $0.id == goneID })
    }

    @Test func restoreRejectsFilesThatAreNotBackups() throws {
        #expect(throws: RestoreError.self) { try CollectionRestore.load(Data("hello".utf8)) }
        #expect(throws: RestoreError.self) { try CollectionRestore.load(Data("{}".utf8)) }
        #expect(throws: RestoreError.self) { try CollectionRestore.load(Data("{\"app\":\"Other\",\"formatVersion\":1,\"exportedAt\":\"2027-01-01T00:00:00Z\",\"watches\":[]}".utf8)) }
        let future = CollectionBackup(formatVersion: CollectionBackup.currentVersion + 1, exportedAt: .now, app: "Bezel", watches: [])
        #expect(throws: RestoreError.self) { try CollectionRestore.load(try future.encoded()) }
        // An empty but valid backup restores nothing, without error.
        let empty = try CollectionRestore.load(try CollectionBackup(formatVersion: 1, exportedAt: .now, app: "Chronocomparador", watches: []).encoded())
        let container = try PersistenceController.makeInMemoryContainer()
        #expect(try CollectionRestore.restore(empty, into: container.mainContext) == RestoreSummary())
    }

    @Test func aBackupWithoutPriceTimestampsStillRestores() throws {
        // Files written before PricePoint.createdAt existed omit the field.
        let source = try PersistenceController.makeInMemoryContainer()
        try SampleData.populate(source.mainContext)
        let data = try CollectionBackup.make(from: try source.mainContext.fetch(FetchDescriptor<Watch>())).encoded()
        var backup = try CollectionRestore.load(data)
        for i in backup.watches.indices { for j in backup.watches[i].pricePoints.indices { backup.watches[i].pricePoints[j].createdAt = nil } }
        let target = try PersistenceController.makeInMemoryContainer()
        try CollectionRestore.restore(backup, into: target.mainContext)
        let points = try target.mainContext.fetch(FetchDescriptor<PricePoint>())
        #expect(!points.isEmpty && points.allSatisfy { $0.createdAt == $0.date })
    }

    // MARK: CSV import

    private func plan(_ text: String, existing: [Watch] = []) throws -> CSVImporter.Plan {
        try CSVImporter.analyze(text, existing: existing, defaultCurrency: "EUR", now: Date(timeIntervalSince1970: 1_800_000_000))
    }

    @Test func importReadsOurOwnExport() throws {
        let source = try PersistenceController.makeInMemoryContainer()
        try SampleData.populate(source.mainContext)
        let watches = try source.mainContext.fetch(FetchDescriptor<Watch>())
        let csv = ReportBuilder.csv(.collectionSummary, watches: watches)
        let target = try PersistenceController.makeInMemoryContainer()
        let p = try plan(csv)
        #expect(p.failedCount == 0 && p.readyCount == 7)
        #expect(try CSVImporter.commit(p, in: target.mainContext) == 7)
        let sub = try #require(try target.mainContext.fetch(FetchDescriptor<Watch>()).first { $0.reference == "126610LV" })
        #expect(sub.purchasePrice == 12_500 && sub.currentEstimatedValue == 14_650 && sub.purchaseCurrency == "EUR")
        #expect(sub.productionYear == 2021 && sub.purchaseDate != nil)
        // Importing the same file again finds every watch already there.
        let again = try plan(csv, existing: try target.mainContext.fetch(FetchDescriptor<Watch>()))
        #expect(again.readyCount == 0 && again.duplicateCount == 7)
    }

    /// The Collection Summary has no serial column, so re-importing it must not duplicate watches that have one.
    @Test func reimportingTheSummaryAddsNothing() throws {
        let container = try PersistenceController.makeInMemoryContainer()
        try SampleData.populate(container.mainContext)
        let watches = try container.mainContext.fetch(FetchDescriptor<Watch>())
        #expect(watches.contains { !($0.serialNumber ?? "").isEmpty })
        let result = try plan(ReportBuilder.csv(.collectionSummary, watches: watches), existing: watches)
        #expect(result.readyCount == 0 && result.failedCount == 0 && result.duplicateCount > 0)
    }

    /// The header the Collection Summary export writes when the app runs in Spanish.
    @Test func importReadsTheSpanishExportHeader() throws {
        let csv = "Marca,Modelo,Referencia,Año,Estado,Fecha de compra,Precio de compra,Moneda de compra,Valor estimado,Moneda de valoración,Ganancia/Pérdida,Ganancia/Pérdida %,Movimiento,Último uso,Días puesto este año\r\n"
            + "Seiko,Alpinist,SPB121,2023,En colección,2023-05-02,700,JPY,650,JPY,-50,-7.1,Automático,,0\r\n"
        let p = try plan(csv)
        #expect(p.readyCount == 1 && p.failedCount == 0)
        let container = try PersistenceController.makeInMemoryContainer()
        try CSVImporter.commit(p, in: container.mainContext)
        let watch = try #require(try container.mainContext.fetch(FetchDescriptor<Watch>()).first)
        #expect(watch.purchaseCurrency == "JPY" && watch.movementType == .automatic && watch.ownershipStatus == .owned)
        #expect(watch.purchasePrice == 700 && watch.currentEstimatedValue == 650)
    }

    @Test func importUnderstandsSpanishSpreadsheets() throws {
        let csv = "Marca;Modelo;Referencia;Año;Precio de compra;Fecha de compra;Valor actual;Estado\r\n"
            + "Rolex;Submariner;126610LV;2021;12.500 €;15/03/2022;14.650,50;Propio\r\n"
            + "Omega;Speedmaster;;;\"6.800,25\";;;Deseado\r\n"
        let p = try plan(csv)
        #expect(p.failedCount == 0 && p.readyCount == 2)
        let container = try PersistenceController.makeInMemoryContainer()
        try CSVImporter.commit(p, in: container.mainContext)
        let all = try container.mainContext.fetch(FetchDescriptor<Watch>())
        let rolex = try #require(all.first { $0.brand == "Rolex" })
        #expect(rolex.purchasePrice == 12_500 && rolex.currentEstimatedValue == Decimal(string: "14650.5"))
        #expect(rolex.purchaseCurrency == "EUR" && rolex.productionYear == 2021)
        let day = Calendar.current.dateComponents([.year, .month, .day], from: try #require(rolex.purchaseDate))
        #expect(day.year == 2022 && day.month == 3 && day.day == 15)
        #expect(all.first { $0.brand == "Omega" }?.ownershipStatus == .dream)
    }

    @Test func importFlagsProblemRowsWithoutStoppingTheRest() throws {
        let csv = "Brand,Model,Year,Purchase Price,Purchase Date\n"
            + "Rolex,Datejust,2019,8900,2020-05-01\n"
            + ",Nameless,2019,100,\n"
            + "Seiko,Future,3000,100,\n"
            + "Seiko,Negative,2000,-5,\n"
            + "Seiko,BadDate,2000,100,not a date\n"
            + "Seiko,BadPrice,2000,lots,\n"
            + "\n"
            + "Tudor,Black Bay,2022,3500,2023-02-02\n"
        let p = try plan(csv)
        #expect(p.readyCount == 2 && p.failedCount == 5)
        #expect(p.entries.filter { if case .failed = $0.outcome { true } else { false } }.map(\.id) == [3, 4, 5, 6, 7])
        let container = try PersistenceController.makeInMemoryContainer()
        #expect(try CSVImporter.commit(p, in: container.mainContext) == 2)
        #expect(try container.mainContext.fetchCount(FetchDescriptor<Watch>()) == 2)
    }

    @Test func importRejectsFilesWithoutBrandAndModel() throws {
        #expect(throws: CSVImporter.ImportError.self) { try plan("") }
        #expect(throws: CSVImporter.ImportError.self) { try plan("Name,Price\nA,1\n") }
        let headerOnly = try plan("Brand,Model\n")
        #expect(headerOnly.entries.isEmpty)
    }

    @Test func importParsesQuotingBomAndDelimiters() throws {
        let csv = "\u{FEFF}Brand\tModel\tNotes\nRolex\t\"GMT, Master\"\t\"line1\nline2 \"\"quoted\"\"\"\n"
        let p = try plan(csv)
        #expect(p.readyCount == 1)
        let container = try PersistenceController.makeInMemoryContainer()
        try CSVImporter.commit(p, in: container.mainContext)
        let w = try #require(try container.mainContext.fetch(FetchDescriptor<Watch>()).first)
        #expect(w.model == "GMT, Master" && w.notes == "line1\nline2 \"quoted\"")
    }

    @Test func importUndoesTheFormulaGuardOfExports() throws {
        let p = try plan("Brand,Model,Notes\nA,'=SUM(1),'@home\n")
        let container = try PersistenceController.makeInMemoryContainer()
        try CSVImporter.commit(p, in: container.mainContext)
        let w = try #require(try container.mainContext.fetch(FetchDescriptor<Watch>()).first)
        #expect(w.model == "=SUM(1)" && w.notes == "@home")
    }

    @Test func importCountsDuplicatesInsideTheFileToo() throws {
        let p = try plan("Brand,Model,Reference\nRolex,GMT,1\nrolex,gmt,1\nRolex,GMT,2\n")
        #expect(p.readyCount == 2 && p.duplicateCount == 1)
    }

    @Test func numbersAreReadInEveryCommonFormat() {
        #expect(CSVImporter.decimal("12500") == 12_500)
        #expect(CSVImporter.decimal("12,500.50") == Decimal(string: "12500.5"))
        #expect(CSVImporter.decimal("12.500,50") == Decimal(string: "12500.5"))
        #expect(CSVImporter.decimal("12.500") == 12_500)
        #expect(CSVImporter.decimal("12,5") == Decimal(string: "12.5"))
        #expect(CSVImporter.decimal("1.234.567") == 1_234_567)
        #expect(CSVImporter.decimal("€ 6.800") == 6_800)
        #expect(CSVImporter.decimal("-5") == -5)
        #expect(CSVImporter.decimal("abc") == nil)
        #expect(CSVImporter.decimal("1-2") == nil)
        #expect(CSVImporter.decimal("") == nil)
    }
}

import AppKit
import PDFKit

@MainActor
struct CollectionPDFTests {
    @Test func pdfListsEveryOwnedWatchAndTheTotals() throws {
        let container = try PersistenceController.makeInMemoryContainer()
        try SampleData.populate(container.mainContext)
        let watches = try container.mainContext.fetch(FetchDescriptor<Watch>())
        let document = try #require(PDFDocument(data: CollectionPDF.render(watches: watches)))
        #expect(document.pageCount == 1)
        let text = document.string ?? ""
        #expect(text.contains("Insurance Report") && text.contains("Submariner") && text.contains("126610LV"))
        #expect(text.contains("7 watches"))
        #expect(!text.contains("Snowflake"))                  // dream watches are not part of the collection
        #expect(text.contains("Insured value") && !text.uppercased().contains("GAIN"))
    }

    @Test func textIsReadableWhenTheAppIsInDarkMode() throws {
        var data = Data()
        NSAppearance(named: .darkAqua)?.performAsCurrentDrawingAppearance { data = CollectionPDF.render(watches: []) }
        let page = try #require(PDFDocument(data: data)?.page(at: 0))
        let context = try #require(CGContext(data: nil, width: 595, height: 842, bitsPerComponent: 8, bytesPerRow: 595 * 4,
                                             space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue))
        context.setFillColor(gray: 1, alpha: 1)
        context.fill(CGRect(x: 0, y: 0, width: 595, height: 842))
        page.draw(with: .mediaBox, to: context)
        let pixels = try #require(context.data).assumingMemoryBound(to: UInt8.self)
        let dark = stride(from: 0, to: 595 * 842 * 4, by: 4).filter { pixels[$0] < 128 }.count
        #expect(dark > 200)          // the title and headings are printed in dark ink
    }

    @Test func longCollectionsPaginate() throws {
        let container = try PersistenceController.makeInMemoryContainer()
        for i in 0..<60 {
            let watch = Watch(brand: "Brand", model: "Model \(i)")
            container.mainContext.insert(watch)
        }
        try container.mainContext.save()
        let watches = try container.mainContext.fetch(FetchDescriptor<Watch>())
        let document = try #require(PDFDocument(data: CollectionPDF.render(watches: watches)))
        #expect(document.pageCount >= 3)
        #expect((document.string ?? "").contains("Model 59"))
    }

    @Test func emptyCollectionStillProducesAValidPDF() throws {
        let document = try #require(PDFDocument(data: CollectionPDF.render(watches: [])))
        #expect(document.pageCount == 1 && (document.string ?? "").contains("no watches"))
    }

    @Test func currenciesAreNeverMixedIntoOneTotal() throws {
        let container = try PersistenceController.makeInMemoryContainer()
        for (currency, value) in [("EUR", 1000), ("USD", 2000)] {
            let w = Watch(brand: "B", model: currency)
            container.mainContext.insert(w)
            w.valuationCurrency = currency; w.purchaseCurrency = currency; w.currentEstimatedValue = Decimal(value)
        }
        let watches = try container.mainContext.fetch(FetchDescriptor<Watch>())
        let text = try #require(PDFDocument(data: CollectionPDF.render(watches: watches))).string ?? ""
        #expect(text.contains("not converted"))
    }
}
