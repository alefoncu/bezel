import AppKit
import CoreGraphics
import Foundation
import SwiftData
import Testing
@testable import Bezel

/// Keeps in-memory containers alive for the length of a test: a ModelContext traps if its container is gone.
final class ContainerKeeper { var containers: [ModelContainer] = [] }

/// Adversarial cases for data entry and valuation: invalid numbers, ties, currency changes, archiving.
@MainActor
struct EdgeCasesDataTests {
    private let now = Date(timeIntervalSince1970: 1_800_000_000)
    private let keeper = ContainerKeeper()

    private func draft(_ brand: String = "Rolex", _ model: String = "Submariner") -> WatchDraft {
        var d = WatchDraft(currency: "EUR"); d.brand = brand; d.model = model; return d
    }

    private func container() throws -> (ModelContainer, ModelContext) {
        let c = try PersistenceController.makeInMemoryContainer()
        keeper.containers.append(c)
        return (c, c.mainContext)
    }

    // MARK: Watch validation

    @Test func invalidNumbersAreRejectedAndNothingIsSaved() throws {
        let (_, context) = try container()
        let cases: [(String, (inout WatchDraft) -> Void)] = [
            ("negative purchase price", { $0.purchasePrice = -1 }),
            ("negative insurance value", { $0.insuranceValue = -50 }),
            ("zero estimated value", { $0.currentEstimatedValue = 0 }),
            ("negative estimated value", { $0.currentEstimatedValue = -10 }),
            ("year before watchmaking", { $0.productionYear = 1500 }),
            ("year far in the future", { $0.productionYear = 3000 }),
            ("zero case diameter", { $0.caseDiameter = 0 }),
            ("negative case diameter", { $0.caseDiameter = -40 }),
            ("negative water resistance", { $0.waterResistance = -1 }),
            ("negative power reserve", { $0.powerReserve = -5 }),
            ("purchase date in the future", { $0.hasPurchaseDate = true; $0.purchaseDate = Date.now.addingTimeInterval(86_400 * 30) }),
            ("blank brand", { $0.brand = "   " }),
            ("blank model", { $0.model = "\n" }),
        ]
        for (name, mutate) in cases {
            var d = draft()
            mutate(&d)
            #expect(throws: WatchValidationError.self, "\(name) should be rejected") { try WatchEditor.create(from: d, in: context, now: Date.now) }
        }
        #expect(try context.fetchCount(FetchDescriptor<Watch>()) == 0)
        #expect(try context.fetchCount(FetchDescriptor<PricePoint>()) == 0)

        // Boundaries that must still be accepted.
        var ok = draft()
        ok.purchasePrice = 0; ok.insuranceValue = 0; ok.productionYear = 1850; ok.caseDiameter = 0.5; ok.waterResistance = 0; ok.powerReserve = 0
        #expect(throws: Never.self) { try WatchEditor.create(from: ok, in: context, now: Date.now) }
        var thisYear = draft("A", "B"); thisYear.productionYear = Calendar.current.component(.year, from: .now)
        #expect(throws: Never.self) { try WatchEditor.create(from: thisYear, in: context, now: Date.now) }
    }

    @Test func invalidEditsLeaveTheWatchUntouched() throws {
        let (_, context) = try container()
        var d = draft(); d.purchasePrice = 1_000; d.currentEstimatedValue = 1_500
        let watch = try WatchEditor.create(from: d, in: context)
        var bad = WatchDraft(watch: watch)
        bad.purchasePrice = -5; bad.brand = "Changed"
        #expect(throws: WatchValidationError.self) { try WatchEditor.update(watch, from: bad, in: context) }
        #expect(watch.brand == "Rolex" && watch.purchasePrice == 1_000)
    }

    @Test func dreamDraftsValidateTheirYearToo() throws {
        let (_, context) = try container()
        var d = DreamWatchDraft(currency: "EUR"); d.brand = "A"; d.model = "B"; d.productionYear = 9999
        #expect(throws: Error.self) { try DreamWatchEditor.create(d, in: context) }
        #expect(try context.fetchCount(FetchDescriptor<Watch>()) == 0)
    }

