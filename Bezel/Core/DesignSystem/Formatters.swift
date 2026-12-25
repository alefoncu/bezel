import Foundation

/// Centralised formatting so views never build number strings themselves.

struct MoneyFormatter: Sendable {
    var currencyCode: String
    var locale: Locale = .current

    /// "€14,650" (whole units; collectors think in whole currency units).
    func string(from value: Decimal) -> String {
        grouped(value, signed: false)
    }

    /// "€14.7K" for chart axes.
    func compactString(from value: Double) -> String {
        value.formatted(
            .currency(code: currencyCode)
                .notation(.compactName)
                .precision(.fractionLength(0...1))
                .locale(locale)
        )
    }

    /// "+€2,150" / "-€1,200".
    func signedString(from value: Decimal) -> String {
        grouped(value, signed: true)
    }

    /// Thousands are always separated, four-digit sums too: in Spanish the default would write
    /// "4900 €" next to "78.300 €", which reads as a mistake in a column of money.
    private func grouped(_ value: Decimal, signed: Bool) -> String {
        let style = Decimal.FormatStyle.Currency(code: currencyCode, locale: locale)
            .precision(.fractionLength(0))
        let text = (signed ? style.sign(strategy: .always()) : style).format(value)
        guard let separator = locale.groupingSeparator, !separator.isEmpty else { return text }
        // Only a bare run of exactly four digits is missing its separator.
        return text.replacingOccurrences(of: #"(?<![\d.,\s])(\d)(\d{3})(?!\d)"#,
                                         with: "$1\(separator)$2", options: .regularExpression)
    }
}

enum PercentageFormatter {
    /// `fraction` 0.074 -> "+7.4%".
    static func signedString(fromFraction fraction: Double, locale: Locale = .current) -> String {
        guard fraction.isFinite else { return "—" }
        return fraction.formatted(
            .percent
                .precision(.fractionLength(1))
                .sign(strategy: .always())
                .locale(locale)
        )
    }
}

enum TimingRateFormatter {
    /// 1.72 -> "+1.7 s/day", -0.86 -> "-0.9 s/day". Rounds to the one decimal the
    /// measurement method can plausibly support; values that round to zero show no sign.
    static func string(secondsPerDay: Double, locale: Locale = .current) -> String {
        guard secondsPerDay.isFinite else { return "—" }
        let rounded = (secondsPerDay * 10).rounded() / 10
        let number = (rounded == 0 ? 0 : rounded).formatted(
            .number
                .precision(.fractionLength(1))
                .sign(strategy: rounded == 0 ? .automatic : .always())
                .locale(locale)
        )
        return "\(number) \(loc("s/day"))"
    }
}

enum RelativeDateFormatter {
    /// "2 months ago", "in 3 weeks", "yesterday".
    static func string(from date: Date, relativeTo reference: Date = .now) -> String {
        let formatter = RelativeDateTimeFormatter()
        formatter.dateTimeStyle = .named
        formatter.unitsStyle = .full
        return formatter.localizedString(for: date, relativeTo: reference)
    }
}

enum ElapsedFormatter {
    /// 3 600 → "1 h", 52 200 → "14 h 30 min", 216 000 → "2 d 12 h". Rounds to the unit that matters.
    static func string(seconds: TimeInterval) -> String {
        guard seconds.isFinite else { return "—" }
        // Clamped before converting: an absurd duration must not overflow Int.
        let total = Int(min(max(seconds.rounded(), 0), 1e12))
        let days = total / 86_400
        let hours = (total % 86_400) / 3_600
        let minutes = (total % 3_600) / 60
        if days > 0 { return hours > 0 ? "\(days) d \(hours) h" : "\(days) d" }
        if hours > 0 { return minutes > 0 && hours < 10 ? "\(hours) h \(minutes) min" : "\(hours) h" }
        return "\(minutes) min"
    }
}
