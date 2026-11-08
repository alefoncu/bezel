import Foundation
import SwiftData
import Testing
@testable import Bezel

@MainActor
struct ReportsTests {
    private func sampleWatches() throws -> (ModelContainer, [Watch]) {
        let container = try PersistenceController.makeInMemoryContainer()
        try SampleData.populate(container.mainContext)
        return (container, try container.mainContext.fetch(FetchDescriptor<Watch>()))
    }

    /// A tiny CSV reader to check the writer round-trips quoting.
    private func parse(_ text: String) -> [[String]] {
        var rows: [[String]] = [], row: [String] = [], field = "", quoted = false
        let chars = Array(text)
        var i = 0
        while i < chars.count {
            let c = chars[i]
            if quoted {
                if c == "\"" { if i + 1 < chars.count, chars[i + 1] == "\"" { field.append("\""); i += 1 } else { quoted = false } }
                else { field.append(c) }
            } else if c == "\"" { quoted = true }
            else if c == "," { row.append(field); field = "" }
            else if c == "\r\n" || c == "\r" || c == "\n" {           // "\r\n" is a single Character in Swift
                row.append(field); rows.append(row); row = []; field = ""
            } else { field.append(c) }
            i += 1
        }
        return rows
    }

    @Test func csvEscapesCommasQuotesAndNewlines() {
        #expect(CSV.escape("plain") == "plain")
        #expect(CSV.escape("a,b") == "\"a,b\"")
        #expect(CSV.escape("say \"hi\"") == "\"say \"\"hi\"\"\"")
        #expect(CSV.escape("two\nlines") == "\"two\nlines\"")
        let text = CSV.document(header: ["A", "B"], rows: [["x,y", "he said \"no\""], ["multi\nline", ""]])
        #expect(parse(text) == [["A", "B"], ["x,y", "he said \"no\""], ["multi\nline", ""]])
        #expect(text.hasSuffix("\r\n"))
    }

    @Test func csvFormattingIsLocaleIndependent() {
        #expect(CSV.decimal(14_650) == "14650")
        #expect(CSV.decimal(Decimal(string: "1234.5")) == "1234.5")
        #expect(CSV.decimal(nil) == "")
        #expect(CSV.number(1.7, digits: 1) == "1.7")
        #expect(CSV.number(-0.856, digits: 2) == "-0.86")
        let date = Calendar.current.date(from: DateComponents(year: 2027, month: 3, day: 9, hour: 15)) ?? .now
        #expect(CSV.date(date) == "2027-03-09")
        #expect(CSV.date(nil) == "")
    }

    @Test func everyReportHasAHeaderAndConsistentColumns() throws {
        let (container, watches) = try sampleWatches()
        for kind in ReportKind.allCases {
            let rows = parse(ReportBuilder.csv(kind, watches: watches, documentStorage: nil, now: .now))
            // This sample has no stored documents, so that inventory is header-only; the others have data rows.
            #expect(rows.count >= (kind == .documentsInventory ? 1 : 2), "\(kind.title) has the expected rows")
            let width = rows[0].count
            #expect(rows.allSatisfy { $0.count == width }, "\(kind.title) rows all have \(width) columns")
            #expect(!kind.summary.isEmpty && !kind.fileName.isEmpty)
        }
        _ = container
    }

    @Test func collectionSummaryContentIsCorrect() throws {
        let (container, watches) = try sampleWatches()
        let rows = parse(ReportBuilder.csv(.collectionSummary, watches: watches))
        let header = rows[0]
        #expect(rows.count == 1 + 7)                                                      // dream watches are excluded
        let submariner = try #require(rows.first { $0.contains("126610LV") })
        #expect(submariner[header.firstIndex(of: "Purchase Price") ?? 0] == "12500")
        #expect(submariner[header.firstIndex(of: "Estimated Value") ?? 0] == "14650")
        #expect(submariner[header.firstIndex(of: "Gain/Loss") ?? 0] == "2150")
        #expect(submariner[header.firstIndex(of: "Gain/Loss %") ?? 0] == "17.2")
        #expect(submariner[header.firstIndex(of: "Status") ?? 0] == "Owned")
        _ = container
    }

    @Test func insuranceInventoryListsOnlyOwnedWatchesWithSerials() throws {
        let (container, watches) = try sampleWatches()
        try WatchEditor.setArchived(true, for: [watches.first { $0.reference == "126334" }].compactMap { $0 }, in: container.mainContext)
        let rows = parse(ReportBuilder.csv(.insuranceInventory, watches: watches))
        #expect(rows.count == 1 + 6)                                                      // 7 owned minus the archived one
        #expect(!rows.contains { $0.contains("126334") })
        let header = rows[0]
        #expect(rows.dropFirst().allSatisfy { !($0[header.firstIndex(of: "Serial Number") ?? 0]).isEmpty })
        #expect(rows.dropFirst().allSatisfy { !($0[header.firstIndex(of: "Insurance Value") ?? 0]).isEmpty })
    }