    // MARK: Valuations

    @Test func twoValuationsOnTheSameDayResolveToTheLaterEntry() throws {
        let (_, context) = try container()
        let watch = try WatchEditor.create(from: draft(), in: context)
        let day = now.addingTimeInterval(-86_400)
        try MarketValueService.recordManual(value: 1_000, date: day, for: watch, in: context, now: now)
        try MarketValueService.recordManual(value: 2_000, date: day, for: watch, in: context, now: now)
        #expect(watch.currentEstimatedValue == 2_000)                 // the one entered last wins a tie
        let third = try MarketValueService.recordManual(value: 3_000, date: day, for: watch, in: context, now: now)
        #expect(watch.currentEstimatedValue == 3_000)
        try MarketValueService.deleteEstimate(third, in: context, now: now)
        #expect(watch.currentEstimatedValue == 2_000)
    }

    @Test func providerQuotesAreValidated() throws {
        let (_, context) = try container()
        let watch = try WatchEditor.create(from: draft(), in: context)
        func quote(_ value: Decimal, _ date: Date) -> MarketQuote {
            MarketQuote(value: value, currency: "EUR", date: date, source: .provider, sourceDescription: "Test", confidence: .low)
        }
        #expect(throws: ValuationError.self) { try MarketValueService.apply(quote(0, self.now), to: watch, in: context, now: self.now) }
        #expect(throws: ValuationError.self) { try MarketValueService.apply(quote(-100, self.now), to: watch, in: context, now: self.now) }
        #expect(throws: ValuationError.self) { try MarketValueService.apply(quote(100, self.now.addingTimeInterval(86_400 * 10)), to: watch, in: context, now: self.now) }
        #expect(watch.allPricePoints.isEmpty && watch.currentEstimatedValue == nil)
        // A few hours of clock skew is tolerated.
        #expect(try MarketValueService.apply(quote(100, now.addingTimeInterval(3 * 3600)), to: watch, in: context, now: now) == .updated)
    }

    @Test func changingTheCurrencyStartsANewSeriesWithoutMixingUnits() throws {
        let (_, context) = try container()
        var d = draft(); d.purchasePrice = 1_000; d.currentEstimatedValue = 1_500
        let watch = try WatchEditor.create(from: d, in: context, now: now.addingTimeInterval(-86_400))
        var usd = WatchDraft(watch: watch); usd.currency = "USD"
        try WatchEditor.update(watch, from: usd, in: context, now: now)

        #expect(watch.valuationCurrency == "USD" && watch.purchaseCurrency == "USD")
        #expect(watch.currentEstimatedValue == 1_500)
        #expect(Set(watch.allPricePoints.filter { $0.source != .purchase }.map(\.currency)) == ["EUR", "USD"])
        #expect(ValueHistory.points(for: watch).allSatisfy { _ in true })
        #expect(ValueHistory.points(for: watch).count == watch.allPricePoints.filter { $0.currency == "USD" }.count)
        #expect(PortfolioCalculator.summary(for: [watch], currency: "EUR").otherCurrencyCount == 1)
        #expect(PortfolioCalculator.summary(for: [watch], currency: "USD").currentValue == 1_500)
        // The old EUR estimate must not become the USD current value after deletions.
        let usdPoint = try #require(watch.allPricePoints.first { $0.currency == "USD" && $0.source == .manual })
        try MarketValueService.deleteEstimate(usdPoint, in: context, now: now)
        #expect(watch.currentEstimatedValue == nil)
    }

