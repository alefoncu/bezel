import SwiftUI

/// Injected services. Views depend on protocols, never on concrete providers.
struct AppServices: Sendable {
    var marketData: any MarketDataProvider
    var imageStorage: any ImageStorage
    var notifications: any NotificationScheduling
    var documents: any DocumentStorage

    static let live = AppServices(
        marketData: AppRuntime.isRunningTests ? ManualMarketDataProvider() : DialsMarketDataProvider(),
        imageStorage: FileImageStorage(directory: FileImageStorage.defaultDirectory),
        notifications: UserNotificationScheduler(),
        documents: FileDocumentStorage(directory: FileDocumentStorage.defaultDirectory)
    )
    static let mock = AppServices(
        marketData: MockMarketDataProvider(),
        imageStorage: FileImageStorage(directory: URL.temporaryDirectory.appending(path: loc("BezelPreviewImages"))),
        notifications: NoopNotificationScheduler(),
        documents: FileDocumentStorage(directory: URL.temporaryDirectory.appending(path: loc("BezelPreviewDocuments")))
    )
}

extension EnvironmentValues {
    @Entry var services: AppServices = .live
}

enum AppRuntime {
    /// True when the app is hosting unit tests. System integrations (Spotlight, widgets, menu bar, animation
    /// loops) stay off so tests never touch the user's index or wait on background services.
    static let isRunningTests = ProcessInfo.processInfo.environment["XCTestConfigurationFilePath"] != nil
        || NSClassFromString("XCTestCase") != nil
}

enum SettingsKey {
    static let appearance = "settings.appearance"
    static let startupSection = "settings.startupSection"
    static let preferredCurrency = "settings.preferredCurrency"
    static let collectionViewMode = "collection.viewMode"
    static let overviewRange = "overview.range"
    static let watchValueRange = "watch.valueRange"
    static let defaultTimingPosition = "settings.defaultTimingPosition"
    static let timingRange = "timing.range"
    static let timingWatchID = "timing.watchID"
    static let remindersEnabled = "settings.remindersEnabled"
    static let priceAlertsEnabled = "settings.priceAlertsEnabled"
    static let dreamSort = "dream.sort"
    static let insightsPeriod = "insights.period"
    static let reminderLeadDays = "settings.reminderLeadDays"
    static let reduceAnimations = "settings.reduceAnimations"
    static let hideValues = "settings.hideValues"
    static let spotlightEnabled = "settings.spotlightEnabled"
    static let automaticMarketRefresh = "settings.automaticMarketRefresh"
    static let showMenuBarItem = "settings.showMenuBarItem"
}

enum AppearancePreference: String, CaseIterable, Identifiable {
    case system, light, dark

    var id: String { rawValue }

    var title: String {
        switch self {
        case .system: loc("System")
        case .light: loc("Light")
        case .dark: loc("Dark")
        }
    }

    /// `nil` follows the system appearance.
    var colorScheme: ColorScheme? {
        switch self {
        case .system: nil
        case .light: .light
        case .dark: .dark
        }
    }
}

/// Applies the user's appearance preference (System by default).
struct AppAppearanceModifier: ViewModifier {
    @AppStorage(SettingsKey.appearance) private var appearance: AppearancePreference = .system

    func body(content: Content) -> some View {
        // No app-wide foregroundStyle: bordered buttons and form rules take their fills from the
        // hierarchical levels, and overriding them turned every system button dark grey.
        content.preferredColorScheme(appearance.colorScheme)
    }
}

extension View {
    func appAppearance() -> some View {
        modifier(AppAppearanceModifier())
    }
}
