#if DEBUG
import CoreGraphics
import CoreText
import Foundation
import SwiftData

/// Believable but clearly fictional collection for previews, tests and the Debug store.
/// Compiled out of Release builds so demo watches can never reach production storage.
///
/// Randomness is seeded: the same data is produced on every run.
@MainActor
enum SampleData {
    private struct Spec {
        let brand: String
        let model: String
        let reference: String
        let year: Int
        let monthsOwned: Int
        let purchase: Int
        let current: Int
        let insurance: Int
        let movementName: String
        let movementType: MovementType
        let diameter: Double
        let material: String
        let dial: String
        let bracelet: String
        let waterResistance: Int
        let powerReserve: Int
        /// Simulated true rate, seconds per day.
        let rate: Double
        let trend: TimingTrend
        let wearWeight: Int
        let box: SetItemStatus
        let papers: SetItemStatus
    }

    private static let owned: [Spec] = [
        Spec(brand: "Rolex", model: "Submariner Date", reference: "126610LV", year: 2021, monthsOwned: 30,
             purchase: 12_500, current: 14_650, insurance: 16_000, movementName: "Calibre 3235",
             movementType: .automatic, diameter: 41, material: "Oystersteel", dial: "Green sunray",
             bracelet: "Oyster", waterResistance: 300, powerReserve: 70, rate: 1.7, trend: .stable,
             wearWeight: 5, box: .original, papers: .original),
        Spec(brand: "Rolex", model: "Datejust 41", reference: "126334", year: 2019, monthsOwned: 40,
             purchase: 8_900, current: 9_800, insurance: 11_000, movementName: "Calibre 3235",
             movementType: .automatic, diameter: 41, material: "Oystersteel and white gold", dial: "Blue fluted",
             bracelet: "Jubilee", waterResistance: 100, powerReserve: 70, rate: -0.9, trend: .stable,
             wearWeight: 3, box: .original, papers: .original),
        Spec(brand: "Rolex", model: "GMT-Master II", reference: "126710BLRO", year: 2022, monthsOwned: 20,
             purchase: 14_200, current: 17_800, insurance: 19_000, movementName: "Calibre 3285",
             movementType: .automatic, diameter: 40, material: "Oystersteel", dial: "Black",
             bracelet: "Jubilee", waterResistance: 100, powerReserve: 70, rate: 3.2, trend: .stable,
             wearWeight: 4, box: .original, papers: .original),
        Spec(brand: "Omega", model: "Speedmaster Professional", reference: "310.30.42.50.01.001", year: 2020,
             monthsOwned: 36, purchase: 6_300, current: 6_900, insurance: 7_500, movementName: "Calibre 3861",
             movementType: .manual, diameter: 42, material: "Stainless steel", dial: "Black",
             bracelet: "Steel bracelet", waterResistance: 50, powerReserve: 50, rate: 4.1, trend: .stable,
             wearWeight: 2, box: .original, papers: .replacement),
        Spec(brand: "Vacheron Constantin", model: "Overseas", reference: "4500V/110A-B128", year: 2020,
             monthsOwned: 28, purchase: 23_500, current: 21_800, insurance: 25_000, movementName: "Calibre 5100",
             movementType: .automatic, diameter: 41, material: "Stainless steel", dial: "Blue",
             bracelet: "Integrated steel bracelet", waterResistance: 150, powerReserve: 60, rate: 0.4, trend: .stable,
             wearWeight: 2, box: .original, papers: .original),
        Spec(brand: "Hublot", model: "Classic Fusion", reference: "542.NX.1171.RX", year: 2018, monthsOwned: 48,
             purchase: 6_800, current: 4_900, insurance: 6_000, movementName: "HUB1112",
             movementType: .automatic, diameter: 42, material: "Titanium", dial: "Grey",
             bracelet: "Rubber strap", waterResistance: 50, powerReserve: 42, rate: 7.8, trend: .speedingUp,
             wearWeight: 1, box: .original, papers: .missing),
        Spec(brand: "TAG Heuer", model: "Aquaracer", reference: "WBP2110.BA0627", year: 2023, monthsOwned: 14,
             purchase: 2_900, current: 2_450, insurance: 3_000, movementName: "Calibre 5",
             movementType: .automatic, diameter: 43, material: "Stainless steel", dial: "Black",
             bracelet: "Steel bracelet", waterResistance: 300, powerReserve: 38, rate: -2.3, trend: .stable,
             wearWeight: 3, box: .original, papers: .original),
    ]

