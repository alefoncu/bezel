import AppKit

/// Trackpad haptics for moments that deserve a physical confirmation (a timing sync, a wear logged).
/// Silent on Macs without a Force Touch trackpad.
@MainActor
enum Haptics {
    static func tap() { perform(.levelChange) }
    static func align() { perform(.alignment) }
    static func generic() { perform(.generic) }

    private static func perform(_ pattern: NSHapticFeedbackManager.FeedbackPattern) {
        guard !UserDefaults.standard.bool(forKey: SettingsKey.reduceAnimations) else { return }
        NSHapticFeedbackManager.defaultPerformer.perform(pattern, performanceTime: .now)
    }
}