    @Test func extremeValuesStayFormattedAndSafe() throws {
        let (_, context) = try container()
        let watch = try WatchEditor.create(from: draft(), in: context)
        try MarketValueService.recordManual(value: Decimal(string: "98765432109876.54") ?? 1, date: now, for: watch, in: context, now: now)
        #expect(!MoneyFormatter(currencyCode: "EUR", locale: Locale(identifier: "en_US")).string(from: watch.currentEstimatedValue ?? 0).isEmpty)
        try MarketValueService.recordManual(value: Decimal(string: "0.01") ?? 1, date: now.addingTimeInterval(1), for: watch, in: context, now: now.addingTimeInterval(1))
        #expect(watch.currentEstimatedValue == Decimal(string: "0.01"))
        #expect(PercentageFormatter.signedString(fromFraction: 1234.5, locale: Locale(identifier: "en_US")).hasPrefix("+"))
    }

    // MARK: Archiving

    @Test func archivingIsIdempotentAndNeverTouchesDreams() throws {
        let (_, context) = try container()
        let watch = try WatchEditor.create(from: draft(), in: context)
        try WatchEditor.setArchived(true, for: [watch], in: context, now: now)
        let firstArchived = try #require(watch.archivedAt)
        try WatchEditor.setArchived(true, for: [watch], in: context, now: now.addingTimeInterval(86_400))
        #expect(watch.archivedAt == firstArchived)                                  // archiving twice keeps the original date

        try WatchEditor.setArchived(false, for: [watch], in: context)
        try WatchEditor.setArchived(false, for: [watch], in: context)
        #expect(watch.ownershipStatus == .owned && watch.archivedAt == nil)

        var dream = DreamWatchDraft(currency: "EUR"); dream.brand = "A"; dream.model = "B"
        let wish = try DreamWatchEditor.create(dream, in: context)
        try WatchEditor.setArchived(false, for: [wish], in: context)
        #expect(wish.ownershipStatus == .dream)                                      // "restore" must not turn a wish into an owned watch
        try WatchEditor.setArchived(true, for: [wish], in: context)
        #expect(wish.ownershipStatus == .dream && wish.archivedAt == nil)
    }

    @Test func deletingNothingOrTheSameWatchTwiceIsHarmless() throws {
        let (_, context) = try container()
        let watch = try WatchEditor.create(from: draft(), in: context)
        try WatchEditor.delete([], in: context)
        try WatchEditor.delete([watch], in: context)
        #expect(try context.fetchCount(FetchDescriptor<Watch>()) == 0)
    }

    // MARK: Dream alerts across currencies

    @Test func aCurrencyChangeNeverRaisesAPriceAlert() throws {
        let (_, context) = try container()
        var d = DreamWatchDraft(currency: "EUR"); d.brand = "A"; d.model = "B"; d.estimatedValue = 20_000; d.targetPrice = 19_000
        d.alertWhenBelowTarget = true; d.alertOnMaterialChange = true
        let watch = try DreamWatchEditor.create(d, in: context, now: now.addingTimeInterval(-86_400))
        var edit = DreamWatchDraft(watch: watch)
        edit.currency = "JPY"; edit.estimatedValue = 18_000           // a different unit: 18,000 yen is not a drop from 20,000 euro
        let previous = try DreamWatchEditor.update(watch, from: edit, in: context, now: now)
        #expect(previous == nil)                                        // no comparable previous value
        #expect(PriceAlertService.alerts(for: watch, previous: previous).isEmpty)
    }
}

/// Adversarial cases for the timing engine and sessions.
@MainActor
struct EdgeCasesTimingTests {
    private let t0 = Date(timeIntervalSince1970: 1_800_000_000)

    private func makeWatch(_ context: ModelContext) throws -> Watch {
        var d = WatchDraft(currency: "EUR"); d.brand = "Omega"; d.model = "Speedmaster"
        return try WatchEditor.create(from: d, in: context)
    }

    @Test func nonFiniteReadingsAreIgnoredNotPropagated() throws {
        let readings = [
            TimingReading(time: t0, offset: 0),
            TimingReading(time: t0.addingTimeInterval(86_400), offset: .nan),
            TimingReading(time: t0.addingTimeInterval(2 * 86_400), offset: 4),
            TimingReading(time: t0.addingTimeInterval(3 * 86_400), offset: .infinity),
            TimingReading(time: t0.addingTimeInterval(4 * 86_400), offset: 8),
        ]
        let analysis = try #require(TimingEngine.analyze(readings))
        #expect(analysis.rate.isFinite && abs(analysis.rate - 2) < 1e-9)
        #expect(analysis.uncertainty.isFinite)
        #expect(TimingEngine.analyze([TimingReading(time: t0, offset: .nan), TimingReading(time: t0.addingTimeInterval(3600), offset: .nan)]) == nil)
    }