    static func populate(_ context: ModelContext, documentStorage: (any DocumentStorage)? = nil, now: Date = .now) throws {
        var rng = SeededGenerator(seed: 0x5EED_C0DE)
        let calendar = Calendar.current

        func monthsAgo(_ months: Int) -> Date {
            calendar.date(byAdding: .month, value: -months, to: now) ?? now
        }
        func daysAgo(_ days: Int) -> Date {
            calendar.date(byAdding: .day, value: -days, to: now) ?? now
        }

        var watches: [Watch] = []

        for spec in owned {
            let watch = Watch(brand: spec.brand, model: spec.model, reference: spec.reference)
            context.insert(watch)
            watch.productionYear = spec.year
            watch.purchaseDate = monthsAgo(spec.monthsOwned)
            watch.purchasePrice = Decimal(spec.purchase)
            watch.currentEstimatedValue = Decimal(spec.current)
            watch.insuranceValue = Decimal(spec.insurance)
            watch.movementName = spec.movementName
            watch.movementType = spec.movementType
            watch.caseDiameter = spec.diameter
            watch.caseMaterial = loc(spec.material)
            watch.dialDescription = loc(spec.dial)
            watch.braceletOrStrap = loc(spec.bracelet)
            watch.waterResistance = spec.waterResistance
            watch.powerReserve = spec.powerReserve
            watch.boxStatus = spec.box
            watch.papersStatus = spec.papers
            watch.condition = .excellent
            watch.serialNumber = "SAMPLE-\(spec.reference.prefix(4))-\(Int.random(in: 1000...9999, using: &rng))"
            watch.createdAt = monthsAgo(spec.monthsOwned)

            let purchaseRecord = PurchaseRecord()
            context.insert(purchaseRecord)
            purchaseRecord.watch = watch
            purchaseRecord.purchasedFrom = loc("Sample Retailer")
            purchaseRecord.purchaseLocation = loc("Sample City")
            purchaseRecord.conditionAtPurchase = .excellent

            addPriceHistory(for: watch, spec: spec, context: context, rng: &rng, monthsAgo: monthsAgo)
            addTiming(for: watch, spec: spec, context: context, rng: &rng, daysAgo: daysAgo, markLastActive: spec.reference == "126610LV")
            watches.append(watch)
        }

        if let datejust = watches.first(where: { $0.reference == "126334" }) {
            addService(.fullService, to: datejust, monthsAgo: 18, provider: loc("Sample Service Centre"), cost: 850, context: context, monthsAgoFn: monthsAgo)
            addTask(.waterResistanceTest, loc("Water resistance test"), due: monthsAgo(-2), to: datejust, context: context)
        }
        if let speedmaster = watches.first(where: { $0.reference.hasPrefix("310.30") }) {
            addService(.inspection, to: speedmaster, monthsAgo: 14, provider: loc("Sample Watchmaker"), cost: 120, context: context, monthsAgoFn: monthsAgo)
            addTask(.fullService, loc("Full service"), due: monthsAgo(-1), to: speedmaster, context: context)
        }
        if let hublot = watches.first(where: { $0.brand == "Hublot" }) {
            addService(.regulation, to: hublot, monthsAgo: 26, provider: loc("Sample Watchmaker"), cost: 180, context: context, monthsAgoFn: monthsAgo)
        }
        if let submariner = watches.first(where: { $0.reference == "126610LV" }) {
            let note = WatchNote(body: loc("Sample note: bought as a gift to myself."), createdAt: monthsAgo(29))
            context.insert(note)
            note.watch = submariner
        }

        addWearLogs(for: watches, weights: owned.map(\.wearWeight), context: context, rng: &rng, daysAgo: daysAgo, calendar: calendar)
        try addDreamWatches(context: context, rng: &rng, monthsAgo: monthsAgo)
        if let documentStorage { try addDocuments(to: watches, storage: documentStorage, context: context, monthsAgo: monthsAgo) }

        try context.save()
    }

