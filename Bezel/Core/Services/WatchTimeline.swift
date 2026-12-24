import Foundation

/// One entry in a watch's chronological history. Derived on the fly from the underlying
/// records, so nothing is stored twice; `recordID` points back at the source record.
struct WatchEvent: Identifiable, Hashable {
    enum Kind: String, CaseIterable, Identifiable {
        case added, purchased, valuation, timing, service, document, note, wear, archived

        var id: String { rawValue }

        var title: String {
            switch self {
            case .added: loc("Added")
            case .purchased: loc("Purchase")
            case .valuation: loc("Valuations")
            case .timing: loc("Timing")
            case .service: loc("Service")
            case .document: loc("Documents")
            case .note: loc("Notes")
            case .wear: loc("Wear Days")
            case .archived: loc("Archived")
            }
        }

        var systemImage: String {
            switch self {
            case .added: "plus.circle"
            case .purchased: "creditcard"
            case .valuation: "chart.line.uptrend.xyaxis"
            case .timing: "gauge.with.needle"
            case .service: "wrench.and.screwdriver"
            case .document: "doc.text"
            case .note: "note.text"
            case .wear: "clock"
            case .archived: "archivebox"
            }
        }
    }

    var kind: Kind
    var date: Date
    var title: String
    var detail: String
    var recordID: UUID?
    /// The text holds a money figure, blurred while Hide Values is on.
    var isSensitive = false

    var id: String { "\(kind.rawValue)-\(recordID?.uuidString ?? date.description)" }
}

enum WatchTimeline {
    /// Newest first. Wear days are numerous, so they are included only on request.
    static func events(for watch: Watch, kinds: Set<WatchEvent.Kind> = Set(WatchEvent.Kind.allCases)) -> [WatchEvent] {
        var events: [WatchEvent] = []
        func wants(_ kind: WatchEvent.Kind) -> Bool { kinds.contains(kind) }

        if wants(.added) {
            events.append(WatchEvent(kind: .added, date: watch.createdAt, title: loc("Added to collection"), detail: "", recordID: watch.id))
        }

        if wants(.purchased), let purchaseDate = watch.purchaseDate {
            var parts: [String] = []
            if let price = watch.purchasePrice {
                parts.append(MoneyFormatter(currencyCode: watch.purchaseCurrency).string(from: price))
            }
            if let seller = watch.purchaseRecord?.purchasedFrom, !seller.isEmpty { parts.append(locf("from %@", seller)) }
            events.append(WatchEvent(kind: .purchased, date: purchaseDate, title: loc("Purchased"),
                                     detail: parts.joined(separator: " "), recordID: watch.purchaseRecord?.id, isSensitive: true))
        }

        if wants(.valuation) {
            for point in watch.allPricePoints where point.source != .purchase {
                let value = MoneyFormatter(currencyCode: point.currency).string(from: point.value)
                events.append(WatchEvent(kind: .valuation, date: point.date, title: locf("Estimated value %@", value),
                                         detail: PriceSourceLabel.text(for: point), recordID: point.id, isSensitive: true))
            }
        }

        if wants(.timing) {
            for session in watch.allTimingSessions where session.status != .cancelled {
                var parts: [String] = []
                if let rate = session.calculatedRateSecondsPerDay {
                    parts.append(TimingRateFormatter.string(secondsPerDay: rate))
                }
                parts.append(plural(session.measurementCount, "%lld measurement", "%lld measurements"))
                events.append(WatchEvent(kind: .timing, date: session.startDate,
                                         title: session.status == .active ? loc("Timing session in progress") : loc("Timing session"),
                                         detail: parts.joined(separator: " · "), recordID: session.id))
            }
        }

        if wants(.service) {
            for record in watch.allServiceRecords {
                events.append(WatchEvent(kind: .service, date: record.date, title: record.serviceType.title,
                                         detail: record.serviceProvider, recordID: record.id))
            }
        }

        if wants(.document) {
            for document in watch.allDocuments {
                events.append(WatchEvent(kind: .document, date: document.date, title: document.name,
                                         detail: document.type.title, recordID: document.id))
            }
        }

        if wants(.note) {
            for note in watch.noteEntries ?? [] {
                events.append(WatchEvent(kind: .note, date: note.createdAt, title: loc("Note"),
                                         detail: note.body, recordID: note.id))
            }
        }

        if wants(.wear) {
            for log in watch.allWearLogs {
                events.append(WatchEvent(kind: .wear, date: log.date, title: loc("Worn"), detail: "", recordID: log.id))
            }
        }

        if wants(.archived), let archivedAt = watch.archivedAt {
            events.append(WatchEvent(kind: .archived, date: archivedAt, title: loc("Archived"), detail: "", recordID: nil))
        }

        return events.sorted { $0.date > $1.date }
    }
}

enum PriceSourceLabel {
    /// Estimates are always labelled as estimates; only the purchase price is a fact.
    static func text(for point: PricePoint) -> String {
        switch point.source {
        case .purchase: loc("Purchase price")
        case .manual:
            point.sourceDescription.isEmpty || point.sourceDescription == "Entered manually" || point.sourceDescription == loc("Entered manually")
                ? loc("Entered manually (estimate)")
                : locf("Manual: %@ (estimate)", point.sourceDescription)
        case .mock: loc("Sample data (not a real value)")
        case .chrono24: loc("Chrono24 · Market estimate")
        case .listingMarket: loc("Dials · Median asking price")
        case .provider: point.sourceDescription.isEmpty ? loc("Market data (estimate)") : locf("%@ (estimate)", point.sourceDescription)
        }
    }
}
