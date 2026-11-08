import Foundation

/// Minimal RFC 4180 CSV writing. Fields with commas, quotes or line breaks are quoted; quotes are doubled.
enum CSV {
    static func escape(_ field: String) -> String {
        guard field.contains(where: { $0 == "," || $0 == "\"" || $0 == "\n" || $0 == "\r" }) else { return field }
        return "\"" + field.replacingOccurrences(of: "\"", with: "\"\"") + "\""
    }

    static func document(header: [String], rows: [[String]]) -> String {
        ([header] + rows).map { $0.map { escape(neutralize($0)) }.joined(separator: ",") }.joined(separator: "\r\n") + "\r\n"
    }

    /// Spreadsheets treat a cell starting with = + - @ (or a tab or return) as a formula. Text the user typed
    /// (a model name, a note) must never run as one, so such cells get a leading apostrophe. Genuine
    /// negative numbers are left alone.
    static func neutralize(_ field: String) -> String {
        guard let first = field.first else { return field }
        if "=+@\t\r".contains(first) { return Double(field) != nil ? field : "'" + field }
        if first == "-", Double(field) == nil { return "'" + field }
        return field
    }

    // Locale-independent formatting, so a file reads the same on any Mac.
    static func date(_ date: Date?) -> String {
        date.map { $0.formatted(Date.ISO8601FormatStyle(timeZone: .current).year().month().day()) } ?? ""
    }

    static func decimal(_ value: Decimal?) -> String {
        value.map { NSDecimalNumber(decimal: $0).stringValue } ?? ""
    }

    static func number(_ value: Double?, digits: Int = 2) -> String {
        guard let value else { return "" }
        return String(format: "%.\(digits)f", locale: Locale(identifier: "en_US_POSIX"), value)
    }
}