    // MARK: - Builders

    private static func addPriceHistory(
        for watch: Watch,
        spec: Spec,
        context: ModelContext,
        rng: inout SeededGenerator,
        monthsAgo: (Int) -> Date
    ) {
        let steps = max(spec.monthsOwned, 1)
        for index in 0...steps {
            let progress = Double(index) / Double(steps)
            var value = Double(spec.purchase) + Double(spec.current - spec.purchase) * progress
            let isEnd = index == 0 || index == steps
            if !isEnd { value *= 1 + Double.random(in: -0.015...0.015, using: &rng) }
            let point = PricePoint(
                date: monthsAgo(spec.monthsOwned - index),
                value: Decimal(Int((value / 10).rounded()) * 10),
                currency: "EUR",
                source: index == 0 ? .purchase : .mock,
                sourceDescription: index == 0 ? "Purchase price" : "Sample data",
                isManual: index == 0
            )
            context.insert(point)
            point.watch = watch
        }
    }

    /// Simulates five sessions per watch. Offsets follow the simulated rate, with a different rate in
    /// each resting position, plus a little sync noise. Cached session results are then calculated by
    /// the real `TimingService`, so sample data exercises the engine instead of faking its output.
    private static func addTiming(
        for watch: Watch,
        spec: Spec,
        context: ModelContext,
        rng: inout SeededGenerator,
        daysAgo: (Int) -> Date,
        markLastActive: Bool
    ) {
        let sessionStarts = [250, 170, 95, 50, 6]
        let rateScale: [Double] = spec.trend == .speedingUp ? [0.4, 0.4, 0.45, 1.0, 1.1] : [1, 1, 1, 1, 1]
        let resting: [TimingPosition] = [.dialUp, .dialUp, .dialUp, .crownUp, .crownUp]
        let hours: [Double] = [0, 14, 38, 62, 72]
        func positionDelta(_ position: TimingPosition) -> Double {
            switch position {
            case .dialUp: 1.5
            case .crownUp: -1.2
            default: 0
            }
        }

        var sessions: [TimingSession] = []
        for (index, startDays) in sessionStarts.enumerated() {
            let isActive = markLastActive && index == sessionStarts.count - 1
            let baseRate = spec.rate * rateScale[index] + Double.random(in: -0.3...0.3, using: &rng)
            let start = daysAgo(startDays)
            let used = isActive ? Array(hours.prefix(3)) : hours
            let positions: [TimingPosition] = [.unknown, .onWrist, resting[index], .onWrist, .onWrist]

            let session = TimingSession(startDate: start, status: isActive ? .active : .completed)
            context.insert(session)
            session.watch = watch

            var truth = Double.random(in: -2...2, using: &rng)
            for (mIndex, hour) in used.enumerated() {
                if mIndex > 0 {
                    truth += (baseRate + positionDelta(positions[mIndex])) * (hour - hours[mIndex - 1]) / 24
                }
                let measurement = TimingMeasurement(
                    referenceTimestamp: start.addingTimeInterval(hour * 3600),
                    watchOffsetSeconds: truth + Double.random(in: -0.25...0.25, using: &rng),
                    position: positions[mIndex],
                    wearState: mIndex == 2 ? .overnight : .wornNormally
                )
                context.insert(measurement)
                measurement.watch = watch
                measurement.session = session
            }
            session.endDate = isActive ? nil : start.addingTimeInterval((hours.last ?? 0) * 3600)
            sessions.append(session)
        }
        // Oldest first, so each session's trend sees the ones before it.
        for session in sessions { TimingService.recalculate(session) }
    }

