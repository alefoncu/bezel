import CoreSpotlight
import Foundation
import SwiftData
import Testing
@testable import Bezel

/// Tests for the features inspired by the Apple Design Awards: greetings, Surprise Me, protected backups,
/// on-device extraction mapping, privacy in widgets and Spotlight, and the new router actions.
@MainActor
struct DesignAwardsFeaturesTests {
    private let calendar = Calendar(identifier: .gregorian)
    private func date(_ day: Int, hour: Int = 12) -> Date {
        calendar.date(from: DateComponents(year: 2027, month: 6, day: day, hour: hour)) ?? .now
    }

    private func makeWatch(_ context: ModelContext, _ model: String, value: Decimal? = nil, price: Decimal? = nil) throws -> Watch {
        var draft = WatchDraft(currency: "EUR")
        draft.brand = "Rolex"; draft.model = model
        draft.purchasePrice = price; draft.currentEstimatedValue = value
        return try WatchEditor.create(from: draft, in: context, now: date(1))
    }

    // MARK: Day phase and greeting

    @Test func dayPhaseFollowsTheHour() {
        #expect(DayPhase(date: date(15, hour: 7), calendar: calendar) == .dawn)
        #expect(DayPhase(date: date(15, hour: 13), calendar: calendar) == .day)
        #expect(DayPhase(date: date(15, hour: 19), calendar: calendar) == .dusk)
        #expect(DayPhase(date: date(15, hour: 23), calendar: calendar) == .night)
        #expect(DayPhase(date: date(15, hour: 3), calendar: calendar) == .night)
    }

    @Test func greetingNamesTheWatchOnTheWristAndIsStablePerDay() throws {
        let container = try PersistenceController.makeInMemoryContainer()
        defer { withExtendedLifetime(container) {} }
        let context = container.mainContext
        let watch = try makeWatch(context, "Submariner")
        let before = DailyGreeting.message(for: [watch], now: date(15, hour: 9), calendar: calendar)
        #expect(!before.contains("Rolex Submariner"))
        #expect(before == DailyGreeting.message(for: [watch], now: date(15, hour: 9), calendar: calendar))
        #expect(before != DailyGreeting.message(for: [watch], now: date(15, hour: 23), calendar: calendar))

        try WearService.wear(watch, on: date(15), in: context, now: date(15), calendar: calendar)
        #expect(DailyGreeting.message(for: [watch], now: date(15), calendar: calendar).contains("Rolex Submariner"))
    }

    // MARK: Surprise Me

    @Test func surpriseWeightGrowsWithTimeUnworn() {
        let now = date(15)
        #expect(SurprisePicker.weight(for: nil, now: now, calendar: calendar) == 366)
        #expect(SurprisePicker.weight(for: date(5), now: now, calendar: calendar) == 11)
        #expect(SurprisePicker.weight(for: date(15), now: now, calendar: calendar) == 1)
        let longAgo = calendar.date(byAdding: .year, value: -5, to: now)
        #expect(SurprisePicker.weight(for: longAgo, now: now, calendar: calendar) == 366)
    }

    @Test func surprisePickerSkipsWornExcludedAndNonOwnedWatches() throws {
        let container = try PersistenceController.makeInMemoryContainer()
        defer { withExtendedLifetime(container) {} }
        let context = container.mainContext
        let worn = try makeWatch(context, "Worn")
        let free = try makeWatch(context, "Free")
        let dream = try makeWatch(context, "Dream")
        dream.ownershipStatus = .dream
        try WearService.wear(worn, on: date(15), in: context, now: date(15), calendar: calendar)

        var generator = SystemRandomNumberGenerator()
        for _ in 0..<20 {
            #expect(SurprisePicker.pick(from: [worn, free, dream], now: date(15), calendar: calendar, using: &generator)?.id == free.id)
        }
        // Excluding the only free watch falls back to the others, but never to a dream watch.
        let fallback = SurprisePicker.pick(from: [worn, free, dream], excluding: [free.id], now: date(15), calendar: calendar, using: &generator)
        #expect(fallback?.id == worn.id)
        #expect(SurprisePicker.pick(from: [], using: &generator) == nil)
        #expect(SurprisePicker.pick(from: [dream], using: &generator) == nil)
    }

    @Test func surprisePickerFavoursTheLongestUnworn() throws {
        let container = try PersistenceController.makeInMemoryContainer()
        defer { withExtendedLifetime(container) {} }
        let context = container.mainContext
        let recent = try makeWatch(context, "Recent")
        let neglected = try makeWatch(context, "Neglected")
        try WearService.wear(recent, on: date(14), in: context, now: date(15), calendar: calendar)
        try WearService.wear(neglected, on: calendar.date(byAdding: .day, value: -300, to: date(15)) ?? date(1), in: context, now: date(15), calendar: calendar)

        var generator = SystemRandomNumberGenerator()
        var neglectedPicks = 0
        for _ in 0..<300 where SurprisePicker.pick(from: [recent, neglected], now: date(15), calendar: calendar, using: &generator)?.id == neglected.id {
            neglectedPicks += 1
        }
        #expect(neglectedPicks > 240)   // expected ≈ 99%
    }

