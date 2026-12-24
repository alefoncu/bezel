import Foundation

/// Set by the test scheme so unit tests assert against the source (English) text regardless of the Mac's language.
private let forcesSourceLanguage = ProcessInfo.processInfo.environment["CHRONO_UI_LANGUAGE"] == "en"

/// Looks a user-facing string up in the app's string catalog. SwiftUI localizes literals passed straight to
/// `Text`, `Button` and similar; text that is built first as a `String` (titles, errors, health reasons) goes
/// through here. A string with no translation is returned unchanged.
func loc(_ key: String) -> String {
    if forcesSourceLanguage { return key }
    return Bundle.main.localizedString(forKey: key, value: key, table: nil)
}

/// `loc` for text with placeholders: the catalog key holds the format.
func locf(_ key: String, _ arguments: CVarArg...) -> String {
    String(format: loc(key), arguments: arguments)
}

/// A counted phrase. Both forms are catalog keys containing `%lld`.
func plural(_ count: Int, _ one: String, _ other: String) -> String {
    locf(count == 1 ? one : other, count)
}