    private static func addService(
        _ type: ServiceType,
        to watch: Watch,
        monthsAgo months: Int,
        provider: String,
        cost: Decimal,
        context: ModelContext,
        monthsAgoFn: (Int) -> Date
    ) {
        let record = ServiceRecord(date: monthsAgoFn(months), serviceType: type, serviceProvider: provider)
        context.insert(record)
        record.watch = watch
        record.cost = cost
        record.descriptionText = "Sample \(type.title.lowercased())"
        record.movementServiced = type == .fullService || type == .movementService
        record.waterResistanceTested = type == .fullService
        record.timingAdjusted = type == .fullService || type == .regulation
    }

    private static func addTask(
        _ kind: ServiceTaskKind,
        _ title: String,
        due: Date,
        to watch: Watch,
        context: ModelContext
    ) {
        let task = ServiceTask(kind: kind, title: title, dueDate: due)
        context.insert(task)
        task.watch = watch
    }

    private static func addWearLogs(
        for watches: [Watch],
        weights: [Int],
        context: ModelContext,
        rng: inout SeededGenerator,
        daysAgo: (Int) -> Date,
        calendar: Calendar
    ) {
        let totalWeight = weights.reduce(0, +)
        guard totalWeight > 0, !watches.isEmpty else { return }
        for day in 0..<365 where Double.random(in: 0...1, using: &rng) < 0.7 {
            var pick = Int.random(in: 0..<totalWeight, using: &rng)
            var chosen = 0
            for (index, weight) in weights.enumerated() {
                if pick < weight { chosen = index; break }
                pick -= weight
            }
            let log = WearLog(date: calendar.startOfDay(for: daysAgo(day)))
            context.insert(log)
            log.watch = watches[chosen]
        }
    }