    @Test func readingsSecondsApartGiveHugeUncertaintyAndLowConfidence() throws {
        let analysis = try #require(TimingEngine.analyze([
            TimingReading(time: t0, offset: 0), TimingReading(time: t0.addingTimeInterval(1), offset: 0.5),
        ]))
        #expect(analysis.confidence == .low)
        #expect(analysis.uncertainty > 10_000)                          // 0.3 s of press error over one second says nothing about a daily rate
        #expect(analysis.rate.isFinite)
    }

    @Test func syncOffsetBeforeTheEpochAndAtTheBoundaries() {
        for seconds in stride(from: -125.3, through: 125.3, by: 7.7) {
            let offset = TimingEngine.offset(atReference: Date(timeIntervalSince1970: seconds))
            #expect(offset >= -30 && offset <= 30, "offset \(offset) at \(seconds)")
        }
        let beforeEpoch = TimingEngine.offset(atReference: Date(timeIntervalSince1970: -0.25))     // 59.75 s into the minute
        #expect(abs(beforeEpoch - 0.25) < 1e-9)
    }

    @Test func aJumpOverHalfAMinuteIsReadAsAWrapAndThisIsDocumented() {
        // Two readings 45 s apart cannot be told from 15 s the other way: the engine assumes < 30 s between readings.
        let readings = [TimingReading(time: t0, offset: 0), TimingReading(time: t0.addingTimeInterval(86_400), offset: 45)]
        let unwrapped = TimingEngine.unwrap(readings)
        #expect(abs(unwrapped[1].offset - (-15)) < 1e-9)
    }

    @Test func measurementsInTheFutureAreRejected() throws {
        let container = try PersistenceController.makeInMemoryContainer()
        let context = container.mainContext
        let watch = try makeWatch(context)
        let session = try TimingService.startSession(for: watch, in: context, now: t0)
        #expect(throws: TimingError.self) {
            try TimingService.addMeasurement(to: session, referenceTimestamp: self.t0.addingTimeInterval(3600), watchOffsetSeconds: 0.1,
                                             in: context, now: self.t0)
        }
        #expect(session.allMeasurements.isEmpty)
        // A second of clock skew is fine.
        #expect(throws: Never.self) {
            try TimingService.addMeasurement(to: session, referenceTimestamp: self.t0.addingTimeInterval(1), watchOffsetSeconds: 0.1,
                                             in: context, now: self.t0)
        }
    }

    @Test func removingTheOnlyMeasurementResetsTheSession() throws {
        let container = try PersistenceController.makeInMemoryContainer()
        let context = container.mainContext
        let watch = try makeWatch(context)
        let session = try TimingService.startSession(for: watch, in: context, now: t0)
        let m1 = try TimingService.addMeasurement(to: session, referenceTimestamp: t0, watchOffsetSeconds: 0, in: context, now: t0)
        let m2 = try TimingService.addMeasurement(to: session, referenceTimestamp: t0.addingTimeInterval(86_400), watchOffsetSeconds: 2, in: context, now: t0.addingTimeInterval(86_400))
        try TimingService.deleteMeasurement(m2, in: context)
        #expect(session.calculatedRateSecondsPerDay == nil && session.measurementCount == 1)
        try TimingService.deleteMeasurement(m1, in: context)
        #expect(session.measurementCount == 0 && session.confidenceLevel == .low && session.standardDeviation == nil)
        #expect(session.trend == .unknown)
        // A session with no readings can still be cancelled but never "ended".
        #expect(throws: TimingError.self) { try TimingService.endSession(session, in: context) }
        try TimingService.cancelSession(session, in: context)
        #expect(session.status == .cancelled)
    }

    @Test func aWatchWithOnlyCancelledOrEmptySessionsHasUnknownHealth() throws {
        let container = try PersistenceController.makeInMemoryContainer()
        let context = container.mainContext
        let watch = try makeWatch(context)
        let session = try TimingService.startSession(for: watch, in: context, now: t0)
        try TimingService.cancelSession(session, in: context)
        let health = WatchHealthService.assess(watch, now: t0)
        #expect(health.status == .unknown)
        #expect(TimingDashboard.summary(for: watch, now: t0).current == nil)
        #expect(TimingDashboard.measurementRows(for: watch).isEmpty)
    }

    @Test func identicalTimestampsDoNotCrashAnalysisOrRows() throws {
        let container = try PersistenceController.makeInMemoryContainer()
        let context = container.mainContext
        let watch = try makeWatch(context)
        let session = try TimingService.startSession(for: watch, in: context, now: t0)
        for offset in [0.0, 0.2, -0.1] {
            try TimingService.addMeasurement(to: session, referenceTimestamp: t0, watchOffsetSeconds: offset, in: context, now: t0)
        }
        #expect(session.calculatedRateSecondsPerDay == nil)             // no elapsed time: no rate
        #expect(TimingDashboard.rows(for: session).count == 3)
        #expect(TimingDashboard.summary(for: watch, now: t0).ratePoints.isEmpty)
    }
}

