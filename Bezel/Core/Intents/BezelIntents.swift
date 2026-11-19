import AppIntents
import SwiftData

/// A watch, as Shortcuts and Siri see it.
struct WatchEntity: AppEntity {
    static let typeDisplayRepresentation = TypeDisplayRepresentation(name: "Watch")
    static let defaultQuery = WatchEntityQuery()

    let id: UUID
    let name: String

    var displayRepresentation: DisplayRepresentation { DisplayRepresentation(title: "\(name)") }

    @MainActor
    init(_ watch: Watch) {
        id = watch.id
        name = watch.displayName
    }
}

struct WatchEntityQuery: EntityStringQuery {
    @MainActor
    private func owned() throws -> [Watch] {
        let context = try AppBootstrap.container().mainContext
        let all = try context.fetch(FetchDescriptor<Watch>(sortBy: [SortDescriptor(\.brand), SortDescriptor(\.model)]))
        return all.filter { $0.ownershipStatus == .owned }
    }

    @MainActor
    func entities(for identifiers: [UUID]) async throws -> [WatchEntity] {
        try owned().filter { identifiers.contains($0.id) }.map(WatchEntity.init)
    }

    @MainActor
    func entities(matching string: String) async throws -> [WatchEntity] {
        let needle = string.lowercased()
        return try owned().filter { $0.displayName.lowercased().contains(needle) || $0.reference.lowercased().contains(needle) }
            .map(WatchEntity.init)
    }

    @MainActor
    func suggestedEntities() async throws -> [WatchEntity] {
        try owned().map(WatchEntity.init)
    }
}

struct LogWearTodayIntent: AppIntent {
    static let title: LocalizedStringResource = "Log Wear Today"
    static let description = IntentDescription("Records that you wore a watch today.")

    @Parameter(title: "Watch") var watch: WatchEntity

    @MainActor
    func perform() async throws -> some IntentResult & ProvidesDialog {
        let context = try AppBootstrap.container().mainContext
        let id = watch.id
        guard let found = try context.fetch(FetchDescriptor<Watch>(predicate: #Predicate { $0.id == id })).first else {
            return .result(dialog: "I couldn't find that watch.")
        }
        if WearService.isWorn(found) {
            return .result(dialog: "\(found.displayName) is already logged for today.")
        }
        try WearService.wear(found, in: context)
        return .result(dialog: "Logged \(found.displayName) for today.")
    }
}

struct WatchOfTheDayIntent: AppIntent {
    static let title: LocalizedStringResource = "Suggest a Watch for Today"
    static let description = IntentDescription("Suggests a watch, favouring the ones you haven't worn in a while.")

    @MainActor
    func perform() async throws -> some IntentResult & ReturnsValue<String> & ProvidesDialog {
        let context = try AppBootstrap.container().mainContext
        let watches = try context.fetch(FetchDescriptor<Watch>())
        var generator = SystemRandomNumberGenerator()
        guard let pick = SurprisePicker.pick(from: watches, using: &generator) else {
            return .result(value: "", dialog: "Your collection is empty.")
        }
        return .result(value: pick.displayName, dialog: "How about the \(pick.displayName)?")
    }
}

struct CollectionValueIntent: AppIntent {
    static let title: LocalizedStringResource = "Collection Value"
    static let description = IntentDescription("Tells you the estimated value of your collection. Respects Hide Values.")

    @MainActor
    func perform() async throws -> some IntentResult & ReturnsValue<String> & ProvidesDialog {
        if UserDefaults.standard.bool(forKey: SettingsKey.hideValues) {
            return .result(value: "", dialog: "Values are hidden. Turn off Hide Values in Bezel to hear them.")
        }
        let context = try AppBootstrap.container().mainContext
        let watches = try context.fetch(FetchDescriptor<Watch>())
        let summary = PortfolioCalculator.summary(for: watches, currency: CurrencyPreference.stored)
        let text = MoneyFormatter(currencyCode: summary.currency).string(from: summary.currentValue)
        return .result(value: text, dialog: "Your collection is worth about \(text).")
    }
}

struct BezelShortcuts: AppShortcutsProvider {
    static var appShortcuts: [AppShortcut] {
        AppShortcut(intent: LogWearTodayIntent(), phrases: ["Log wear in \(.applicationName)", "I'm wearing a watch today in \(.applicationName)"],
                    shortTitle: "Log Wear Today", systemImageName: "checkmark.circle")
        AppShortcut(intent: WatchOfTheDayIntent(), phrases: ["Suggest a watch in \(.applicationName)", "Which watch should I wear in \(.applicationName)"],
                    shortTitle: "Suggest a Watch", systemImageName: "dice")
        AppShortcut(intent: CollectionValueIntent(), phrases: ["What is my collection worth in \(.applicationName)"],
                    shortTitle: "Collection Value", systemImageName: "chart.line.uptrend.xyaxis")
    }
}