    @Test func maintenanceAndTimingReportsReflectTheData() throws {
        let (container, watches) = try sampleWatches()
        let maintenance = parse(ReportBuilder.csv(.maintenance, watches: watches))
        let datejust = try #require(maintenance.first { $0.contains("126334") })
        #expect(datejust[maintenance[0].firstIndex(of: "Status") ?? 0] == "Upcoming")
        #expect(datejust[maintenance[0].firstIndex(of: "Service Records") ?? 0] == "1")
        #expect(datejust[maintenance[0].firstIndex(of: "Total Service Cost") ?? 0] == "850")

        let timing = parse(ReportBuilder.csv(.timing, watches: watches))
        let hublot = try #require(timing.first { $0.contains("542.NX.1171.RX") })
        #expect(hublot[timing[0].firstIndex(of: "Timing Health") ?? 0] == "Attention")
        #expect(hublot[timing[0].firstIndex(of: "Sessions") ?? 0] == "5")
        #expect(hublot[timing[0].firstIndex(of: "Measurements") ?? 0] == "25")
        _ = container
    }

    @Test func documentsInventoryReportsMissingFiles() throws {
        let storeDir = URL.temporaryDirectory.appending(path: "chrono-report-\(UUID().uuidString)", directoryHint: .isDirectory)
        defer { try? FileManager.default.removeItem(at: storeDir) }
        let storage = FileDocumentStorage(directory: storeDir)
        let container = try PersistenceController.makeInMemoryContainer()
        try SampleData.populate(container.mainContext, documentStorage: storage)
        let watches = try container.mainContext.fetch(FetchDescriptor<Watch>())

        var rows = parse(ReportBuilder.csv(.documentsInventory, watches: watches, documentStorage: storage))
        #expect(rows.count == 1 + 4)
        let present = rows[0].firstIndex(of: "File Present") ?? 0
        #expect(rows.dropFirst().allSatisfy { $0[present] == "Yes" })

        let first = try #require(watches.flatMap(\.allDocuments).first)
        try storage.delete(fileName: try #require(first.storedFileName))
        rows = parse(ReportBuilder.csv(.documentsInventory, watches: watches, documentStorage: storage))
        #expect(rows.dropFirst().filter { $0[present] == "No" }.count == 1)
    }

    @Test func backupRoundTripsEveryRelationship() throws {
        let (container, watches) = try sampleWatches()
        let backup = CollectionBackup.make(from: watches, now: Date(timeIntervalSince1970: 1_800_000_000))
        let data = try backup.encoded()
        let decoded = try CollectionBackup.decode(data)

        #expect(decoded.formatVersion == CollectionBackup.currentVersion && decoded.app == "Bezel")
        #expect(decoded.watches.count == watches.count)               // dream watches are backed up too
        func total(_ keyPath: KeyPath<CollectionBackup.WatchBackup, Int>) -> Int { decoded.watches.reduce(0) { $0 + $1[keyPath: keyPath] } }
        let context = container.mainContext
        #expect(total(\.pricePoints.count) == (try context.fetchCount(FetchDescriptor<PricePoint>())))
        #expect(total(\.timingSessions.count) == (try context.fetchCount(FetchDescriptor<TimingSession>())))
        #expect(decoded.watches.flatMap(\.timingSessions).reduce(0) { $0 + $1.measurements.count } == (try context.fetchCount(FetchDescriptor<TimingMeasurement>())))
        #expect(total(\.serviceRecords.count) == (try context.fetchCount(FetchDescriptor<ServiceRecord>())))
        #expect(total(\.serviceTasks.count) == (try context.fetchCount(FetchDescriptor<ServiceTask>())))
        #expect(total(\.wearLogs.count) == (try context.fetchCount(FetchDescriptor<WearLog>())))
        #expect(decoded.watches.filter { $0.dream != nil }.count == 2)

        let submariner = try #require(decoded.watches.first { $0.reference == "126610LV" })
        #expect(submariner.purchasePrice == 12_500 && submariner.currentEstimatedValue == 14_650)
        #expect(submariner.purchaseRecord?.purchasedFrom == "Sample Retailer")
        let original = try #require(watches.first { $0.reference == "126610LV" })
        #expect(submariner.id == original.id)
        #expect(submariner.pricePoints.map(\.date) == submariner.pricePoints.map(\.date).sorted())

        let text = String(decoding: data, as: UTF8.self)
        #expect(text.contains("\"formatVersion\""))
        #expect(text.contains("\"exportedAt\" : \"2027-01-15T08:00:00Z\""))                // ISO 8601, readable anywhere
    }

    @Test func documentBackupKeepsTheServiceRecordLink() throws {
        let storeDir = URL.temporaryDirectory.appending(path: "chrono-backup-\(UUID().uuidString)", directoryHint: .isDirectory)
        defer { try? FileManager.default.removeItem(at: storeDir) }
        let container = try PersistenceController.makeInMemoryContainer()
        try SampleData.populate(container.mainContext, documentStorage: FileDocumentStorage(directory: storeDir))
        let watches = try container.mainContext.fetch(FetchDescriptor<Watch>())
        let decoded = try CollectionBackup.decode(CollectionBackup.make(from: watches).encoded())
        let datejust = try #require(decoded.watches.first { $0.reference == "126334" })
        let linked = try #require(datejust.documents.first)
        #expect(linked.serviceRecordID == datejust.serviceRecords.first?.id)
        #expect(linked.storedFileName != nil && linked.type == .serviceInvoice)
    }
}