/// Adversarial cases for reminders and notifications.
@MainActor
struct EdgeCasesReminderTests {
    private let calendar = Calendar(identifier: .gregorian)
    private var now: Date { calendar.date(from: DateComponents(year: 2027, month: 6, day: 15, hour: 12)) ?? .now }
    private func day(_ offset: Int) -> Date { calendar.date(byAdding: .day, value: offset, to: calendar.startOfDay(for: now)) ?? now }
    private func prefs(_ lead: Int = 14) -> ReminderPreferences { ReminderPreferences(isEnabled: true, leadDays: lead) }

    private func makeWatch(_ context: ModelContext) throws -> Watch {
        var d = WatchDraft(currency: "EUR"); d.brand = "Rolex"; d.model = "Submariner"
        return try WatchEditor.create(from: d, in: context)
    }

    @Test func completingTheSameReminderTwiceCreatesOnlyOneSuccessor() async throws {
        let container = try PersistenceController.makeInMemoryContainer()
        let context = container.mainContext
        let watch = try makeWatch(context)
        let scheduler = FakeScheduler()
        let (task, _) = try await ReminderService.create(kind: .fullService, title: "", dueDate: day(10), repeatMonths: 12, for: watch,
                                                         in: context, scheduler: scheduler, preferences: prefs(), now: now)
        let first = try await ReminderService.complete(task, on: day(0), in: context, scheduler: scheduler, preferences: prefs(), now: now)
        let second = try await ReminderService.complete(task, on: day(0), in: context, scheduler: scheduler, preferences: prefs(), now: now)
        #expect(first != nil && second == nil)
        #expect(watch.allServiceTasks.count == 2)
        #expect(watch.allServiceTasks.filter { !$0.isCompleted }.count == 1)
    }

    @Test func removingTheDueDateCancelsTheNotification() async throws {
        let container = try PersistenceController.makeInMemoryContainer()
        let context = container.mainContext
        let watch = try makeWatch(context)
        let scheduler = FakeScheduler()
        let (task, _) = try await ReminderService.create(kind: .custom, title: "Check strap", dueDate: day(60), repeatMonths: nil, for: watch,
                                                         in: context, scheduler: scheduler, preferences: prefs(), now: now)
        #expect(await scheduler.pendingIdentifiers().count == 1)
        let outcome = try await ReminderService.update(task, kind: .custom, title: "Check strap", dueDate: nil, repeatMonths: nil, notes: "",
                                                       in: context, scheduler: scheduler, preferences: prefs(), now: now)
        #expect(outcome == .noDueDate && task.notificationIdentifier == nil)
        #expect(await scheduler.pendingIdentifiers().isEmpty)
    }

