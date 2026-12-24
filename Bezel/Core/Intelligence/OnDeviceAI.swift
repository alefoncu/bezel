import FoundationModels
import Foundation

/// Apple's on-device language model. Everything here runs on the Mac: no text leaves it and nothing is sent to a server.
enum OnDeviceAI {
    static var isAvailable: Bool {
        if case .available = SystemLanguageModel.default.availability { return true }
        return false
    }

    static var unavailableReason: String? {
        switch SystemLanguageModel.default.availability {
        case .available: nil
        case .unavailable(.deviceNotEligible): loc("This Mac doesn't support Apple Intelligence.")
        case .unavailable(.appleIntelligenceNotEnabled): loc("Turn on Apple Intelligence in System Settings to use this.")
        case .unavailable(.modelNotReady): loc("The on-device model is still downloading. Try again later.")
        case .unavailable: loc("The on-device model isn't available right now.")
        }
    }
}

// MARK: - Service invoices

@Generable
enum ExtractedServiceKind {
    case fullService, movementService, regulation, waterResistanceTest, batteryReplacement
    case polishing, braceletService, repair, inspection, other
}

@Generable
struct ExtractedService {
    @Guide(description: "The kind of work: a full service/overhaul, movement service, regulation, water resistance test, battery change, polishing, bracelet service, repair, inspection, or other.")
    var kind: ExtractedServiceKind
    @Guide(description: "Date the work was done or invoiced, formatted yyyy-MM-dd. Empty if the document shows none.")
    var date: String
    @Guide(description: "Name of the workshop, watchmaker or brand that did the work. Empty if not shown.")
    var provider: String
    @Guide(description: "Total amount charged as a number, without currency symbol. Use 0 if no amount is shown.")
    var cost: Double
    @Guide(description: "Three-letter ISO currency code such as EUR, USD or GBP. Empty if unclear.")
    var currency: String
    @Guide(description: "One short sentence describing the work done.")
    var summary: String
    @Guide(description: "Parts that were replaced, one per entry. Empty list if none are mentioned.")
    var partsReplaced: [String]
    var movementServiced: Bool
    var casePolished: Bool
    var braceletPolished: Bool
    var waterResistanceTested: Bool
    var timingAdjusted: Bool
    @Guide(description: "Months of warranty given on the work, or 0 if none is mentioned.")
    var warrantyMonths: Int
}

enum ServiceInvoiceExtractor {
    static func extract(from text: String) async throws -> ExtractedService {
        let session = LanguageModelSession(instructions: """
            You read the text of a watch service invoice or report and fill in its details. \
            Use only what the text says. If something isn't stated, leave it empty, false or zero. Never guess amounts or dates.
            """)
        let trimmed = String(text.prefix(6000))
        let response = try await session.respond(to: "Document text:\n\n\(trimmed)", generating: ExtractedService.self)
        return response.content
    }

    /// Turns the model's answer into form values. The user reviews them before saving, so anything doubtful is left blank.
    static func apply(_ extracted: ExtractedService, to draft: inout ServiceRecordDraft, now: Date = .now, calendar: Calendar = .current) {
        if let kind = ServiceType(rawValue: String(describing: extracted.kind)) { draft.serviceType = kind }
        if let date = parseDate(extracted.date), date <= now { draft.date = date }
        if !extracted.provider.trimmed.isEmpty { draft.serviceProvider = extracted.provider.trimmed }
        if extracted.cost > 0, extracted.cost.isFinite { draft.cost = Decimal(extracted.cost) }
        let code = extracted.currency.trimmed.uppercased()
        if code.count == 3, CurrencyPreference.allCodes.contains(code) { draft.currency = code }
        if !extracted.summary.trimmed.isEmpty { draft.descriptionText = extracted.summary.trimmed }
        let parts = extracted.partsReplaced.map(\.trimmed).filter { !$0.isEmpty }
        if !parts.isEmpty { draft.partsText = parts.joined(separator: "\n") }
        draft.movementServiced = draft.movementServiced || extracted.movementServiced
        draft.casePolished = draft.casePolished || extracted.casePolished
        draft.braceletPolished = draft.braceletPolished || extracted.braceletPolished
        draft.waterResistanceTested = draft.waterResistanceTested || extracted.waterResistanceTested
        draft.timingAdjusted = draft.timingAdjusted || extracted.timingAdjusted
        if extracted.warrantyMonths > 0, extracted.warrantyMonths <= 120,
           let expiry = calendar.date(byAdding: .month, value: extracted.warrantyMonths, to: draft.date) {
            draft.hasWarranty = true
            draft.warrantyExpiration = expiry
        }
    }

    static func parseDate(_ text: String) -> Date? {
        let style = Date.ISO8601FormatStyle().year().month().day().dateSeparator(.dash)
        return try? Date(text.trimmed, strategy: style)
    }
}