    // MARK: Protected backups

    @Test func vaultRoundTripsAndHidesTheContents() throws {
        let plain = Data("Rolex Submariner 126610LV".utf8)
        let sealed = try BackupVault.seal(plain, passphrase: "correct horse", iterations: 2000)
        #expect(BackupVault.isEncrypted(sealed))
        #expect(!BackupVault.isEncrypted(plain))
        #expect(sealed.range(of: Data("Submariner".utf8)) == nil)
        #expect(try BackupVault.open(sealed, passphrase: "correct horse") == plain)
        // Sealing twice gives different files (fresh salt and nonce).
        #expect(sealed != (try BackupVault.seal(plain, passphrase: "correct horse", iterations: 2000)))
    }

    @Test func vaultRejectsWrongPassphraseTamperingAndWeakPassphrases() throws {
        let sealed = try BackupVault.seal(Data("secret".utf8), passphrase: "long enough", iterations: 2000)
        #expect(throws: BackupVaultError.wrongPassphraseOrDamaged) { try BackupVault.open(sealed, passphrase: "wrong one!!") }

        var tampered = sealed
        tampered[tampered.count - 3] ^= 0xFF
        #expect(throws: BackupVaultError.wrongPassphraseOrDamaged) { try BackupVault.open(tampered, passphrase: "long enough") }

        // The cost and salt are authenticated: changing them is detected rather than silently accepted.
        var weakened = sealed
        weakened[BackupVault.magic.count + BackupVault.saltLength + 3] ^= 0x01
        #expect(throws: BackupVaultError.wrongPassphraseOrDamaged) { try BackupVault.open(weakened, passphrase: "long enough") }

        #expect(throws: BackupVaultError.notEncrypted) { try BackupVault.open(Data("{}".utf8), passphrase: "long enough") }
        #expect(throws: BackupVaultError.weakPassphrase) { try BackupVault.seal(Data(), passphrase: "short") }
        #expect(throws: BackupVaultError.wrongPassphraseOrDamaged) { try BackupVault.open(BackupVault.magic, passphrase: "long enough") }
    }

    @Test func verifierReadsBackWhatTheBackupHolds() throws {
        let container = try PersistenceController.makeInMemoryContainer()
        defer { withExtendedLifetime(container) {} }
        let context = container.mainContext
        let watch = try makeWatch(context, "Submariner", value: 12_000, price: 9_000)
        try WearService.wear(watch, on: date(15), in: context, now: date(15), calendar: calendar)
        let plain = try CollectionBackup.make(from: [watch]).encoded()
        let sealed = try BackupVault.seal(plain, passphrase: "a good passphrase", iterations: 2000)

        let result = try BackupVerifier.manifest(of: sealed, passphrase: "a good passphrase")
        #expect(result.manifest.watches == 1)
        #expect(result.manifest.wearDays == 1)
        #expect(result.backup.watches.first?.model == "Submariner")
        // Unencrypted backups verify too.
        #expect(try BackupVerifier.manifest(of: plain, passphrase: nil).manifest.watches == 1)
        #expect(throws: BackupVaultError.wrongPassphraseOrDamaged) { try BackupVerifier.manifest(of: sealed, passphrase: "nope nope nope") }
    }

    // MARK: On-device extraction mapping

    private func extracted(
        date: String = "2027-03-10", cost: Double = 450, currency: String = "eur", warranty: Int = 24
    ) -> ExtractedService {
        ExtractedService(kind: .fullService, date: date, provider: "  Atelier Roca ", cost: cost, currency: currency,
                         summary: "Complete overhaul.", partsReplaced: ["Mainspring", " ", "Gaskets"],
                         movementServiced: true, casePolished: false, braceletPolished: true,
                         waterResistanceTested: true, timingAdjusted: false, warrantyMonths: warranty)
    }