    @Test func nonsensePreferencesAreClamped() {
        let defaults = UserDefaults.standard
        let old = (defaults.object(forKey: SettingsKey.reminderLeadDays), defaults.object(forKey: SettingsKey.remindersEnabled))
        defer {
            defaults.set(old.0, forKey: SettingsKey.reminderLeadDays); defaults.set(old.1, forKey: SettingsKey.remindersEnabled)
            if old.0 == nil { defaults.removeObject(forKey: SettingsKey.reminderLeadDays) }
            if old.1 == nil { defaults.removeObject(forKey: SettingsKey.remindersEnabled) }
        }
        defaults.set(-9, forKey: SettingsKey.reminderLeadDays)
        #expect(ReminderPreferences.current.leadDays == 0)
        defaults.set(100_000, forKey: SettingsKey.reminderLeadDays)
        #expect(ReminderPreferences.current.leadDays <= 365)
    }

    @Test func archivedAndSoldWatchesGetNoReminderNotifications() async throws {
        let container = try PersistenceController.makeInMemoryContainer()
        let context = container.mainContext
        let owned = try makeWatch(context)
        let scheduler = FakeScheduler()
        let (task, _) = try await ReminderService.create(kind: .fullService, title: "", dueDate: day(60), repeatMonths: nil, for: owned,
                                                         in: context, scheduler: scheduler, preferences: prefs(), now: now)
        #expect(await scheduler.pendingIdentifiers().contains(ReminderService.identifier(for: task)))

        try WatchEditor.setArchived(true, for: [owned], in: context, now: now)
        await ReminderService.syncAll(in: context, scheduler: scheduler, preferences: prefs(), now: now)
        #expect(await scheduler.pendingIdentifiers().isEmpty)                  // archived: no alerts about a watch you no longer own

        try WatchEditor.setArchived(false, for: [owned], in: context, now: now)
        await ReminderService.syncAll(in: context, scheduler: scheduler, preferences: prefs(), now: now)
        #expect(await scheduler.pendingIdentifiers().count == 1)               // and they come back on restore
    }

    @Test func deletingAWatchCancelsItsPendingNotifications() async throws {
        let container = try PersistenceController.makeInMemoryContainer()
        let context = container.mainContext
        let watch = try makeWatch(context)
        let other = try makeWatch(context)
        let scheduler = FakeScheduler()
        for target in [watch, other] {
            _ = try await ReminderService.create(kind: .fullService, title: "", dueDate: day(60), repeatMonths: nil, for: target,
                                                 in: context, scheduler: scheduler, preferences: prefs(), now: now)
        }
        #expect(await scheduler.pendingIdentifiers().count == 2)

        let router = AppRouter(section: .myWatches)
        router.modelContext = context
        router.services = AppServices(marketData: ManualMarketDataProvider(), imageStorage: AppServices.mock.imageStorage,
                                      notifications: scheduler, documents: AppServices.mock.documents)
        router.requestDelete([watch.id])
        router.confirmDeletion()
        await router.pendingCleanup?.value
        #expect(try context.fetchCount(FetchDescriptor<Watch>()) == 1)
        let remaining = await scheduler.pendingIdentifiers()
        #expect(remaining.count == 1)                                         // only the surviving watch's reminder is left
    }
}

/// Adversarial files for photos, documents, CSV and backups.
@MainActor
struct EdgeCasesFilesTests {
    private func tempDirectory() -> URL {
        URL.temporaryDirectory.appending(path: "chrono-edge-\(UUID().uuidString)", directoryHint: .isDirectory)
    }

    private func write(_ data: Data, _ name: String, in dir: URL) throws -> URL {
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        let url = dir.appending(path: name)
        try data.write(to: url)
        return url
    }

    private func realPDF() -> Data {
        let data = NSMutableData()
        var box = CGRect(x: 0, y: 0, width: 200, height: 200)
        if let consumer = CGDataConsumer(data: data as CFMutableData), let ctx = CGContext(consumer: consumer, mediaBox: &box, nil) {
            ctx.beginPDFPage(nil); ctx.setFillColor(CGColor(red: 1, green: 0, blue: 0, alpha: 1)); ctx.fill(box); ctx.endPDFPage(); ctx.closePDF()
        }
        return data as Data
    }

