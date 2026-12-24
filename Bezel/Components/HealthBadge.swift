import SwiftUI

/// Health status as symbol + word (+ tint), so it never depends on colour alone.
struct HealthBadge: View {
    let status: HealthStatus

    private var tint: Color {
        switch status {
        case .excellent: Theme.good
        case .good: Theme.good
        case .attention: Theme.soon
        case .unknown: .secondary
        }
    }

    var body: some View {
        Label(status.title, systemImage: status.systemImage)
            .font(.callout.weight(.medium))
            .foregroundStyle(tint)
            .accessibilityLabel("Timing health: \(status.title)")
    }
}

/// The reasons behind a status, one per line.
struct HealthReasonsView: View {
    let assessment: HealthAssessment

    var body: some View {
        VStack(alignment: .leading, spacing: Spacing.xs) {
            ForEach(Array(assessment.reasons.enumerated()), id: \.offset) { _, reason in
                HStack(alignment: .firstTextBaseline, spacing: Spacing.s) {
                    Image(systemName: symbol(for: reason.tone))
                        .font(.caption)
                        .foregroundStyle(reason.tone == .concern ? Theme.soon : .secondary)
                        .frame(width: 14)
                    Text(reason.text)
                        .foregroundStyle(reason.tone == .concern ? .primary : .secondary)
                }
                .font(.callout)
                .accessibilityElement(children: .combine)
            }
        }
    }

    private func symbol(for tone: HealthReason.Tone) -> String {
        switch tone {
        case .positive: "checkmark"
        case .neutral: "circle.fill"
        case .concern: "exclamationmark.triangle.fill"
        }
    }
}