    /// A few small generated PDFs, stored through the real storage so lists, Quick Look and thumbnails work.
    private static func addDocuments(
        to watches: [Watch],
        storage: any DocumentStorage,
        context: ModelContext,
        monthsAgo: (Int) -> Date
    ) throws {
        let folder = URL.temporaryDirectory.appending(path: "chrono-sample-docs-\(UUID().uuidString)", directoryHint: .isDirectory)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: folder) }

        func make(_ name: String, title: String, lines: [String]) throws -> URL {
            let url = folder.appending(path: name)
            try samplePDF(title: title, lines: lines).write(to: url)
            return url
        }

        if let submariner = watches.first(where: { $0.reference == "126610LV" }) {
            try DocumentService.importFiles([try make(loc("Purchase Invoice") + ".pdf", title: loc("Purchase Invoice"), lines: ["Sample document", submariner.displayName, "Not a real invoice."])],
                                            for: submariner, type: .purchaseInvoice, date: submariner.purchaseDate ?? .now,
                                            notes: "Sample data", storage: storage, context: context)
            try DocumentService.importFiles([try make(loc("Warranty Card") + ".pdf", title: loc("Warranty Card"), lines: ["Sample document", submariner.displayName, "Not a real warranty."])],
                                            for: submariner, type: .warrantyCard, date: submariner.purchaseDate ?? .now,
                                            notes: "Sample data", storage: storage, context: context)
        }
        if let datejust = watches.first(where: { $0.reference == "126334" }),
           let record = datejust.allServiceRecords.first {
            try DocumentService.importFiles([try make(loc("Service Invoice") + ".pdf", title: loc("Service Invoice"), lines: ["Sample document", datejust.displayName, "Not a real invoice."])],
                                            for: datejust, type: .serviceInvoice, date: record.date,
                                            notes: "Sample data", serviceRecord: record, storage: storage, context: context)
        }
        if let speedmaster = watches.first(where: { $0.reference.hasPrefix("310.30") }) {
            try DocumentService.importFiles([try make(loc("Insurance Valuation") + ".pdf", title: loc("Insurance Valuation"), lines: ["Sample document", speedmaster.displayName, "Not a real valuation."])],
                                            for: speedmaster, type: .insuranceValuation, date: monthsAgo(6),
                                            notes: "Sample data", storage: storage, context: context)
        }
    }

    private static func samplePDF(title: String, lines: [String]) -> Data {
        let data = NSMutableData()
        var box = CGRect(x: 0, y: 0, width: 595, height: 842)
        guard let consumer = CGDataConsumer(data: data as CFMutableData),
              let pdf = CGContext(consumer: consumer, mediaBox: &box, nil) else { return Data() }
        pdf.beginPDFPage(nil)
        func draw(_ text: String, size: CGFloat, at y: CGFloat) {
            let font = CTFontCreateWithName("Helvetica" as CFString, size, nil)
            let attributed = CFAttributedStringCreate(nil, text as CFString, [kCTFontAttributeName: font] as CFDictionary)
            let line = CTLineCreateWithAttributedString(attributed!)
            pdf.textPosition = CGPoint(x: 60, y: y)
            CTLineDraw(line, pdf)
        }
        draw(title, size: 30, at: 740)
        for (index, line) in lines.enumerated() { draw(line, size: 16, at: 690 - CGFloat(index) * 28) }
        pdf.endPDFPage()
        pdf.closePDF()
        return data as Data
    }

    private static func addDreamWatches(
        context: ModelContext,
        rng: inout SeededGenerator,
        monthsAgo: (Int) -> Date
    ) throws {
        struct Dream {
            let brand: String, model: String, reference: String
            let movement: MovementType
            let added: Int, valueWhenAdded: Int, current: Int, target: Int
            let priority: DreamPriority
        }
        let dreams = [
            Dream(brand: "Vacheron Constantin", model: "Overseas Dual Time", reference: "7900V/110A-B333",
                  movement: .automatic, added: 8, valueWhenAdded: 23_530, current: 21_400, target: 19_500, priority: .high),
            Dream(brand: "Grand Seiko", model: "Snowflake", reference: "SBGA211",
                  movement: .springDrive, added: 5, valueWhenAdded: 6_300, current: 6_100, target: 5_500, priority: .medium),
        ]
        for dream in dreams {
            let watch = Watch(brand: dream.brand, model: dream.model, reference: dream.reference, ownershipStatus: .dream)
            context.insert(watch)
            watch.movementType = dream.movement
            watch.currentEstimatedValue = Decimal(dream.current)

            let metadata = DreamWatchMetadata(dateAdded: monthsAgo(dream.added))
            context.insert(metadata)
            metadata.watch = watch
            metadata.valueWhenAdded = Decimal(dream.valueWhenAdded)
            metadata.targetPrice = Decimal(dream.target)
            metadata.priority = dream.priority

            for index in 0...dream.added {
                let progress = Double(index) / Double(dream.added)
                var value = Double(dream.valueWhenAdded) + Double(dream.current - dream.valueWhenAdded) * progress
                if index != 0 && index != dream.added { value *= 1 + Double.random(in: -0.01...0.01, using: &rng) }
                let point = PricePoint(
                    date: monthsAgo(dream.added - index),
                    value: Decimal(Int((value / 10).rounded()) * 10),
                    currency: "EUR",
                    source: .mock,
                    sourceDescription: "Sample data",
                    isManual: false
                )
                context.insert(point)
                point.watch = watch
            }
        }
    }
}

/// SplitMix64: tiny deterministic generator so sample data never changes between runs.
struct SeededGenerator: RandomNumberGenerator {
    private var state: UInt64

    init(seed: UInt64) { state = seed }

    mutating func next() -> UInt64 {
        state &+= 0x9E37_79B9_7F4A_7C15
        var z = state
        z = (z ^ (z >> 30)) &* 0xBF58_476D_1CE4_E5B9
        z = (z ^ (z >> 27)) &* 0x94D0_49BB_1331_11EB
        return z ^ (z >> 31)
    }
}
#endif