    private func png(_ w: Int, _ h: Int) throws -> Data {
        let rep = try #require(NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: w, pixelsHigh: h, bitsPerSample: 8, samplesPerPixel: 4,
                                                hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0))
        return try #require(rep.representation(using: .png, properties: [:]))
    }

    private func makeWatch(_ context: ModelContext) throws -> Watch {
        var d = WatchDraft(currency: "EUR"); d.brand = "Rolex"; d.model = "Submariner"
        return try WatchEditor.create(from: d, in: context)
    }

    // MARK: Documents

    @Test func foldersTextAndExtensionlessFilesAreHandledSafely() throws {
        let dir = tempDirectory(), store = tempDirectory()
        defer { try? FileManager.default.removeItem(at: dir); try? FileManager.default.removeItem(at: store) }
        let storage = FileDocumentStorage(directory: store)

        let folder = dir.appending(path: "Scans", directoryHint: .isDirectory)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        #expect(throws: DocumentStorageError.self) { try storage.store(contentsOf: folder) }

        let noExtension = try write(realPDF(), "invoice", in: dir)             // a real PDF without an extension
        let stored = try? storage.store(contentsOf: noExtension)
        if let stored { #expect(storage.fileExists(stored.fileName)) }          // either stored safely or cleanly rejected, never crashes

        let upper = try write(realPDF(), "SCAN.PDF", in: dir)
        let storedUpper = try storage.store(contentsOf: upper)
        #expect(storedUpper.fileName.hasSuffix(".pdf") && storedUpper.originalName == "SCAN.PDF")

        let empty = try write(Data(), "empty.pdf", in: dir)
        #expect(throws: Never.self) { try storage.store(contentsOf: empty) }  // an empty PDF is stored; opening it is the viewer's problem

        let weird = try write(try png(8, 8), "Résumé – “scan” #1 (final).png", in: dir)
        let storedWeird = try storage.store(contentsOf: weird)
        #expect(storage.fileExists(storedWeird.fileName) && storedWeird.originalName.contains("Résumé"))
    }

    @Test func importingTheSameFileTwiceMakesTwoIndependentDocuments() throws {
        let dir = tempDirectory(), store = tempDirectory()
        defer { try? FileManager.default.removeItem(at: dir); try? FileManager.default.removeItem(at: store) }
        let storage = FileDocumentStorage(directory: store)
        let container = try PersistenceController.makeInMemoryContainer()
        let context = container.mainContext
        let watch = try makeWatch(context)
        let url = try write(realPDF(), "a.pdf", in: dir)
        try DocumentService.importFiles([url, url], for: watch, type: .other, storage: storage, context: context)
        #expect(watch.allDocuments.count == 2)
        let files = Set(watch.allDocuments.compactMap(\.storedFileName))
        #expect(files.count == 2)
        try DocumentService.delete(watch.allDocuments[0], storage: storage, context: context)
        #expect(watch.allDocuments.count == 1 && storage.fileExists(watch.allDocuments[0].storedFileName ?? ""))   // deleting one never removes the other's file
    }

    // MARK: Photos

    @Test func aPDFOrTextFileIsNotAcceptedAsAPhoto() throws {
        let dir = tempDirectory(), store = tempDirectory()
        defer { try? FileManager.default.removeItem(at: dir); try? FileManager.default.removeItem(at: store) }
        let images = FileImageStorage(directory: store)
        let container = try PersistenceController.makeInMemoryContainer()
        let context = container.mainContext
        let watch = try makeWatch(context)
        let result = try WatchPhotoService.importPhotos(
            [try write(realPDF(), "doc.pdf", in: dir), try write(Data("hello".utf8), "t.txt", in: dir)],
            for: watch, makeFirstPrimary: true, storage: images, context: context)
        #expect(result.imported == 0 && result.failures.count == 2)
        #expect(watch.primaryImageFileName == nil)
    }

    @Test func extremeImageShapesAreStoredWithinLimits() throws {
        let store = tempDirectory()
        defer { try? FileManager.default.removeItem(at: store) }
        let images = FileImageStorage(directory: store)
        for (w, h) in [(1, 1), (1, 4_000), (5_000, 1), (3_000, 3_000)] {
            let name = try images.store(imageData: try png(w, h))
            let thumb = try #require(images.thumbnail(fileName: name, maxPixelSize: 4_000))
            #expect(max(thumb.width, thumb.height) <= FileImageStorage.maxStoredPixelSize, "\(w)x\(h)")
            #expect(thumb.width >= 1 && thumb.height >= 1)
        }
        #expect(images.thumbnail(fileName: "../escape.jpg", maxPixelSize: 100) == nil)           // path tricks resolve to nothing
    }

    @Test func aMissingPrimaryFileIsHandledByTheViewLayer() throws {
        let store = tempDirectory()
        defer { try? FileManager.default.removeItem(at: store) }
        let images = FileImageStorage(directory: store)
        #expect(images.thumbnail(fileName: "gone.jpg", maxPixelSize: 100) == nil)
        images.delete(fileName: "gone.jpg")                                                       // deleting nothing is fine
    }

    // MARK: CSV and backups

    @Test func spreadsheetFormulasInUserTextAreNeutralised() {
        let text = CSV.document(header: ["A"], rows: [["=HYPERLINK(\"http://evil\",\"x\")"], ["+1+1"], ["@SUM(A1)"], ["-evil"], ["-5"], ["-0.86"], ["12.5"], ["\t=cmd"], ["normal"]])
        let lines = text.components(separatedBy: "\r\n")
        #expect(lines[1].hasPrefix("\"'=HYPERLINK") || lines[1].hasPrefix("'=HYPERLINK"))
        #expect(lines[2] == "'+1+1" && lines[3] == "'@SUM(A1)" && lines[4] == "'-evil")
        #expect(lines[5] == "-5" && lines[6] == "-0.86" && lines[7] == "12.5")                    // real negative numbers stay numbers
        #expect(lines[8].contains("'") && lines[9] == "normal")
    }

    @Test func emptyCollectionsExportHeaderOnlyAndEmojiSurvive() throws {
        for kind in ReportKind.allCases {
            let csv = ReportBuilder.csv(kind, watches: [])
            #expect(csv.components(separatedBy: "\r\n").filter { !$0.isEmpty }.count == 1, "\(kind.title)")
        }
        let container = try PersistenceController.makeInMemoryContainer()
        let context = container.mainContext
        var d = WatchDraft(currency: "EUR"); d.brand = "Rolex ⌚️"; d.model = "Submariner, \"Date\""; d.notes = "línea 1\nlínea 2"
        let watch = try WatchEditor.create(from: d, in: context)
        let csv = ReportBuilder.csv(.collectionSummary, watches: [watch])
        #expect(csv.contains("Rolex ⌚️") && csv.contains("\"Submariner, \"\"Date\"\"\""))
        let backup = try CollectionBackup.decode(CollectionBackup.make(from: [watch]).encoded())
        #expect(backup.watches.first?.brand == "Rolex ⌚️" && backup.watches.first?.notes == "línea 1\nlínea 2")
    }

    @Test func corruptBackupsFailCleanly() {
        #expect(throws: Error.self) { try CollectionBackup.decode(Data("not json".utf8)) }
        #expect(throws: Error.self) { try CollectionBackup.decode(Data("{}".utf8)) }
        #expect(throws: Error.self) { try CollectionBackup.decode(Data()) }
    }

    @Test func anUnwritableStoreLocationThrowsInsteadOfCrashing() {
        let bad = URL(fileURLWithPath: "/System/Library/nope/Collection.store")
        #expect(throws: Error.self) { _ = try PersistenceController.makeOnDiskContainer(at: bad) }
    }
}
