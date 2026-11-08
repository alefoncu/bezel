import Foundation

enum CurrencyPreference {
    /// The currency of the user's region, falling back to EUR.
    static var defaultCode: String { Locale.current.currency?.identifier ?? "EUR" }

    static var allCodes: [String] { Locale.commonISOCurrencyCodes.sorted() }

    static func name(for code: String) -> String {
        Locale.current.localizedString(forCurrencyCode: code) ?? code
    }

    /// The currency new watches start with.
    static var stored: String {
        UserDefaults.standard.string(forKey: SettingsKey.preferredCurrency) ?? defaultCode
    }
}