    @Test func extractionFillsTheDraftAndLeavesDoubtfulFieldsAlone() {
        var draft = ServiceRecordDraft(currency: "USD")
        draft.casePolished = true
        ServiceInvoiceExtractor.apply(extracted(), to: &draft, now: date(15), calendar: calendar)

        #expect(draft.serviceType == .fullService)
        #expect(calendar.isDate(draft.date, inSameDayAs: calendar.date(from: DateComponents(year: 2027, month: 3, day: 10))!))
        #expect(draft.serviceProvider == "Atelier Roca")
        #expect(draft.cost == 450 && draft.currency == "EUR")
        #expect(draft.parts == ["Mainspring", "Gaskets"])
        #expect(draft.movementServiced && draft.braceletPolished && draft.waterResistanceTested)
        #expect(draft.casePolished)                       // never switched off by the model
        #expect(draft.hasWarranty)
        #expect(calendar.dateComponents([.year, .month], from: draft.warrantyExpiration) == DateComponents(year: 2029, month: 3))

        var untouched = ServiceRecordDraft(currency: "USD")
        let original = untouched.date
        ServiceInvoiceExtractor.apply(extracted(date: "2099-01-01", cost: 0, currency: "??", warranty: 0), to: &untouched, now: date(15), calendar: calendar)
        #expect(untouched.date == original)               // a future date is ignored
        #expect(untouched.cost == nil && untouched.currency == "USD" && !untouched.hasWarranty)
    }

    @Test func extractionParsesOnlyRealDates() {
        #expect(ServiceInvoiceExtractor.parseDate("2027-03-10") != nil)
        #expect(ServiceInvoiceExtractor.parseDate(" 2027-03-10 ") != nil)
        #expect(ServiceInvoiceExtractor.parseDate("10/03/2027") == nil)
        #expect(ServiceInvoiceExtractor.parseDate("") == nil)
        #expect(ServiceInvoiceExtractor.parseDate("2027-13-40") == nil)
    }

    // MARK: Privacy

    @Test func narratorFactsLeaveOutMoneyWhileValuesAreHidden() {
        let summary = PortfolioSummary(currency: "EUR", watchCount: 3, investedCapital: 9_000, currentValue: 12_345, gainLoss: 3_345,
                                       gainFraction: 0.37, unvaluedCount: 1, otherCurrencyCount: 0)
        let shown = CollectionNarrator.facts(summary: summary, attention: [], performance: (500, 0.04, "1 year"), hideValues: false)
        #expect(shown.contains("12") && shown.contains("Watches owned: 3"))

        let hidden = CollectionNarrator.facts(summary: summary, attention: [], performance: (500, 0.04, "1 year"), hideValues: true)
        #expect(!hidden.contains("12,345") && !hidden.contains("12.345") && !hidden.contains("9,000") && !hidden.contains("9.000"))
        #expect(!hidden.contains("Estimated value") && !hidden.contains("Invested"))
        #expect(hidden.contains("Watches owned: 3"))
    }

    @Test func widgetSnapshotNeverCarriesValuesWhenHidden() throws {
        let container = try PersistenceController.makeInMemoryContainer()
        defer { withExtendedLifetime(container) {} }
        let context = container.mainContext
        let watch = try makeWatch(context, "Submariner", value: 12_000, price: 9_000)
        try WearService.wear(watch, on: date(15), in: context, now: date(15), calendar: calendar)

        let visible = WidgetSnapshotWriter.snapshot(for: [watch], hideValues: false, currency: "EUR", now: date(15))
        #expect(visible.valueText?.contains("12") == true && visible.watchCount == 1)
        #expect(visible.wornTodayName == "Rolex Submariner")

        let hidden = WidgetSnapshotWriter.snapshot(for: [watch], hideValues: true, currency: "EUR", now: date(15))
        #expect(hidden.valueText == nil && hidden.valuesHidden)
        #expect(!String(decoding: try JSONEncoder().encode(hidden), as: UTF8.self).contains("12"))
    }

    @Test func spotlightItemsCarryNoPrices() throws {
        let container = try PersistenceController.makeInMemoryContainer()
        defer { withExtendedLifetime(container) {} }
        let context = container.mainContext
        let watch = try makeWatch(context, "Submariner", value: 12_345, price: 9_876)
        watch.reference = "126610LV"
        let item = SpotlightIndexer.item(for: watch)
        #expect(item.uniqueIdentifier == watch.id.uuidString)
        #expect(item.attributeSet.title == "Rolex Submariner")
        let text = [item.attributeSet.title, item.attributeSet.contentDescription, (item.attributeSet.keywords ?? []).joined(separator: " ")]
            .compactMap { $0 }.joined(separator: " ")
        #expect(text.contains("126610LV"))
        #expect(!text.contains("12345") && !text.contains("12,345") && !text.contains("9876") && !text.contains("9,876"))
    }

    // MARK: Router

    @Test func newActionsOpenTheirSheets() {
        let router = AppRouter()
        #expect(router.canPerform(.surpriseMe) && router.canPerform(.compareWatches))
        router.perform(.surpriseMe)
        #expect(router.activeSheet == .surprise)
        router.perform(.compareWatches)
        #expect(router.activeSheet == .compare)
        #expect(AppAction.surpriseMe.title == "Surprise Me…" && AppAction.compareWatches.title == "Compare Watches…")
    }
}
